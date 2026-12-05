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
    MediaAttemptRow,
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
            if question_id not in rewarded:
                exp_gain, leveled = self._award(db, srow, prow, arow, question)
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

    def _award(
        self, db: OrmSession, srow: SessionRow, prow: ProfileRow, arow: AttemptRow, question: dict
    ) -> tuple[int, int]:
        """发奖：加经验、升级、扣血、写 rewarded 去重凭据。返回 (exp_gain, 升级次数)。"""
        rewarded = set(srow.rewarded or [])
        rewarded.add(question["id"])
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
        return exp_gain, leveled

    # ---------- 媒体作答 ----------

    def submit_media(
        self, session: Session, question_id: str, kind: str, media_ref: str, help_used: bool
    ) -> dict:
        """同一训练同一题只写一条；重试沿用原状态，不重复建。"""
        # 先判题目存在：未知题是 404，只有「属于别人训练」才是 403
        self.question(question_id)
        if question_id not in session.question_ids:
            raise PermissionError("question not in this session")
        with SessionLocal() as db:
            srow = db.get(SessionRow, session.id)
            if srow is None:
                raise KeyError(f"unknown session: {session.id}")
            row = db.scalar(
                select(MediaAttemptRow).where(
                    MediaAttemptRow.session_id == session.id,
                    MediaAttemptRow.question_id == question_id,
                )
            )
            if row is None:
                # 孩子端可能不知道是否用过提示：账号上已有 attempt 记录时以它为准
                arow = db.scalar(
                    select(AttemptRow).where(
                        AttemptRow.session_id == session.id,
                        AttemptRow.question_id == question_id,
                    )
                )
                used = help_used or bool(arow and arow.help_used)
                row = MediaAttemptRow(
                    child_id=srow.child_id, session_id=session.id, question_id=question_id,
                    media_kind=kind, media_ref=media_ref, help_used=used,
                )
                db.add(row)
                db.commit()
                db.refresh(row)
            return _media_dict(row)

    def review_media(self, child_id: str, attempt_id: int, decision: str) -> dict:
        """家长复核待确认作答。

        重复确认答对走幂等（返回 0 经验而非报错），因为网络重试不该让家长看到失败；
        改判（已确认答错再确认答对、或已确认答对再确认答错）一律拒绝，原结论不覆盖。
        """
        if decision not in ("correct", "wrong"):
            raise ValueError("unsupported decision")
        with SessionLocal() as db:
            row = db.get(MediaAttemptRow, attempt_id)
            if row is None:
                raise KeyError(f"unknown media attempt: {attempt_id}")
            # 记录存在但归属别的档案：越权给 403，和未知记录（404）区分开
            if row.child_id != child_id:
                raise PermissionError("media attempt belongs to another child")
            prow = db.get(ProfileRow, child_id)
            srow = db.get(SessionRow, row.session_id)
            question = self.question(row.question_id)
            exp_gain = 0
            if row.status != "pending":
                # 已处理：只有「再次确认答对」保留幂等，其余（含改判）一律拒绝，原结论不覆盖
                if not (decision == "correct" and row.status == "confirmed_correct"):
                    raise ValueError("already reviewed")
            elif decision == "wrong":
                # 确认答错只落结论：不动经验/等级/血量、不发奖、不新增错题、不改需要复习
                row.status = "confirmed_wrong"
                row.reviewed_at = datetime.now()
                db.commit()
                return {"exp_gain": 0, "status": row.status}
            elif row.question_id not in set(srow.rewarded or []):
                arow = self._attempt_row(db, row.session_id, row.question_id)
                # 复核时以 attempt 的行为准：媒体记录只是提交那一刻的快照
                row.help_used = arow.help_used or row.help_used
                exp_gain, _ = self._award(db, srow, prow, arow, question)
                arow.outcome = "helped" if arow.help_used else "independent"
                srow.results = list(srow.results or []) + [arow.outcome]
            if row.status == "pending":
                row.status = "confirmed_correct"
                row.reviewed_at = datetime.now()
            db.commit()
            return {"exp_gain": exp_gain, "status": row.status}

    def media_pending(self, child_id: str) -> list[dict]:
        return self._media_list(child_id, pending=True)

    def media_processed(self, child_id: str) -> list[dict]:
        return self._media_list(child_id, pending=False)

    def _media_list(self, child_id: str, pending: bool) -> list[dict]:
        # 家长端要题干与单元才能看清这是哪道题；正确答案与讲解仍不下发。
        visible = {q["id"]: q for q in QUESTION_BANK if child_id in q["child_ids"]}
        with SessionLocal() as db:
            if pending:
                cond = MediaAttemptRow.status == "pending"
            else:
                cond = MediaAttemptRow.status != "pending"
            rows = db.scalars(
                select(MediaAttemptRow)
                .where(MediaAttemptRow.child_id == child_id, cond)
                .order_by(MediaAttemptRow.id)
            )
            out = []
            for row in rows:
                item = _media_dict(row)
                meta = visible.get(row.question_id) or {}
                item["subject"] = meta.get("subject", "")
                item["unit"] = meta.get("unit", "")
                item["stem"] = meta.get("stem", "")
                item["reward"] = meta.get("reward", 0)
                out.append(item)
            return out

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
            media = db.scalars(
                select(MediaAttemptRow).where(MediaAttemptRow.child_id == child_id)
                .order_by(MediaAttemptRow.id)
            ).all()
            # 媒体作答按「档案+训练+题」锚定 attempt 行；口径：媒体作答的复核状态就是这道题的最终判定，
            # 复核答对时用当时的 help_used 区分独立/帮助，避免同题出现两行互相矛盾。
            media_by_key = {(m.session_id, m.question_id): m for m in media}
            media_done = {key: _media_outcome(m) for key, m in media_by_key.items() if m.status != "pending"}
        records = _merge_records(rows, media_by_key, media_done, visible)
        counts = {"total": 0, "independent": 0, "helped": 0, "wrong": 0, "pending": 0}
        by_subject = {k: {"total": 0, "independent": 0, "helped": 0, "wrong": 0, "pending": 0}
                      for k in ("math", "chinese", "english", "science")}
        for r in records:
            counts["total"] += 1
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


