"""接口数据结构。

字段命名跟孩子端 SwiftUI 模型保持一致（snake_case），孩子端解码时用 CodingKeys 或自定义 decoder 映射。
"""

from typing import Literal

from pydantic import BaseModel, Field

Subject = Literal["math", "chinese", "english", "science"]
QuestionKind = Literal["choice", "record", "photo"]
# 媒体作答：类型与题目 kind 对应；状态见 ADR 0003「待确认」
MediaKind = Literal["record", "photo"]
MediaStatus = Literal["pending", "confirmed_correct", "confirmed_wrong"]
ReviewDecision = Literal["correct", "wrong"]
# 独立完成 / 帮助后完成 / 待确认；不确定不是答错，所以单独一个状态
ResultKind = Literal["independent", "helped", "pending", "wrong"]


class AnswerOption(BaseModel):
    id: str
    label: str
    shape: str | None = None


class ProfileSummary(BaseModel):
    id: str
    name: str
    grade: str
    hero_id: str | None
    level: int
    exp: int
    exp_max: int
    monster_hp: int
    units: dict[Subject, bool]


class QuestionPublic(BaseModel):
    """下发给孩子的题目：不含 correct / explain，避免答案提前暴露。"""

    id: str
    subject: Subject
    kind: QuestionKind
    stem: str
    unit: str
    passage: str | None = None
    sentence: str | None = None
    focus_word: str | None = None
    prompt: str | None = None
    art: str | None = None
    options: list[AnswerOption] = Field(default_factory=list)
    reward: int = 0
    support: str = "演示题 · 非教材原文"


class StartSessionRequest(BaseModel):
    child_id: str


class SessionState(BaseModel):
    session_id: str
    child_id: str
    questions: list[QuestionPublic]
    level: int
    exp: int
    exp_max: int
    monster_hp: int
    stage: int
    monster_id: str


class SubmitRequest(BaseModel):
    child_id: str
    question_id: str
    selected: str | None = None
    help_used: bool = False


class SubmitResult(BaseModel):
    outcome: Literal["correct", "wrong", "reveal"]
    helped: bool
    exp_gain: int
    exp: int
    exp_max: int
    level: int
    leveled_up: bool
    hp_before: int
    hp_after: int
    # 第二遍还错才给讲解和正确答案；第一遍错只返回"再试一次"
    explain: list[str] = Field(default_factory=list)
    correct: str | None = None


class HintResponse(BaseModel):
    hints: list[str]
    used: int


class SubjectCount(BaseModel):
    total: int = 0
    independent: int = 0
    helped: int = 0
    wrong: int = 0
    # 待确认单列：初评不确定既不算完成也不算答错
    pending: int = 0


class OverviewRecord(BaseModel):
    question_id: str
    subject: Subject
    unit: str
    title: str
    review_point: str = ""
    outcome: Literal["independent", "helped", "pending", "wrong"]
    help_used: bool


class OverviewResponse(BaseModel):
    """家长端学习概况：不带正确答案与讲解。"""

    child_id: str
    name: str
    grade: str
    total: int
    counts: SubjectCount
    study_minutes: int = 0
    by_subject: dict[Subject, SubjectCount]
    review: list[str]
    records: list[OverviewRecord]


class SetUnitsRequest(BaseModel):
    # 只提交这次点过的科目，没提交的保持原值
    units: dict[Subject, bool]


class SaveProgressRequest(BaseModel):
    child_id: str
    level: int
    exp: int
    exp_max: int
    monster_hp: int
    # 这一轮训练实际用时（秒）；缺省按 0 记
    duration_seconds: int = 0


class MediaSubmitRequest(BaseModel):
    child_id: str
    question_id: str
    # 与题目 kind 对应：record=录音，photo=照片
    kind: MediaKind
    media_ref: str = ""
    help_used: bool = False


class MediaAttempt(BaseModel):
    """载荷刻意不含 correct / explain：初评不确定才进待确认。"""

    id: int
    child_id: str
    session_id: str
    question_id: str
    media_kind: MediaKind
    media_ref: str = ""
    status: MediaStatus
    help_used: bool = False
    created_at: str | None = None
    reviewed_at: str | None = None
    # 列表用：家长端要知道这是哪道题；正确答案与讲解仍然不下发
    subject: str = ""
    unit: str = ""
    stem: str = ""
    reward: int = 0


class MediaReviewRequest(BaseModel):
    # 取值 correct / wrong；已处理的记录再提交由 store 判 409
    decision: ReviewDecision


class MediaReviewResult(BaseModel):
    exp_gain: int
    status: MediaStatus
