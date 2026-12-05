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

def _media_body(session, q, kind="record", child_id="p3"):
    return {
        "child_id": child_id, "question_id": q["id"], "kind": kind,
        "media_ref": f"ultraman/{child_id}/{q['id']}.{'m4a' if kind == 'record' else 'jpg'}",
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
    # 补发经验同时按题目 attack 扣血；拍照题 attack=0，血量不变，与孩子端规则一致
    assert after["monster_hp"] == before["monster_hp"]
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
    # 记录存在但属于 p3：跨档案提交复核 403（未知记录才是 404）
    assert _review(client, item["id"], child_id="p4").status_code == 403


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
    # 待确认转为已确认答错：不进独立/帮助，单列到待确认清零、答错计数加一（issue #4 口径）
    overview = client.get("/profiles/p3/overview").json()
    assert overview["counts"]["pending"] == 0
    assert overview["counts"]["independent"] == 0
    assert overview["counts"]["helped"] == 0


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


# ---- 概况计待确认与跨档案越权（issue #4）----

def _overview(client, child_id="p3"):
    return client.get(f"/profiles/{child_id}/overview").json()


def test_overview_pending_count_matches_pending_list(client):
    session = _start(client)
    q = _media_question(session, "photo")
    client.post(f"/sessions/{session['session_id']}/media", json=_media_body(session, q, "photo"))
    assert len(client.get("/profiles/p3/media/pending").json()) == 1

    body = _overview(client)
    assert body["counts"]["pending"] == 1
    assert body["by_subject"]["science"]["pending"] == 1
    # 恰好一行：补录逻辑不能把头一行 pending 再追加一次
    assert [r["outcome"] for r in body["records"] if r["question_id"] == q["id"]] == ["pending"]

    _review(client, _pending_for(client)["id"])
    body = _overview(client)
    # 复核后待确认清零，改计入独立完成
    assert body["counts"]["pending"] == 0
    assert body["counts"]["independent"] == 1
    assert client.get("/profiles/p3/media/pending").json() == []


def test_overview_pending_not_doubled_when_attempt_exists(client):
    """录音题先被答错一次产生 attempt 行，再提交媒体：待确认仍只算一条。"""
    session = _start(client)
    q = _media_question(session, "record")
    client.post(
        f"/sessions/{session['session_id']}/submit",
        json={"child_id": "p3", "question_id": q["id"], "selected": None},
    )
    client.post(f"/sessions/{session['session_id']}/media", json=_media_body(session, q, "record"))

    body = _overview(client)
    assert body["counts"]["pending"] == 1
    assert [r["outcome"] for r in body["records"] if r["question_id"] == q["id"]] == ["pending"]


def test_overview_pending_not_mixed_into_other_modes(client):
    session = _start(client)
    questions = {q["subject"]: q for q in session["questions"]}
    client.post(
        f"/sessions/{session['session_id']}/submit",
        json={"child_id": "p3", "question_id": questions["math"]["id"], "selected": "b"},
    )
    media = _media_question(session, "photo")
    client.post(f"/sessions/{session['session_id']}/media", json=_media_body(session, media, "photo"))

    body = _overview(client)
    assert body["counts"] == {"total": 2, "independent": 1, "helped": 0, "wrong": 0, "pending": 1}


def test_cross_child_pending_and_processed_forbidden(client):
    # p4 的档案请求带 p3 的训练：媒体作答归属 p3
    client.put("/profiles/p4/units", json={"units": {"science": True}})
    session = _start(client, "p3")
    q = _media_question(session, "photo")
    client.post(f"/sessions/{session['session_id']}/media", json=_media_body(session, q, "photo"))
    item = _pending_for(client, "p3")

    # 列表按档案严格过滤：p4 读不到 p3 的记录，也不会泄露
    assert client.get("/profiles/p3/media/pending").status_code == 200
    assert client.get("/profiles/p4/media/pending").json() == []
    assert client.get("/profiles/p4/media/processed").json() == []
    # 以 p4 提交复核 p3 的记录
    assert _review(client, item["id"], decision="correct", child_id="p4").status_code == 403
    # 原记录仍未处理
    assert len(client.get("/profiles/p3/media/pending").json()) == 1


def test_review_success_returns_exp_gain(client):
    session = _start(client)
    q = _media_question(session, "photo")
    client.post(f"/sessions/{session['session_id']}/media", json=_media_body(session, q, "photo"))
    item = _pending_for(client)
    resp = _review(client, item["id"])
    assert resp.status_code == 200, resp.text
    assert resp.json()["exp_gain"] == q["reward"]


def test_media_unknown_child_session_attempt_404(client):
    assert client.get("/profiles/nope/media/pending").status_code == 404
    assert client.get("/profiles/nope/media/processed").status_code == 404
    assert _review(client, 1, child_id="nope").status_code == 404

    session = _start(client)
    q = _media_question(session, "photo")
    body = _media_body(session, q, "photo")
    body["question_id"] = "unknown-question"
    assert client.post(f"/sessions/{session['session_id']}/media", json=body).status_code == 404
    assert client.post("/sessions/nope/media", json=_media_body(session, q, "photo")).status_code == 404
    assert _review(client, 99999).status_code == 404



def test_media_inherits_help_used_from_attempt(client):
    """孩子端不知道是否用过提示时，媒体作答应继承 attempt 的帮助记录。"""
    session = _start(client)
    q = _media_question(session, "record")
    # 先看提示，再提交媒体，且客户端声称没用过提示
    client.get(
        f"/sessions/{session['session_id']}/questions/{q['id']}/hint",
        params={"child_id": "p3", "step": 0},
    )
    body = _media_body(session, q, "record")
    body["help_used"] = False
    client.post(f"/sessions/{session['session_id']}/media", json=body)

    item = _pending_for(client, kind="record")
    assert item["help_used"] is True

    done = _review(client, item["id"])
    assert done.json()["exp_gain"] == 8  # 帮助后补发按 8 点
