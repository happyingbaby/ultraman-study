"""数据库连接。

shortcut: 用 create_all 建表，没有迁移工具；表结构开始改动后引入 Alembic。
"""

import os

from sqlalchemy import create_engine
from sqlalchemy.orm import DeclarativeBase, sessionmaker

DEFAULT_URL = "mysql+pymysql://root:ultraman@127.0.0.1:3306/ultraman?charset=utf8mb4"

DATABASE_URL = os.environ.get("DATABASE_URL", DEFAULT_URL)

engine = create_engine(DATABASE_URL, pool_pre_ping=True, future=True)
SessionLocal = sessionmaker(bind=engine, expire_on_commit=False, future=True)


class Base(DeclarativeBase):
    pass
