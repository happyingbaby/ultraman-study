# 孩子端后端（FastAPI）

第一批只服务 iPad 本机调试：内存数据、无登录、无 MySQL。接口覆盖档案、取题、提示、作答、保存进度。

## 跑起来

```
cd backend
python3 -m venv .venv
.venv/bin/pip install -r requirements.txt
.venv/bin/uvicorn app.main:app --reload --port 8000
```

接口文档：<http://127.0.0.1:8000/docs>

## 测试

```
cd backend && .venv/bin/python -m pytest -q
```

## 已做的取舍

- 数据全在进程内存，重启即丢；接 MySQL 时替换 `app/store.py`，路由层不动。
- 题目不下发 `correct` 与 `explain`，孩子点提示或两遍答错后才给。
- 同一训练里同一道题只发一次奖励（`Session.rewarded`）。
- 越权：训练归属于开始时的档案，换 `child_id` 访问返回 403。
