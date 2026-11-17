"""接口行为测试：覆盖 backend-domain-draft.md 里「实现时应通过的场景」。"""

import pytest
from fastapi.testclient import TestClient

from app.db import engine
from app.main import app
from app.seed import create_all, seed
from app.tables import Base


@pytest.fixture()
def client():
    # 每个测试重建表，避免奖励与进度互相污染。库地址由 conftest.py 指向 ultraman_test。
    Base.metadata.drop_all(engine)
    create_all()
    seed()
    return TestClient(app)


def _start(client, child_id="p3"):
    resp = client.post("/sessions", json={"child_id": child_id})
    assert resp.status_code == 200, resp.text
    return resp.json()


def test_health(client):
    assert client.get("/health").json() == {"status": "ok"}


def test_profiles_have_units(client):
    profiles = client.get("/profiles").json()
    assert {p["id"] for p in profiles} == {"p3", "p4"}
    assert profiles[1]["units"]["science"] is False


def test_question_payload_hides_answer(client):
    session = _start(client)
    q = session["questions"][0]
    assert "correct" not in q
    assert "explain" not in q


def test_unchecked_subject_not_in_session(client):
    session = _start(client, "p4")
    subjects = {q["subject"] for q in session["questions"]}
    assert "science" not in subjects  # 四年级科学未勾选


def test_correct_answer_rewards_once(client):
    session = _start(client)
    math = next(q for q in session["questions"] if q["subject"] == "math")
    body = {"child_id": "p3", "question_id": math["id"], "selected": "b"}

    first = client.post(f"/sessions/{session['session_id']}/submit", json=body).json()
    assert first["outcome"] == "correct"
    assert first["exp_gain"] == 14
    assert first["hp_after"] < first["hp_before"]

    # 同题再提交一次：仍算答对，但不再发奖、不再掉血
    second = client.post(f"/sessions/{session['session_id']}/submit", json=body).json()
    assert second["outcome"] == "correct"
    assert second["exp_gain"] == 0
    assert second["hp_after"] == first["hp_after"]


def test_wrong_answer_keeps_exp_and_hp(client):
    session = _start(client)
    math = next(q for q in session["questions"] if q["subject"] == "math")
    body = {"child_id": "p3", "question_id": math["id"], "selected": "a"}

    first = client.post(f"/sessions/{session['session_id']}/submit", json=body).json()
    assert first["outcome"] == "wrong"
    assert first["exp_gain"] == 0
    assert first["hp_after"] == first["hp_before"]
    assert first["explain"] == []  # 第一次错不给答案

    second = client.post(f"/sessions/{session['session_id']}/submit", json=body).json()
    assert second["outcome"] == "reveal"
    assert second["correct"] == "b"
    assert second["explain"]


def test_helped_correct_gets_small_reward_and_review(client):
    session = _start(client)
    math = next(q for q in session["questions"] if q["subject"] == "math")
    hint = client.get(
        f"/sessions/{session['session_id']}/questions/{math['id']}/hint",
        params={"child_id": "p3", "step": 0},
    ).json()
    assert hint["used"] == 1

    result = client.post(
        f"/sessions/{session['session_id']}/submit",
        json={"child_id": "p3", "question_id": math["id"], "selected": "b", "help_used": True},
    ).json()
    assert result["outcome"] == "correct"
    assert result["helped"] is True
    assert result["exp_gain"] == 8

    assert math["unit"]  # 单元信息随题下发
    assert client.get("/profiles/p3/review").json()["review"]


def test_cross_child_session_forbidden(client):
    session = _start(client, "p3")
    math = next(q for q in session["questions"] if q["subject"] == "math")
    resp = client.post(
        f"/sessions/{session['session_id']}/submit",
        json={"child_id": "p4", "question_id": math["id"], "selected": "b"},
    )
    assert resp.status_code == 403


def test_question_outside_session_forbidden(client):
    session = _start(client, "p3")
    resp = client.post(
        f"/sessions/{session['session_id']}/submit",
        json={"child_id": "p3", "question_id": "p4-math-1", "selected": "a"},
    )
    assert resp.status_code == 403


