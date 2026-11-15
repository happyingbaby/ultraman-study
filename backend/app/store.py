"""数据仓库：MySQL 持久化。

替换掉原来的内存实现，对外方法签名不变，路由层不用动。
"""

from __future__ import annotations

import uuid
from dataclasses import dataclass

from datetime import datetime, timedelta

from sqlalchemy import func, select
from sqlalchemy.orm import Session as OrmSession

from .db import SessionLocal
from .questions import QUESTION_BANK, QUESTION_BY_ID
from .tables import (
    AttemptRow,
    ProfileRow,
    ProfileUnitRow,
    QuestionRow,
    ReviewMarkRow,
    SessionRow,
)

# 题目以代码里的 QUESTION_BANK 为准（含 hint/explain 全文），库里那份留给后台编辑。


def stage_for(level: int) -> tuple[int, str]:
    if level < 3:
        return 1, "redking"
    if level < 5:
        return 2, "bemstar"
    if level < 7:
        return 3, "antlar"
    if level < 9:
        return 4, "zetton"
    return 5, "belial"


@dataclass
class Attempt:
    question_id: str
    help_used: bool = False
    wrong_count: int = 0
    wrong_before_help: bool = False


@dataclass
class Session:
    id: str
    child_id: str
    question_ids: list[str]
    rewarded: set[str]
    review: list[str]
    results: list[str]
    ended: bool = False


