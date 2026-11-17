"""孩子端接口。第一批只服务 iPad 本机，不含登录与家长端。

启动：backend/.venv/bin/uvicorn app.main:app --reload --port 8000
"""

from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware

from .models import (
    HintResponse,
    MediaAttempt,
    MediaReviewRequest,
    MediaSubmitRequest,
    OverviewResponse,
    ProfileSummary,
    QuestionPublic,
    SaveProgressRequest,
    SessionState,
    SetUnitsRequest,
    StartSessionRequest,
    SubmitRequest,
    SubmitResult,
)
from .seed import init_db
from .store import stage_for, store

app = FastAPI(title="Ultraman Study API", version="0.1.0")

# shortcut: 家长端网页在本机另一个端口打开，先全放开；上线前收敛到 ultraman.fdeline.com。
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.on_event("startup")
def _startup() -> None:
    init_db()


def _public_question(q: dict) -> QuestionPublic:
    return QuestionPublic(
        id=q["id"],
        subject=q["subject"],
        kind=q["kind"],
        stem=q["stem"],
        unit=q["unit"],
        passage=q.get("passage"),
        sentence=q.get("sentence"),
        focus_word=q.get("focus_word"),
        prompt=q.get("prompt"),
        art=q.get("art"),
        options=q.get("options", []),
        reward=q.get("reward", 0),
        support=q.get("support", "演示题 · 非教材原文"),
    )


def _profile_summary(profile: dict) -> ProfileSummary:
    return ProfileSummary(
        id=profile["id"], name=profile["name"], grade=profile["grade"],
        hero_id=profile["hero_id"], level=profile["level"], exp=profile["exp"],
        exp_max=profile["exp_max"], monster_hp=profile["monster_hp"],
        units=profile["units"],
    )


def _get_profile(child_id: str) -> dict:
    try:
        return store.profile(child_id)
    except KeyError:
        raise HTTPException(status_code=404, detail=f"未知档案 {child_id}") from None


@app.get("/health")
def health() -> dict:
    return {"status": "ok"}


@app.get("/profiles", response_model=list[ProfileSummary])
def list_profiles() -> list[ProfileSummary]:
    return [_profile_summary(p) for p in store.list_profiles()]


@app.get("/profiles/{child_id}", response_model=ProfileSummary)
def get_profile(child_id: str) -> ProfileSummary:
    return _profile_summary(_get_profile(child_id))


@app.post("/sessions", response_model=SessionState)
def start_session(req: StartSessionRequest) -> SessionState:
    profile = _get_profile(req.child_id)
    try:
        session = store.start_session(req.child_id)
    except ValueError as exc:
        raise HTTPException(status_code=409, detail=str(exc)) from None
    stage, monster_id = stage_for(profile["level"])
    return SessionState(
        session_id=session.id,
        child_id=req.child_id,
        questions=[_public_question(store.question(qid)) for qid in session.question_ids],
        level=profile["level"], exp=profile["exp"], exp_max=profile["exp_max"],
        monster_hp=profile["monster_hp"], stage=stage, monster_id=monster_id,
    )


@app.get("/sessions/{session_id}/questions/{question_id}/hint", response_model=HintResponse)
def get_hint(session_id: str, question_id: str, child_id: str, step: int = 0) -> HintResponse:
    try:
        session = store.session(session_id, child_id)
        store.mark_help(session, question_id)
        question = store.question(question_id)
    except KeyError as exc:
        raise HTTPException(status_code=404, detail=str(exc)) from None
    except PermissionError as exc:
        raise HTTPException(status_code=403, detail=str(exc)) from None
    hints = list(question.get("hint", []))
    used = min(step + 1, len(hints))
    return HintResponse(hints=hints[:used], used=used)


@app.post("/sessions/{session_id}/submit", response_model=SubmitResult)
def submit(session_id: str, req: SubmitRequest) -> SubmitResult:
    try:
        session = store.session(session_id, req.child_id)
        result = store.submit(session, req.question_id, req.selected, req.help_used)
    except KeyError as exc:
        raise HTTPException(status_code=404, detail=str(exc)) from None
    except PermissionError as exc:
        raise HTTPException(status_code=403, detail=str(exc)) from None
    return SubmitResult(**result)


@app.post("/sessions/{session_id}/save")
def save_session(session_id: str, req: SaveProgressRequest) -> dict:
    try:
        session = store.session(session_id, req.child_id)
    except KeyError as exc:
        raise HTTPException(status_code=404, detail=str(exc)) from None
    except PermissionError as exc:
        raise HTTPException(status_code=403, detail=str(exc)) from None
    store.end_session(session_id, req.child_id, req.duration_seconds)
    profile = store.save_progress(
        req.child_id, req.level, req.exp, req.exp_max, req.monster_hp
    )
    return {"saved": True, "profile": _profile_summary(profile).model_dump()}


@app.put("/profiles/{child_id}/units", response_model=ProfileSummary)
def set_units(child_id: str, req: SetUnitsRequest) -> ProfileSummary:
    """家长端勾选已学单元。只影响之后的出题范围，不改动已有记录。"""
    _get_profile(child_id)
    return _profile_summary(store.set_units(child_id, req.units))


@app.get("/profiles/{child_id}/overview", response_model=OverviewResponse)
def overview(child_id: str) -> OverviewResponse:
    _get_profile(child_id)
    return OverviewResponse(**store.overview(child_id))


@app.get("/profiles/{child_id}/review")
def review(child_id: str) -> dict:
    _get_profile(child_id)
    return {"review": store.review_for(child_id)}


@app.post("/sessions/{sid}/media", response_model=MediaAttempt)
def submit_media(sid: str, req: MediaSubmitRequest) -> MediaAttempt:
    try:
        session = store.session(sid, req.child_id)
        return MediaAttempt(**store.submit_media(
            session, req.question_id, req.kind, req.media_ref, req.help_used
        ))
    except KeyError:
        raise HTTPException(status_code=404, detail="not found")
    except PermissionError:
        raise HTTPException(status_code=403, detail="forbidden")


@app.get("/profiles/{child_id}/media/pending", response_model=list[MediaAttempt])
def media_pending(child_id: str) -> list[MediaAttempt]:
    _get_profile(child_id)
    return [MediaAttempt(**item) for item in store.media_pending(child_id)]


@app.get("/profiles/{child_id}/media/processed", response_model=list[MediaAttempt])
def media_processed(child_id: str) -> list[MediaAttempt]:
    _get_profile(child_id)
    return [MediaAttempt(**item) for item in store.media_processed(child_id)]


@app.post("/profiles/{child_id}/media/{attempt_id}/review")
def review_media(child_id: str, attempt_id: int, req: MediaReviewRequest) -> dict:
    _get_profile(child_id)
    try:
        result = store.review_media(child_id, attempt_id, req.decision)
    except KeyError as exc:
        raise HTTPException(status_code=404, detail=str(exc)) from None
    except PermissionError:
        raise HTTPException(status_code=403, detail="forbidden") from None
    except ValueError as exc:
        raise HTTPException(status_code=409, detail=str(exc)) from None
    # 回写状态，孩子端或家长端刷新即可看到结论与补发结果
    processed = store.media_processed(child_id)
    item = next(i for i in processed if i["id"] == attempt_id)
    item["exp_gain"] = result["exp_gain"]
    return item