def test_save_progress_persists(client):
    session = _start(client)
    math = next(q for q in session["questions"] if q["subject"] == "math")
    result = client.post(
        f"/sessions/{session['session_id']}/submit",
        json={"child_id": "p3", "question_id": math["id"], "selected": "b"},
    ).json()
    saved = client.post(
        f"/sessions/{session['session_id']}/save",
        json={
            "child_id": "p3", "level": result["level"], "exp": result["exp"],
            "exp_max": result["exp_max"], "monster_hp": result["hp_after"],
        },
    ).json()
    assert saved["saved"] is True
    profile = client.get("/profiles/p3").json()
    assert profile["exp"] == result["exp"]
    assert profile["monster_hp"] == result["hp_after"]


def test_unknown_child_404(client):
    assert client.post("/sessions", json={"child_id": "nope"}).status_code == 404


def test_overview_counts_completion_modes(client):
    session = _start(client)
    math = next(q for q in session["questions"] if q["subject"] == "math")
    # 先答错一次，再用提示答对
    client.post(
        f"/sessions/{session['session_id']}/submit",
        json={"child_id": "p3", "question_id": math["id"], "selected": "a"},
    )
    client.get(
        f"/sessions/{session['session_id']}/questions/{math['id']}/hint",
        params={"child_id": "p3", "step": 0},
    )
    client.post(
        f"/sessions/{session['session_id']}/submit",
        json={"child_id": "p3", "question_id": math["id"], "selected": "b", "help_used": True},
    )

    body = client.get("/profiles/p3/overview").json()
    # 每题只保留最终判定：错过后看提示再答对，记“帮助后完成”，不记错
    assert (body["counts"]["independent"], body["counts"]["helped"], body["counts"]["wrong"]) == (0, 1, 0)
    assert body["by_subject"]["math"]["helped"] == 1
    assert body["review"]


def test_overview_independent_and_wrong(client):
    session = _start(client)
    questions = {q["subject"]: q for q in session["questions"]}
    client.post(
        f"/sessions/{session['session_id']}/submit",
        json={"child_id": "p3", "question_id": questions["math"]["id"], "selected": "b"},
    )
    # 连错两次才记一条错题
    for _ in range(2):
        client.post(
            f"/sessions/{session['session_id']}/submit",
            json={"child_id": "p3", "question_id": questions["chinese"]["id"], "selected": "d"},
        )
    body = client.get("/profiles/p3/overview").json()
    assert (body["counts"]["independent"], body["counts"]["helped"], body["counts"]["wrong"]) == (1, 0, 1)
    assert body["by_subject"]["chinese"]["wrong"] == 1


def test_set_units_changes_question_scope(client):
    resp = client.put("/profiles/p4/units", json={"units": {"science": True}})
    assert resp.status_code == 200
    assert resp.json()["units"]["science"] is True
    session = _start(client, "p4")
    assert "science" in {q["subject"] for q in session["questions"]}


def test_overview_unknown_child_404(client):
    assert client.get("/profiles/nope/overview").status_code == 404


def test_save_records_duration_once(client):
    session = _start(client)
    body = {"child_id": "p3", "level": 6, "exp": 486, "exp_max": 500,
            "monster_hp": 100, "duration_seconds": 900}
    client.post(f"/sessions/{session['session_id']}/save", json=body)
    # 重复保存不叠加
    client.post(f"/sessions/{session['session_id']}/save", json=body)
    assert client.get("/profiles/p3/overview").json()["study_minutes"] == 15


def test_another_day_not_counted(client):
    session = _start(client)
    client.post(f"/sessions/{session['session_id']}/save", json={
        "child_id": "p3", "level": 6, "exp": 486, "exp_max": 500,
        "monster_hp": 100, "duration_seconds": 600,
    })
    from datetime import datetime, timedelta
    from app.db import SessionLocal
    from app.tables import SessionRow
    with SessionLocal() as db:
        row = db.get(SessionRow, session["session_id"])
        row.ended_at = datetime.now() - timedelta(days=1)
        db.commit()
    assert client.get("/profiles/p3/overview").json()["study_minutes"] == 0


# ---- 媒体作答（issue #2）----

def _media_body(session, q, kind="audio", child_id="p3"):
    return {
        "child_id": child_id, "question_id": q["id"], "kind": kind,
        "media_ref": f"ultraman/{child_id}/{q['id']}.{'m4a' if kind == 'audio' else 'jpg'}",
        "help_used": False,
    }


def _media_question(session, kind):
    return next(q for q in session["questions"] if q["kind"] == kind)


