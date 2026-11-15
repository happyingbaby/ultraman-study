# 孩子端采用 SwiftUI 原生 iPad App，后端使用 Python + FastAPI + MySQL

## 状态

已接受。2026-11-14 开发启动时由家长选定，补充 [ADR 0002](0002-ipad-app-online-progress.md) 中尚未确定的技术框架。

## 决定

- 孩子端：SwiftUI 原生 iPad App，工程位于 `ios/`，用 XcodeGen 从 `project.yml` 生成。
- 后端：Python + FastAPI，MySQL 保存学习档案、题库、作答、奖励与复核记录。
- 第一批交付：孩子端静态界面，使用演示数据，不发起网络请求。

## 后果

- 需要 Xcode 构建与 iPad 安装签名；TestFlight 或直接安装方式仍待确定。
- 家长端网页与孩子端共用同一套后端接口，接口在后续切片中定义。
- 原型中的攻击/升级动画、真实录音拍照、OSS 上传、AI 初评和发音评测尚未实现，当前只有界面与本地演示流程。