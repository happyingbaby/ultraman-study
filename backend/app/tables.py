"""表结构。

题目按孩子所属年级归属，不按 child_id 硬绑——同年级的另一个孩子也能用同一批题。
"""

from datetime import datetime

from sqlalchemy import JSON, Boolean, DateTime, ForeignKey, Integer, String, Text, UniqueConstraint
from sqlalchemy.orm import Mapped, mapped_column, relationship

from .db import Base


class ProfileRow(Base):
    __tablename__ = "profiles"

    id: Mapped[str] = mapped_column(String(16), primary_key=True)
    name: Mapped[str] = mapped_column(String(32))
    grade: Mapped[str] = mapped_column(String(16))
    hero_id: Mapped[str | None] = mapped_column(String(32), nullable=True)
    level: Mapped[int] = mapped_column(Integer, default=1)
    exp: Mapped[int] = mapped_column(Integer, default=0)
    exp_max: Mapped[int] = mapped_column(Integer, default=300)
    monster_hp: Mapped[int] = mapped_column(Integer, default=100)

    units: Mapped[list["ProfileUnitRow"]] = relationship(
        back_populates="profile", cascade="all, delete-orphan", lazy="selectin"
    )

    def units_dict(self) -> dict[str, bool]:
        return {u.subject: u.learned for u in self.units}

    def to_dict(self) -> dict:
        return {
            "id": self.id, "name": self.name, "grade": self.grade, "hero_id": self.hero_id,
            "level": self.level, "exp": self.exp, "exp_max": self.exp_max,
            "monster_hp": self.monster_hp, "units": self.units_dict(),
        }


class ProfileUnitRow(Base):
    __tablename__ = "profile_units"
    __table_args__ = (UniqueConstraint("profile_id", "subject", name="uq_profile_subject"),)

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    profile_id: Mapped[str] = mapped_column(ForeignKey("profiles.id", ondelete="CASCADE"))
    subject: Mapped[str] = mapped_column(String(16))
    learned: Mapped[bool] = mapped_column(Boolean, default=False)

    profile: Mapped[ProfileRow] = relationship(back_populates="units")


class QuestionRow(Base):
    __tablename__ = "questions"

    id: Mapped[str] = mapped_column(String(32), primary_key=True)
    grade: Mapped[str] = mapped_column(String(16), index=True)
    subject: Mapped[str] = mapped_column(String(16))
    kind: Mapped[str] = mapped_column(String(16))
    unit: Mapped[str] = mapped_column(String(64))
    stem: Mapped[str] = mapped_column(Text)
    passage: Mapped[str | None] = mapped_column(Text, nullable=True)
    sentence: Mapped[str | None] = mapped_column(Text, nullable=True)
    focus_word: Mapped[str | None] = mapped_column(String(64), nullable=True)
    prompt: Mapped[str | None] = mapped_column(Text, nullable=True)
    art: Mapped[str | None] = mapped_column(String(32), nullable=True)
    options: Mapped[list] = mapped_column(JSON, default=list)
    correct: Mapped[str | None] = mapped_column(String(8), nullable=True)
    hint: Mapped[list] = mapped_column(JSON, default=list)
    explain: Mapped[list] = mapped_column(JSON, default=list)
    review: Mapped[str] = mapped_column(String(128), default="")
    attack: Mapped[int] = mapped_column(Integer, default=0)
    reward: Mapped[int] = mapped_column(Integer, default=0)
    support: Mapped[str] = mapped_column(String(64), default="演示题 · 非教材原文")

    def to_dict(self) -> dict:
        return {
            "id": self.id, "grade": self.grade, "subject": self.subject, "kind": self.kind,
            "unit": self.unit, "stem": self.stem, "passage": self.passage,
            "sentence": self.sentence, "focus_word": self.focus_word, "prompt": self.prompt,
            "art": self.art, "options": self.options or [], "correct": self.correct,
            "hint": self.hint or [], "explain": self.explain or [], "review": self.review,
            "attack": self.attack, "reward": self.reward, "support": self.support,
        }


class SessionRow(Base):
    __tablename__ = "sessions"

    id: Mapped[str] = mapped_column(String(32), primary_key=True)
    child_id: Mapped[str] = mapped_column(ForeignKey("profiles.id"), index=True)
    question_ids: Mapped[list] = mapped_column(JSON, default=list)
    # 奖励凭据：已发过奖的题号
    rewarded: Mapped[list] = mapped_column(JSON, default=list)
    review: Mapped[list] = mapped_column(JSON, default=list)
    results: Mapped[list] = mapped_column(JSON, default=list)
    ended: Mapped[bool] = mapped_column(Boolean, default=False)
    # 收尾时上报的训练时长（秒）；家长端学习时间按天累加
    duration_seconds: Mapped[int] = mapped_column(Integer, default=0)
    ended_at: Mapped[datetime | None] = mapped_column(DateTime, nullable=True)


class AttemptRow(Base):
    __tablename__ = "attempts"
    __table_args__ = (UniqueConstraint("session_id", "question_id", name="uq_session_question"),)

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    session_id: Mapped[str] = mapped_column(ForeignKey("sessions.id", ondelete="CASCADE"))
    question_id: Mapped[str] = mapped_column(String(32))
    help_used: Mapped[bool] = mapped_column(Boolean, default=False)
    wrong_count: Mapped[int] = mapped_column(Integer, default=0)
    wrong_before_help: Mapped[bool] = mapped_column(Boolean, default=False)
    # 最近一次判定：independent / helped / wrong；家长端概况按这个统计完成方式
    outcome: Mapped[str | None] = mapped_column(String(16), nullable=True)


class ReviewMarkRow(Base):
    """档案级复习标记：跨训练保留。"""

    __tablename__ = "review_marks"
    __table_args__ = (UniqueConstraint("child_id", "title", name="uq_child_review"),)

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    child_id: Mapped[str] = mapped_column(ForeignKey("profiles.id"), index=True)
    title: Mapped[str] = mapped_column(String(128))


class MediaAttemptRow(Base):
    """媒体作答：初评不确定，进待确认，等家长复核；不占用 attempts.outcome。"""

    __tablename__ = "media_attempts"
    __table_args__ = (UniqueConstraint("child_id", "session_id", "question_id", name="uq_media_attempt"),)

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    child_id: Mapped[str] = mapped_column(ForeignKey("profiles.id"), index=True)
    session_id: Mapped[str] = mapped_column(ForeignKey("sessions.id", ondelete="CASCADE"), index=True)
    question_id: Mapped[str] = mapped_column(String(32))
    media_kind: Mapped[str] = mapped_column(String(8))  # record / photo，与题目 kind 一致
    # 占位引用串（OSS 对象键）；上传链路未接，先存字符串
    media_ref: Mapped[str] = mapped_column(String(255), default="")
    # pending / confirmed_correct / confirmed_wrong
    # 要装下 confirmed_correct（17 字符）；开发库需手工 ALTER，见下方说明
    status: Mapped[str] = mapped_column(String(24), default="pending")
    help_used: Mapped[bool] = mapped_column(Boolean, default=False)
    created_at: Mapped[datetime] = mapped_column(DateTime, default=datetime.now)
    reviewed_at: Mapped[datetime | None] = mapped_column(DateTime, nullable=True)