def test_media_submit_creates_pending_and_hides_answer(client):
    session = _start(client)
    q = _media_question(session, "photo")
    resp = client.post(f"/sessions/{session['session_id']}/media", json=_media_body(session, q, "photo"))
    assert resp.status_code == 200, resp.text
    body = resp.json()
    assert body["status"] == "pending"
    assert body["question_id"] == q["id"]
    assert "correct" not in body and "explain" not in body

    pending = client.get("/profiles/p3/media/pending").json()
    assert [item["question_id"] for item in pending] == [q["id"]]
    first = pending[0]
    assert first["media_kind"] == "photo"
    assert first["media_ref"].startswith("ultraman/")
    assert "correct" not in first and "explain" not in first


def test_media_submit_is_idempotent(client):
    session = _start(client)
    q = _media_question(session, "photo")
    url = f"/sessions/{session['session_id']}/media"
    client.post(url, json=_media_body(session, q, "photo"))
    client.post(url, json=_media_body(session, q, "photo"))
    pending = client.get("/profiles/p3/media/pending").json()
    assert len(pending) == 1


def test_media_submit_requires_question_in_session(client):
    session = _start(client)
    body = _media_body(session, {"id": "p4-science-1"}, "photo")
    resp = client.post(f"/sessions/{session['session_id']}/media", json=body)
    assert resp.status_code in (403, 404)


def test_media_pending_readable_after_session_end(client):
    session = _start(client)
    q = _media_question(session, "photo")
    client.post(f"/sessions/{session['session_id']}/media", json=_media_body(session, q, "photo"))
    client.post(f"/sessions/{session['session_id']}/save", json={
        "child_id": "p3", "level": 6, "exp": 0, "exp_max": 300,
        "monster_hp": 100, "duration_seconds": 60,
    })
    pending = client.get("/profiles/p3/media/pending").json()
    assert [item["question_id"] for item in pending] == [q["id"]]


def test_media_processed_empty_until_reviewed(client):
    session = _start(client)
    q = _media_question(session, "photo")
    client.post(f"/sessions/{session['session_id']}/media", json=_media_body(session, q, "photo"))
    assert client.get("/profiles/p3/media/processed").json() == []


def _pending_for(client, child_id="p3", kind="photo"):
    return next(i for i in client.get(f"/profiles/{child_id}/media/pending").json()
                if i["media_kind"] == kind)


def _review(client, attempt_id, decision="correct", child_id="p3"):
    return client.post(
        f"/profiles/{child_id}/media/{attempt_id}/review", json={"decision": decision}
    )


def test_review_correct_awards_reward_and_confirms(client):
    session = _start(client)
    q = _media_question(session, "photo")
    client.post(f"/sessions/{session['session_id']}/media", json=_media_body(session, q, "photo"))
    item = _pending_for(client)
    before = client.get("/profiles/p3").json()

    resp = _review(client, item["id"])
    assert resp.status_code == 200, resp.text
    assert resp.json()["exp_gain"] == q["reward"]

    after = client.get("/profiles/p3").json()
    assert (after["level"], after["exp"]) == (before["level"] + 1, 1)
    assert client.get("/profiles/p3/media/pending").json() == []
    done = client.get("/profiles/p3/media/processed").json()
    assert [(i["id"], i["status"]) for i in done] == [(item["id"], "confirmed_correct")]
    assert done[0]["reviewed_at"] is not None


def test_review_correct_repeat_does_not_reward_twice(client):
    session = _start(client)
    q = _media_question(session, "photo")
    client.post(f"/sessions/{session['session_id']}/media", json=_media_body(session, q, "photo"))
    item = _pending_for(client)
    _review(client, item["id"])
    after = client.get("/profiles/p3").json()

    resp = _review(client, item["id"])
    assert resp.status_code == 200, resp.text
    assert resp.json()["exp_gain"] == 0
    assert client.get("/profiles/p3").json() == after


def test_review_correct_after_help_awards_eight(client):
    session = _start(client)
    q = _media_question(session, "photo")
    client.get(f"/sessions/{session['session_id']}/questions/{q['id']}/hint", params={"child_id": "p3"})
    body = _media_body(session, q, "photo")
    body["help_used"] = True
    client.post(f"/sessions/{session['session_id']}/media", json=body)
    item = _pending_for(client)
    before = client.get("/profiles/p3").json()
    review_before = client.get("/profiles/p3/review").json()

    resp = _review(client, item["id"])
    assert resp.status_code == 200, resp.text
    assert resp.json()["exp_gain"] == 8
    assert client.get("/profiles/p3").json()["exp"] == 494
    # 复核不发也不改写需要复习标记
    assert client.get("/profiles/p3/review").json() == review_before


