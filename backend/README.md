# 孩子端后端（FastAPI + MySQL）

第一版只服务 iPad 本机调试：无登录、无家长端。接口覆盖档案、取题、提示、作答、保存进度。

## 跑起来

数据库用 Docker 起一个 8.0；表和数据首次启动自动建。

```
docker run -d --name ultraman-mysql -p 3306:3306 \
  -e MYSQL_ROOT_PASSWORD=ultraman -e MYSQL_DATABASE=ultraman \
  mysql:8.0 --character-set-server=utf8mb4 --collation-server=utf8mb4_unicode_ci

cd backend
python3 -m venv .venv
.venv/bin/pip install -r requirements.txt
.venv/bin/uvicorn app.main:app --reload --port 8000
```

连接串可用 `DATABASE_URL` 覆盖，默认
`mysql+pymysql://root:ultraman@127.0.0.1:3306/ultraman?charset=utf8mb4`。

接口文档：<http://127.0.0.1:8000/docs>

## 测试

测试连 `ultraman_test` 库，会自己重建表，不碰开发数据。先建库：

```
docker exec ultraman-mysql mysql -uroot -pultraman -e "CREATE DATABASE IF NOT EXISTS ultraman_test"
cd backend && .venv/bin/python -m pytest -q
```

## 表结构

| 表 | 存什么 |
| --- | --- |
| profiles / profile_units | 档案进度与每科已学单元 |
| questions | 题库全文，含答案与讲解（不下发给孩子） |
| sessions | 一次训练：抽到哪些题、已发奖的题号、本轮结果 |
| attempts | 每题帮助轨迹与错误次数 |
| review_marks | 跨训练保留的复习标记 |

## 已做的取舍

- 建表用 `create_all`，没有迁移工具；表结构开始频繁改动后引入 Alembic。
- 题目以代码里的 `app/questions.py` 为准，库里 questions 表留给后续后台编辑。
- 题目不下发 `correct` 与 `explain`，孩子点提示或两遍答错后才给。
- 同一训练里同一道题只发一次奖励（`sessions.rewarded`）。
- 越权：训练归属于开始时的档案，换 `child_id` 访问返回 403。
