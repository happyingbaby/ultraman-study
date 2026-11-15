# 部署环境预检查

检查日期：2026-11-07。范围为用户指定服务器和域名的只读检查；没有创建容器、修改站点、签发证书、调整数据库、改变存储权限或上传文件。

## 用户提供的部署入口

| 用途 | 入口 |
| --- | --- |
| 服务器登录 | `ssh fdeline` |
| 应用域名 | `ultraman.fdeline.com` |
| 媒体访问路径 | `oss.fdeline.com/ultraman` |

以上均为已确认的资源方向，不代表应用已部署。已按用户指定在 `bible_library` 中找到现有 OSS/CDN 配置；本项目尚未接入这些配置，权限范围仍未验证。

## 已补齐的 OSS 参数

用户提供 `fdeline-oss.oss-cn-beijing.aliyuncs.com` 和 `oss-cn-beijing.aliyuncs.com`。前者是 Bucket 访问域名，拆分为：

| 参数 | 值 |
| --- | --- |
| 云服务 / Bucket | 阿里云 OSS / `fdeline-oss` |
| 地域 | 北京，`cn-beijing` |
| 上传 Endpoint | `https://oss-cn-beijing.aliyuncs.com` |
| 项目对象前缀 | `ultraman/`，依据用户指定的媒体路径 |
| 媒体访问域名 | `https://oss.fdeline.com`，访问时拼接完整对象键与有效签名 |

已保存[非敏感配置模板](oss.env.example)，尚未部署或被应用加载。对象前缀只用于区分文件路径，不会自动形成权限隔离；实际授权范围仍需配置和验证。

## 已找到的现有配置与实现

用户明确指定参考 `/Users/james/WorkSpace/bible_library`。本次只读取配置元数据及代码结构，没有导入或启动该项目应用、运行上传脚本、连接数据库或复制密钥。

| 位置 | 已确认内容 |
| --- | --- |
| 本地 `/Users/james/WorkSpace/bible_library/backend/.env` | 已配置 `ALI_OSS_ACCESS_KEY_ID`、`ALI_OSS_ACCESS_KEY_SECRET`、`CDN_AUTH_KEY`；仅检查非空，不输出值 |
| 服务器 `/www/wwwroot/bible-library/deploy/.env` | 文件存在，三项授权变量已配置；Bucket 为 `fdeline-oss`，访问域名为 `https://oss.fdeline.com` |
| 服务器端 Endpoint | `ALI_OSS_ENDPOINT=oss-cn-beijing-internal.aliyuncs.com`，现有服务使用内网入口 |
| 客户端直传 Endpoint | `ALI_OSS_PUBLIC_ENDPOINT=oss-cn-beijing.aliyuncs.com`；客户端不能使用服务器内网入口 |
| 参考实现 | `backend/app/common/oss.py` 中 `bucket()`、`upload_host()`、`post_policy()`、`signed_url()`；Compose 使用 `deploy/.env` 注入环境变量 |

上传凭据由 `ALI_OSS_ACCESS_KEY_ID` 和 `ALI_OSS_ACCESS_KEY_SECRET` 提供；访问域名签名使用另一项 `CDN_AUTH_KEY`。两者不可互相替代。现有 `post_policy()` 为客户端直传生成限对象键、限大小和有效期的策略；`signed_url()` 通过服务端配置生成带 `auth_key` 的访问地址。

目前只是找到可参考的配置与实现，未验证凭据是否仍有效、是否允许操作 `ultraman/`，也未核实访问域名当前的签名有效期与控制台规则。本项目不应整体复制旧项目的数据库、JWT 或其他配置，也未修改旧项目文件。后续接入仍须将对象归属、权限范围和客户端上传校验落实到本项目。

## 实际观察

| 项目 | 结果与边界 |
| --- | --- |
| SSH | 通过已有别名、非交互方式连接成功。未修改 SSH 配置或密钥 |
| 系统与资源 | Alibaba Cloud Linux 3，x86_64；约 1.8 GiB 内存，检查时可用约 632 MiB；根分区可用约 17 GiB。容量为当时快照，非长期保证 |
| 运行环境 | Docker、Docker Compose v2.27.0、Nginx 1.28.3 可用；已有其他项目在运行 |
| 本机服务 | 80/443 已由现有服务监听；3306、6379 等端口仅绑定回环地址。未检查数据库身份、版本、库结构或凭据，不据端口推定可直接复用 |
| 应用域名 | 服务器侧 DNS 能解析；本机和服务器访问其 HTTPS 均出现 TLS `unrecognized name` |
| Nginx 站点 | 主配置引入宝塔面板站点目录；扫描到的配置中未找到该应用域名配置，常规目标站点与证书路径均不存在；现有默认 HTTPS 站点配置了 `ssl_reject_handshake on` |
| OSS 访问 | 两处 HTTPS HEAD 均返回 403，响应头明确为 `denied by req auth: no url arg auth_key`；说明该访问入口需要签名。未验证任何具体对象是否存在，也未验证读写权限 |
| OSS 直连 | `https://fdeline-oss.oss-cn-beijing.aliyuncs.com/` 的匿名 HTTPS HEAD 返回 403、服务标识为 `AliyunOSS`；HTTPS 服务可达，但没有验证授权上传或读取。根路径被拒绝不证明每个对象均私有 |

当前应用域名未匹配可用的 HTTPS 站点，默认站点拒绝握手与实际错误一致。应为该域名单独配置站点和有效证书，不通过关闭默认站点保护或跳过证书验证解决。

本地 DNS 返回的是代理环境地址，因此采用服务器侧解析结果判断域名已解析；不将本地代理地址记录为服务器公网地址。

## 只读检查依据

使用既有 SSH 别名执行系统版本、内存/磁盘、命令可用性、服务状态、监听端口、Docker 容器列表与 Compose/Nginx 版本检查；只读取配置路径及站点/证书相关指令。没有读取或输出私钥、数据库密码、OSS 密钥或其他项目环境变量。

通过两端的 DNS 查询和 HTTPS HEAD 检查应用域名与媒体路径。未使用忽略 TLS 校验选项，未修改 DNS 或重载 Nginx。

## 下一步建议（待技术方案落实）

1. Bucket、地域、Endpoint 与现有授权配置位置已齐备；下一步在本项目接入时验证凭据有效性、`ultraman/` 权限范围及 CDN 签名读取。存储授权与 CDN 访问签名不能混为一种凭据。
2. 为本项目准备独立应用目录与服务标识，应用端口仅绑定本机，由现有 Nginx 按域名转发，保持其他站点不变。端口与技术栈未选定。
3. 根据已有约 2 GiB 内存和其他项目占用安排轻量部署；先明确数据库方案，再评估是否需要新增数据库进程，不默认占用现有业务库。
4. 应用具备本地健康检查后，配置 `ultraman.fdeline.com` 的站点与证书，验证路由、HTTPS 和回滚方式。
5. 使用专用测试对象验证上传、私有读取、授权过期和越权拒绝，再连接真实学习记录；具体测试文件的清理策略另行确定。

## 尚未完成

服务器应用、数据库、站点证书和 OSS 上传均未配置。未进行负载测试、备份恢复验证、真实文件上传或签名读取验证。本检查只证明已有连接与基础环境，不表示服务已可交付。
