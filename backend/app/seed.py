"""建表 + 灌种子数据。启动时跑一次，已存在则跳过。"""

from sqlalchemy import select

from .db import Base, SessionLocal, engine
from .questions import QUESTION_BANK
from .tables import ProfileRow, ProfileUnitRow, QuestionRow

PROFILE_SEED = [
    {
        "id": "p3", "name": "小星", "grade": "三年级", "hero_id": "zero",
        "level": 6, "exp": 486, "exp_max": 500, "monster_hp": 100,
        "units": {"math": True, "chinese": True, "english": True, "science": True},
    },
    {
        "id": "p4", "name": "小舟", "grade": "四年级", "hero_id": None,
        "level": 1, "exp": 0, "exp_max": 300, "monster_hp": 100,
        "units": {"math": True, "chinese": True, "english": True, "science": False},
    },
]

# 题目归属哪个年级：seed 时按 child_ids 里的 p3/p4 映射
GRADE_OF_CHILD = {"p3": "三年级", "p4": "四年级"}


def create_all() -> None:
    Base.metadata.create_all(engine)


def seed() -> None:
    with SessionLocal() as db:
        if db.scalar(select(ProfileRow).limit(1)) is None:
            for p in PROFILE_SEED:
                row = ProfileRow(
                    id=p["id"], name=p["name"], grade=p["grade"], hero_id=p["hero_id"],
                    level=p["level"], exp=p["exp"], exp_max=p["exp_max"], monster_hp=p["monster_hp"],
                )
                db.add(row)
                for subject, learned in p["units"].items():
                    db.add(ProfileUnitRow(profile_id=p["id"], subject=subject, learned=learned))

        if db.scalar(select(QuestionRow).limit(1)) is None:
            for q in QUESTION_BANK:
                grade = GRADE_OF_CHILD[q["child_ids"][0]]
                db.add(QuestionRow(
                    id=q["id"], grade=grade, subject=q["subject"], kind=q["kind"],
                    unit=q["unit"], stem=q["stem"], passage=q.get("passage"),
                    sentence=q.get("sentence"), focus_word=q.get("focus_word"),
                    prompt=q.get("prompt"), art=q.get("art"), options=q.get("options", []),
                    correct=q.get("correct"), hint=q.get("hint", []), explain=q.get("explain", []),
                    review=q.get("review", ""), attack=q.get("attack", 0),
                    reward=q.get("reward", 0), support=q.get("support", "演示题 · 非教材原文"),
                ))
        db.commit()


def init_db() -> None:
    create_all()
    seed()