class Store:
    """每个方法自带一个短事务；跨方法的训练状态从库里现读，不缓存。"""

    # ---------- 档案 ----------

    def profile(self, child_id: str) -> dict:
        with SessionLocal() as db:
            row = db.get(ProfileRow, child_id)
            if row is None:
                raise KeyError(f"unknown child: {child_id}")
            return row.to_dict()

    def list_profiles(self) -> list[dict]:
        with SessionLocal() as db:
            return [row.to_dict() for row in db.scalars(select(ProfileRow).order_by(ProfileRow.id))]

    def set_units(self, child_id: str, units: dict[str, bool]) -> dict:
        with SessionLocal() as db:
            row = db.get(ProfileRow, child_id)
            if row is None:
                raise KeyError(f"unknown child: {child_id}")
            for subject, learned in units.items():
                unit = db.scalar(
                    select(ProfileUnitRow).where(
                        ProfileUnitRow.profile_id == child_id, ProfileUnitRow.subject == subject
                    )
                )
                if unit is None:
                    db.add(ProfileUnitRow(profile_id=child_id, subject=subject, learned=learned))
                else:
                    unit.learned = learned
            db.commit()
            db.refresh(row)
            return row.to_dict()

    def save_progress(self, child_id: str, level: int, exp: int, exp_max: int, monster_hp: int) -> dict:
        with SessionLocal() as db:
            row = db.get(ProfileRow, child_id)
            if row is None:
                raise KeyError(f"unknown child: {child_id}")
            row.level = level
            row.exp = exp
            row.exp_max = exp_max
            row.monster_hp = monster_hp
            db.commit()
            return row.to_dict()

    # ---------- 题目 ----------

    def visible_questions(self, child_id: str) -> list[dict]:
        profile = self.profile(child_id)
        units = profile["units"]
        grade = profile["grade"]
        with SessionLocal() as db:
            rows = db.scalars(
                select(QuestionRow).where(QuestionRow.grade == grade).order_by(QuestionRow.id)
            )
            return [row.to_dict() for row in rows if units.get(row.subject) is True]

    def question(self, question_id: str) -> dict:
        # 以代码里的题库为准，保证 hint/explain 与单元信息一致
        if question_id in QUESTION_BY_ID:
            return QUESTION_BY_ID[question_id]
        with SessionLocal() as db:
            row = db.get(QuestionRow, question_id)
            if row is None:
                raise KeyError(f"unknown question: {question_id}")
            return row.to_dict()

    # ---------- 训练 ----------

    def start_session(self, child_id: str) -> Session:
        self.profile(child_id)
        questions = self.visible_questions(child_id)
        if not questions:
            raise ValueError("no visible questions: 该档案没有任何已勾选单元")
        session_id = uuid.uuid4().hex
        with SessionLocal() as db:
            db.add(SessionRow(
                id=session_id, child_id=child_id,
                question_ids=[q["id"] for q in questions],
                rewarded=[], review=[], results=[], ended=False,
            ))
            db.commit()
        return Session(
            id=session_id, child_id=child_id,
            question_ids=[q["id"] for q in questions],
            rewarded=set(), review=[], results=[],
        )

    def session(self, session_id: str, child_id: str) -> Session:
        with SessionLocal() as db:
            row = db.get(SessionRow, session_id)
            if row is None:
                raise KeyError(f"unknown session: {session_id}")
            # 越权：客户端传别的孩子 id 不能读到别人的训练
            if row.child_id != child_id:
                raise PermissionError("session belongs to another child")
            return Session(
                id=row.id, child_id=row.child_id, question_ids=list(row.question_ids or []),
                rewarded=set(row.rewarded or []), review=list(row.review or []),
                results=list(row.results or []), ended=row.ended,
            )

    def _attempt_row(self, db: OrmSession, session_id: str, question_id: str) -> AttemptRow:
        row = db.scalar(
            select(AttemptRow).where(
                AttemptRow.session_id == session_id, AttemptRow.question_id == question_id
            )
        )
        if row is None:
            row = AttemptRow(session_id=session_id, question_id=question_id)
            db.add(row)
            db.flush()
        return row

    def attempt(self, session: Session, question_id: str) -> Attempt:
        self.question(question_id)
        if question_id not in session.question_ids:
            raise PermissionError("question not in this session")
        with SessionLocal() as db:
            row = self._attempt_row(db, session.id, question_id)
            db.commit()
            return Attempt(
                question_id=row.question_id, help_used=row.help_used,
                wrong_count=row.wrong_count, wrong_before_help=row.wrong_before_help,
            )

    def mark_help(self, session: Session, question_id: str) -> None:
        """点了提示就算用过帮助，落库后才能让奖励按 8 点算。"""
        if question_id not in session.question_ids:
            raise PermissionError("question not in this session")
        with SessionLocal() as db:
            row = self._attempt_row(db, session.id, question_id)
            row.help_used = True
            row.wrong_before_help = row.wrong_before_help or row.wrong_count > 0
            db.commit()

    # ---------- 作答 ----------

    def submit(self, session: Session, question_id: str, selected: str | None, help_used: bool) -> dict:
        if question_id not in session.question_ids:
            raise PermissionError("question not in this session")
        question = self.question(question_id)
        with SessionLocal() as db:
            srow = db.get(SessionRow, session.id)
            if srow is None:
                raise KeyError(f"unknown session: {session.id}")
            arow = self._attempt_row(db, session.id, question_id)
            prow = db.get(ProfileRow, srow.child_id)
            if prow is None:
                raise KeyError(f"unknown child: {srow.child_id}")

            if help_used:
                arow.help_used = True
                arow.wrong_before_help = arow.wrong_before_help or arow.wrong_count > 0

            correct = question["kind"] == "choice" and selected == question.get("correct")
            hp_before = prow.monster_hp
            rewarded = set(srow.rewarded or [])
            results = list(srow.results or [])

            if not correct:
                arow.wrong_count += 1
                arow.outcome = "wrong"
                if arow.wrong_count < 2:
                    db.commit()
                    return {
                        "outcome": "wrong", "helped": arow.help_used, "exp_gain": 0,
                        "exp": prow.exp, "exp_max": prow.exp_max, "level": prow.level,
                        "leveled_up": False, "hp_before": hp_before, "hp_after": hp_before,
                        "explain": [], "correct": None,
                    }
                # 第二遍还错：给讲解与答案，记一次答错
                if "wrong" not in results:
                    results.append("wrong")
                srow.results = results
                db.commit()
                self._add_review(session.child_id, question["review"])
                return {
                    "outcome": "reveal", "helped": arow.help_used, "exp_gain": 0,
                    "exp": prow.exp, "exp_max": prow.exp_max, "level": prow.level,
                    "leveled_up": False, "hp_before": hp_before, "hp_after": hp_before,
                    "explain": list(question.get("explain", [])), "correct": question.get("correct"),
                }

            # 答对：同一训练里同一题只奖励一次
            exp_gain = 0
            if question_id not in rewarded:
                rewarded.add(question_id)
                srow.rewarded = sorted(rewarded)
                exp_gain = 8 if arow.help_used else question["reward"]
                prow.exp += exp_gain
                leveled = 0
                while prow.exp >= prow.exp_max:
                    prow.exp -= prow.exp_max
                    prow.level += 1
                    prow.exp_max += 60
                    leveled += 1
                prow.monster_hp = max(0, prow.monster_hp - question["attack"] * 3)
                arow.outcome = "helped" if arow.help_used else "independent"
                results.append(arow.outcome)
                srow.results = results
                db.commit()
                if arow.help_used:
                    self._add_review(session.child_id, question["review"])
                return {
                    "outcome": "correct", "helped": arow.help_used, "exp_gain": exp_gain,
                    "exp": prow.exp, "exp_max": prow.exp_max, "level": prow.level,
                    "leveled_up": leveled > 0, "hp_before": hp_before, "hp_after": prow.monster_hp,
                    "explain": [], "correct": None,
                }

            arow.outcome = "helped" if arow.help_used else "independent"
            db.commit()
            if arow.help_used:
                self._add_review(session.child_id, question["review"])
            return {
                "outcome": "correct", "helped": arow.help_used, "exp_gain": 0,
                "exp": prow.exp, "exp_max": prow.exp_max, "level": prow.level,
                "leveled_up": False, "hp_before": hp_before, "hp_after": prow.monster_hp,
                "explain": [], "correct": None,
            }

    def _add_review(self, child_id: str, title: str) -> None:
        if not title:
            return
        with SessionLocal() as db:
            exists = db.scalar(
                select(ReviewMarkRow).where(
                    ReviewMarkRow.child_id == child_id, ReviewMarkRow.title == title
                )
            )
            if exists is None:
                db.add(ReviewMarkRow(child_id=child_id, title=title))
                db.commit()

    def review_for(self, child_id: str) -> list[str]:
        with SessionLocal() as db:
            rows = db.scalars(
                select(ReviewMarkRow).where(ReviewMarkRow.child_id == child_id).order_by(ReviewMarkRow.id)
            )
            return [row.title for row in rows]

    def overview(self, child_id: str) -> dict:
        """家长端学习概况：按作答记录聚合，奖励与掌握分开看。"""
        profile = self.profile(child_id)
        visible = {q["id"]: q for q in QUESTION_BANK if child_id in q["child_ids"]}
        with SessionLocal() as db:
            rows = db.execute(
                select(AttemptRow, SessionRow)
                .join(SessionRow, AttemptRow.session_id == SessionRow.id)
                .where(SessionRow.child_id == child_id)
                .order_by(AttemptRow.id)
            ).all()
        records = []
        for attempt, _session in rows:
            meta = visible.get(attempt.question_id)
            if meta is None or attempt.outcome is None:
                continue
            records.append({
                "question_id": attempt.question_id,
                "subject": meta["subject"],
                "unit": meta["unit"],
                # title 用题干原文；review 是复习点，单独立字段
                "title": meta["stem"],
                "review_point": meta["review"],
                "outcome": attempt.outcome,  # independent / helped / wrong
                "help_used": attempt.help_used,
            })
        counts = {"independent": 0, "helped": 0, "wrong": 0}
        by_subject = {k: {"total": 0, "independent": 0, "helped": 0, "wrong": 0}
                      for k in ("math", "chinese", "english", "science")}
        for r in records:
            counts[r["outcome"]] += 1
            slot = by_subject[r["subject"]]
            slot["total"] += 1
            slot[r["outcome"]] += 1
        return {
            "child_id": child_id,
            "name": profile["name"],
            "grade": profile["grade"],
            "total": len(records),
            "counts": counts,
            "study_minutes": self.study_minutes(child_id, _today_start()),
            "by_subject": by_subject,
            "review": self.review_for(child_id),
            "records": records,
        }

    def end_session(self, session_id: str, child_id: str, duration_seconds: int = 0) -> None:
        with SessionLocal() as db:
            row = db.get(SessionRow, session_id)
            if row is None:
                raise KeyError(f"unknown session: {session_id}")
            if row.child_id != child_id:
                raise PermissionError("session belongs to another child")
            row.ended = True
            # 保留第一次收尾的时长：重复点保存不叠加
            if not row.duration_seconds:
                row.duration_seconds = max(0, int(duration_seconds))
                row.ended_at = datetime.now()
            db.commit()

    def study_minutes(self, child_id: str, since: datetime) -> int:
        """since 之后收尾的训练时长合计，四舍五入到分钟。"""
        with SessionLocal() as db:
            total = db.scalar(
                select(func.coalesce(func.sum(SessionRow.duration_seconds), 0)).where(
                    SessionRow.child_id == child_id,
                    SessionRow.ended.is_(True),
                    SessionRow.ended_at.is_not(None),
                    SessionRow.ended_at >= since,
                )
            )
        return int(round((total or 0) / 60))


def _today_start() -> datetime:
    now = datetime.now()
    return datetime(now.year, now.month, now.day)


store = Store()
