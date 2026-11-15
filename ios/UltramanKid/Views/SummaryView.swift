import SwiftUI

struct SummaryView: View {
    @EnvironmentObject private var app: AppState

    private var answeredCount: Int {
        app.results.filter { $0 != "explained" }.count
    }
    private var independent: Int { app.results.filter { $0 == "independent" }.count }
    private var helped: Int { app.results.filter { $0 == "helped" }.count }
    private var pending: Int { app.results.filter { $0 == "pending" }.count }

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(
                childName: app.profile.name,
                grade: app.profile.grade,
                heroImage: app.profile.heroId.map { _ in app.hero.bust(for: app.level) },
                context: "训练收尾"
            )
            .overlay(alignment: .trailing) {
                DemoTag().padding(.trailing, 24)
            }

            GeometryReader { geo in
                HStack(spacing: 20) {
                    BattlePanel(
                        mode: .summary,
                        hero: app.hero, heroLevel: app.level,
                        monster: app.stage.monster, stage: app.stage.stage,
                        monsterHp: app.monsterHp, exp: app.exp, expMax: app.expMax,
                        stateText: app.monsterHp <= 0 ? "已击退" : "未击败",
                        stateKind: app.monsterHp <= 0 ? .energy : .amber,
                        note: "怪兽没被击败不算失败。保存进度，下次接着打。"
                    )
                    .frame(width: geo.size.width * 0.34)

                    summaryPanel
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 20)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
    }

    private var summaryPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            ConsoleLabel(text: app.saveState == .saved ? "RESULT / SAVED" : "RESULT / UNSAVED", color: Theme.energy)
            Text("今日收获").font(.kid(32, weight: .heavy)).foregroundStyle(Theme.ink).padding(.top, 6)
            Text("训练 \(sessionTime) · 完成 \(answeredCount) 题" +
                 (app.results.contains("pending") ? " · \(pending) 题待确认" : "") +
                 " · 怪兽\(app.monsterHp <= 0 ? "已被击退" : "还剩 \(app.monsterHp)% 体力")")
                .font(.kid(15))
                .foregroundStyle(Theme.ink600)
                .padding(.top, 6)

            HStack(spacing: 0) {
                statCell("\(independent)", "独立完成", Theme.energy, "check-circle")
                Rectangle().fill(Theme.silver).frame(width: 1)
                statCell("\(helped)", "帮助后完成", Theme.amber, "lifebuoy")
                Rectangle().fill(Theme.silver).frame(width: 1)
                statCell("\(pending)", "待确认", Theme.ink, "clock")
            }
            // 不加 fixedSize 时，分隔线的 Rectangle 会吃满提案高度，把整排撑高
            .fixedSize(horizontal: false, vertical: true)
            .background(RoundedRectangle(cornerRadius: 12).fill(Theme.paper))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.silver))
            .padding(.top, 16)

            HStack(alignment: .top, spacing: 16) {
                listBlock("需要复习", count: app.reviewList.count) {
                    if app.reviewList.isEmpty {
                        Text("本轮没有新的复习标记。").font(.kid(13)).foregroundStyle(Theme.ink500)
                    } else {
                        ForEach(app.reviewList) { item in
                            HStack(alignment: .top, spacing: 8) {
                                Ico(key: item.icon, size: 14).foregroundStyle(Theme.ink500)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.title).font(.kid(14, weight: .semibold))
                                    Text(item.sub).font(.kid(12)).foregroundStyle(Theme.ink500)
                                }
                            }
                        }
                    }
                }
                listBlock("待确认", count: app.pendingList.count) {
                    if app.pendingList.isEmpty {
                        Text("本轮没有待确认的答案。").font(.kid(13)).foregroundStyle(Theme.ink500)
                    } else {
                        ForEach(app.pendingList) { item in
                            HStack(alignment: .top, spacing: 8) {
                                Ico(key: item.kind == .audio ? "mic" : "camera", size: 14).foregroundStyle(Theme.ink500)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.title).font(.kid(14, weight: .semibold))
                                    Text("答对后补发 15 经验（演示值）").font(.kid(12)).foregroundStyle(Theme.ink500)
                                }
                            }
                        }
                    }
                }
            }
            .padding(.top, 16)

            Text("待确认的题目暂不计错，也不算掌握；家长确认答对后补发经验，且不会重复发放。")
                .font(.kid(12))
                .foregroundStyle(Theme.ink500)
                .padding(.top, 14)

            Spacer(minLength: 10)

            saveBlock
            actionRow
        }
        .padding(24)
        .background(RoundedRectangle(cornerRadius: Theme.panelRadius).fill(Theme.cloud))
        .overlay(RoundedRectangle(cornerRadius: Theme.panelRadius).stroke(Theme.silver))
    }

    private var sessionTime: String {
        String(format: "%02d:%02d", app.elapsedSeconds / 60, app.elapsedSeconds % 60)
    }

    private func statCell(_ num: String, _ label: String, _ color: Color, _ icon: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(num).font(.kid(30, weight: .heavy)).foregroundStyle(color)
            HStack(spacing: 5) {
                Ico(key: icon, size: 13)
                Text(label).font(.kid(13))
            }
            .foregroundStyle(Theme.ink600)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
    }

    private func listBlock<Content: View>(_ title: String, count: Int, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(title).font(.kid(16, weight: .bold)).foregroundStyle(Theme.ink)
                Text("\(count)")
                    .font(.mono(11))
                    .foregroundStyle(Theme.ink700)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .background(Capsule().fill(Theme.silverSoft))
            }
            content()
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 12).fill(Theme.paper))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.silver))
    }

    @ViewBuilder
    private var saveBlock: some View {
        switch app.saveState {
        case .idle:
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("进度还没有保存").font(.kid(16, weight: .bold)).foregroundStyle(Theme.ink)
                    Text("保存后，下次可以从这里继续。演示原型不写真实后台。")
                        .font(.kid(12)).foregroundStyle(Theme.ink500)
                }
                Spacer()
                Button("保存进度") { app.saveSummary() }
                    .buttonStyle(KidButtonStyle(kind: .primary, light: true))
            }
        case .saving:
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("正在保存…").font(.kid(15)).foregroundStyle(Theme.ink)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case .failed:
            HStack {
                Text("保存失败（演示）").font(.kid(15)).foregroundStyle(Theme.danger)
                Spacer()
                Button("重试保存") { app.saveSummary() }
                    .buttonStyle(KidButtonStyle(kind: .primary, light: true))
            }
        case .saved:
            HStack(spacing: 7) {
                Ico(key: "check-circle", size: 16).foregroundStyle(Theme.energy)
                Text("已保存（演示） · 怪兽还剩 \(app.monsterHp)% 体力，下次接着打。")
                    .font(.kid(14))
                    .foregroundStyle(Theme.ink)
            }
        }
    }

    private var actionRow: some View {
        HStack(spacing: 10) {
            Button("先不保存，返回档案") { app.route = .profiles }
                .buttonStyle(KidButtonStyle(kind: .ghost, light: true))
            Spacer()
            if app.saveState == .saved {
                Button {
                    app.startSession()
                } label: {
                    HStack(spacing: 6) { Ico(key: "rotate", size: 16); Text("下次继续") }
                }
                .buttonStyle(KidButtonStyle(kind: .primary, light: true))
            }
            Button("返回档案选择") { app.route = .profiles }
                .buttonStyle(KidButtonStyle(kind: .secondary, light: true))
        }
        .padding(.top, 14)
    }
}
