"""测试一律连 ultraman_test 库，别动开发数据。

必须在任何 app 模块被 import 之前设好：db.py 在 import 时读环境变量建 engine，
之后再改 db.engine 不会传播到已经建好的 SessionLocal。
"""

import os

os.environ["DATABASE_URL"] = (
    "mysql+pymysql://root:ultraman@127.0.0.1:3306/ultraman_test?charset=utf8mb4"
)