def test_review_correct_counts_as_completion_mode(client):
    session = _start(client)
    q = _media_question(session, "photo")
    client.post(f"/sessions/{session['session_id']}/media", json=_media_body(session, q, "photo"))
    item = _pending_for(client)
    _review(client, item["id"])

    overview = client.get("/profiles/p3/overview").json()
    rec = next(r for r in overview["records"] if r["question_id"] == q["id"])
    assert rec["outcome"] == "independent"
    assert overview["counts"]["independent"] == 1


def test_review_correct_after_session_end(client):
    session = _start(client)
    q = _media_question(session, "photo")
    client.post(f"/sessions/{session['session_id']}/media", json=_media_body(session, q, "photo"))
    client.post(f"/sessions/{session['session_id']}/save", json={
        "child_id": "p3", "level": 6, "exp": 0, "exp_max": 300,
        "monster_hp": 100, "duration_seconds": 60,
    })
    item = _pending_for(client)
    before = client.get("/profiles/p3").json()
    resp = _review(client, item["id"])
    assert resp.status_code == 200, resp.text
    assert resp.json()["exp_gain"] == q["reward"]
    after = client.get("/profiles/p3").json()
    assert after["exp"] > before["exp"] or after["level"] > before["level"]


def test_review_correct_rejected_when_already_processed(client):
    session = _start(client)
    q = _media_question(session, "photo")
    client.post(f"/sessions/{session['session_id']}/media", json=_media_body(session, q, "photo"))
    item = _pending_for(client)
    assert _review(client, item["id"]).status_code == 200
    resp = _review(client, item["id"], decision="wrong")
    assert resp.status_code == 409


def test_review_unknown_attempt_and_child(client):
    session = _start(client)
    q = _media_question(session, "photo")
    client.post(f"/sessions/{session['session_id']}/media", json=_media_body(session, q, "photo"))
    item = _pending_for(client)
    assert _review(client, 99999).status_code == 404
    assert _review(client, item["id"], child_id="p4").status_code == 404


# ---- 确认答错（issue #5）----

def test_review_wrong_keeps_exp_hp_and_adds_no_wrong_record(client):
    session = _start(client)
    q = _media_question(session, "photo")
    client.post(f"/sessions/{session['session_id']}/media", json=_media_body(session, q, "photo"))
    item = _pending_for(client)
    before = client.get("/profiles/p3").json()
    overview_before = client.get("/profiles/p3/overview").json()

    resp = _review(client, item["id"], decision="wrong")
    assert resp.status_code == 200, resp.text
    assert resp.json()["status"] == "confirmed_wrong"
    after = client.get("/profiles/p3").json()
    assert after == before
    overview = client.get("/profiles/p3/overview").json()
    assert overview["counts"] == overview_before["counts"]


def test_review_wrong_keeps_review_marks(client):
    session = _start(client)
    q = _media_question(session, "photo")
    client.post(f"/sessions/{session['session_id']}/media", json=_media_body(session, q, "photo"))
    item = _pending_for(client)
    review_before = client.get("/profiles/p3/review").json()
    _review(client, item["id"], decision="wrong")
    assert client.get("/profiles/p3/review").json() == review_before


def test_review_wrong_shows_decision_and_time_in_processed(client):
    session = _start(client)
    q = _media_question(session, "photo")
    client.post(f"/sessions/{session['session_id']}/media", json=_media_body(session, q, "photo"))
    item = _pending_for(client)
    _review(client, item["id"], decision="wrong")
    done = client.get("/profiles/p3/media/processed").json()
    assert len(done) == 1
    assert done[0]["status"] == "confirmed_wrong"
    assert done[0]["reviewed_at"] is not None
    assert client.get("/profiles/p3/media/pending").json() == []


def test_review_after_confirmed_wrong_is_rejected(client):
    session = _start(client)
    q = _media_question(session, "photo")
    client.post(f"/sessions/{session['session_id']}/media", json=_media_body(session, q, "photo"))
    item = _pending_for(client)
    assert _review(client, item["id"], decision="wrong").status_code == 200
    for decision in ("wrong", "correct"):
        resp = _review(client, item["id"], decision=decision)
        assert resp.status_code in (400, 409), resp.text
    done = client.get("/profiles/p3/media/processed").json()
    assert [(i["status"]) for i in done] == ["confirmed_wrong"]
