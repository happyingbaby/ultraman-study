## 原型设计

Open Design 生成的双端原型（孩子端 iPad、家长端手机网页）位于：
`/Users/james/Documents/OpenDesign/0dcfac5d-2842-413a-9511-ce7eac3c6079`

该目录是原型的唯一来源；设计后续变动仍写入该目录。开发按此原型实现，方向以 `CONTEXT.md` 与 `GLOSSARY.md` 为准。入口文件：`kid/index.html`、`parent/index.html`、`design-system.html`、`flows.html`。

## 孩子端 iOS 工程

工程定义在 `ios/project.yml`（XcodeGen），改动后先 `xcodegen generate` 再构建：

```
xcodebuild -project ios/UltramanKid.xcodeproj -scheme UltramanKid \
  -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPad Pro 13-inch (M5)' build
```

角色素材在 `ios/UltramanKid/Resources/Chars`，原型目录中的同批图片更新后需同步过来。

## Agent skills

### Issue tracker

Issues and specs are tracked in GitHub Issues at `happyingbaby/ultraman-study`. See `docs/agents/issue-tracker.md`.

### Triage labels

Use the five default triage labels: `needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, and `wontfix`. See `docs/agents/triage-labels.md`.

### Domain docs

Use a single-context layout: root `GLOSSARY.md` and `docs/adr/`. See `docs/agents/domain.md`.