def _merge_records(rows, media_by_key: dict, media_done: dict, visible: dict) -> list[dict]:
    """把 attempts 与媒体作答合成一行一题的记录。

    媒体作答按「档案+训练+题」锚到 attempt 行：有媒体记录时以它的复核状态为准，
    同一题不出现两行；只提交了媒体、还没产生 attempt 行的，按媒体记录补一条。
    """
    records: list[dict] = []
    seen_media: set = set()
    seen_done: set = set()
    for attempt, session in rows:
        meta = visible.get(attempt.question_id)
        if meta is None:
            continue
        key = (session.id, attempt.question_id)
        media_row = media_by_key.get(key)
        if media_row is not None:
            seen_media.add(key)
            if media_row.status == "pending":
                records.append(_overview_record(meta, "pending", media_row.help_used))
                continue
            if key in seen_done:
                continue
            seen_done.add(key)
            records.append(_overview_record(meta, media_done[key], media_row.help_used))
            continue
        if attempt.outcome is None:
            continue
        records.append(_overview_record(meta, attempt.outcome, attempt.help_used))

    for key, m in media_by_key.items():
        if m.status != "pending" or key in seen_done or key in seen_media:
            continue
        meta = visible.get(m.question_id)
        if meta is None:
            continue
        records.append(_overview_record(meta, "pending", m.help_used))
    return records


def _media_outcome(row: MediaAttemptRow) -> str:
    # 复核结论映射到概况的完成方式：答错记 wrong；答对按是否用过提示区分独立/帮助
    if row.status == "confirmed_wrong":
        return "wrong"
    return "helped" if row.help_used else "independent"


def _overview_record(meta: dict, outcome: str, help_used: bool) -> dict:
    return {
        "question_id": meta["id"],
        "subject": meta["subject"],
        "unit": meta["unit"],
        # title 用题干原文；review 是复习点，单独立字段
        "title": meta["stem"],
        "review_point": meta["review"],
        "outcome": outcome,
        "help_used": help_used,
    }


def _media_dict(row: MediaAttemptRow) -> dict:
    return {
        "id": row.id, "child_id": row.child_id, "session_id": row.session_id,
        "question_id": row.question_id, "media_kind": row.media_kind,
        "media_ref": row.media_ref, "status": row.status, "help_used": row.help_used,
        "created_at": row.created_at.isoformat() if row.created_at else None,
        "reviewed_at": row.reviewed_at.isoformat() if row.reviewed_at else None,
    }


store = Store()
