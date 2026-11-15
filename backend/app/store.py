"""内存数据仓库：档案、训练、作答、奖励凭据。

shortcut: 全部状态在进程内存里，重启即丢；接入 MySQL 时替换本模块，接口层不动。
"""

from __future__ import annotations

import uuid
from dataclasses import dataclass, field

from .questions import QUESTION_BANK, QUESTION_BY_ID

SEED_PROFILES: dict[str, dict] = {
    "p3": {
        "id": "p3", "name": "小星", "grade": "三年级", "hero_id": "zero",
        "level": 6, "exp": 486, "exp_max": 500, "monster_hp": 100,
        "units": {"math": True, "chinese": True, "english": True, "science": True},
    },
    "p4": {
        "id": "p4", "name": "小舟", "grade": "四年级", "hero_id": None,
        "level": 1, "exp": 0, "exp_max": 300, "monster_hp": 100,
        "units": {"math": True, "chinese": True, "english": True, "science": False},
    },
}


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
    help_used: bool
    wrong_count: int = 0
    wrong_before_help: bool = False


@dataclass
class Session:
    id: str
    child_id: str
    question_ids: list[str]
    attempts: dict[str, Attempt] = field(default_factory=dict)
    # 奖励凭据：同一训练里同一道题只发一次
    rewarded: set[str] = field(default_factory=set)
    review: list[str] = field(default_factory=list)
    results: list[str] = field(default_factory=list)
    ended: bool = False


class Store:
    def __init__(self) -> None:
        self.profiles: dict[str, dict] = {k: {**v, "units": dict(v["units"])} for k, v in SEED_PROFILES.items()}
        self.sessions: dict[str, Session] = {}
        self.review: dict[str, list[str]] = {child_id: [] for child_id in self.profiles}

    # ---------- 档案 ----------

    def profile(self, child_id: str) -> dict:
        if child_id not in self.profiles:
            raise KeyError(f"unknown child: {child_id}")
        return self.profiles[child_id]

    def list_profiles(self) -> list[dict]:
        return list(self.profiles.values())

    def set_units(self, child_id: str, units: dict[str, bool]) -> dict:
        profile = self.profile(child_id)
        profile["units"].update(units)
        return profile

    def save_progress(self, child_id: str, level: int, exp: int, exp_max: int, monster_hp: int) -> dict:
        profile = self.profile(child_id)
        profile.update(level=level, exp=exp, exp_max=exp_max, monster_hp=monster_hp)
        return profile

    # ---------- 题目 ----------

    def visible_questions(self, child_id: str) -> list[dict]:
        profile = self.profile(child_id)
        units = profile["units"]
        return [
            q for q in QUESTION_BANK
            if child_id in q["child_ids"] and units.get(q["subject"]) is True
        ]

    def question(self, question_id: str) -> dict:
        if question_id not in QUESTION_BY_ID:
            raise KeyError(f"unknown question: {question_id}")
        return QUESTION_BY_ID[question_id]

    # ---------- 训练 ----------

    def start_session(self, child_id: str) -> Session:
        profile = self.profile(child_id)
        questions = self.visible_questions(child_id)
        if not questions:
            raise ValueError("no visible questions: 该档案没有任何已勾选单元")
        session = Session(
            id=uuid.uuid4().hex,
            child_id=child_id,
            question_ids=[q["id"] for q in questions],
        )
        self.sessions[session.id] = session
        return session

    def session(self, session_id: str, child_id: str) -> Session:
        session = self.sessions.get(session_id)
        if session is None:
            raise KeyError(f"unknown session: {session_id}")
        # 越权：客户端传别的孩子 id 不能读到别人的训练
        if session.child_id != child_id:
            raise PermissionError("session belongs to another child")
        return session

    def attempt(self, session: Session, question_id: str) -> Attempt:
        question = self.question(question_id)
        if question_id not in session.question_ids:
            raise PermissionError("question not in this session")
        return session.attempts.setdefault(question_id, Attempt(question_id=question_id, help_used=False))

    # ---------- 作答 ----------

    def submit(self, session: Session, question_id: str, selected: str | None, help_used: bool) -> dict:
        question = self.question(question_id)
        attempt = self.attempt(session, question_id)
        profile = self.profile(session.child_id)

        if help_used:
            attempt.help_used = True
            attempt.wrong_before_help = attempt.wrong_before_help or attempt.wrong_count > 0

        correct = question["kind"] == "choice" and selected == question.get("correct")
        hp_before = profile["monster_hp"]

        if not correct:
            attempt.wrong_count += 1
            if attempt.wrong_count < 2:
                return {
                    "outcome": "wrong", "helped": attempt.help_used, "exp_gain": 0,
                    "exp": profile["exp"], "exp_max": profile["exp_max"], "level": profile["level"],
                    "leveled_up": False, "hp_before": hp_before, "hp_after": hp_before,
                    "explain": [], "correct": None,
                }
            # 第二遍还错：给讲解与答案，记一次答错
            if question_id not in session.results:
                session.results.append("wrong")
            self._add_review(session, question["review"])
            return {
                "outcome": "reveal", "helped": attempt.help_used, "exp_gain": 0,
                "exp": profile["exp"], "exp_max": profile["exp_max"], "level": profile["level"],
                "leveled_up": False, "hp_before": hp_before, "hp_after": hp_before,
                "explain": list(question.get("explain", [])), "correct": question.get("correct"),
            }

        # 答对：同一训练里同一题只奖励一次
        level_before = profile["level"]
        exp_gain = 0
        if question_id not in session.rewarded:
            session.rewarded.add(question_id)
            exp_gain = 8 if attempt.help_used else question["reward"]
            profile["exp"] += exp_gain
            leveled = 0
            while profile["exp"] >= profile["exp_max"]:
                profile["exp"] -= profile["exp_max"]
                profile["level"] += 1
                profile["exp_max"] += 60
                leveled += 1
            profile["monster_hp"] = max(0, profile["monster_hp"] - question["attack"] * 3)
            session.results.append("helped" if attempt.help_used else "independent")
            if attempt.help_used:
                self._add_review(session, question["review"])

        return {
            "outcome": "correct", "helped": attempt.help_used, "exp_gain": exp_gain,
            "exp": profile["exp"], "exp_max": profile["exp_max"], "level": profile["level"],
            "leveled_up": profile["level"] > level_before,
            "hp_before": hp_before, "hp_after": profile["monster_hp"],
            "explain": [], "correct": None,
        }

    def _add_review(self, session: Session, title: str) -> None:
        if title and title not in session.review:
            session.review.append(title)
        bucket = self.review.setdefault(session.child_id, [])
        if title and title not in bucket:
            bucket.append(title)

    def review_for(self, child_id: str) -> list[str]:
        return list(self.review.get(child_id, []))


store = Store()
