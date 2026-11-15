import SwiftUI

struct BaseView: View {
    @EnvironmentObject private var app: AppState

    private var available: [Question] { app.visibleQuestions(for: app.activeChildId) }
    private var offSubjects: [Subject] {
        Subject.allCases.filter { app.profile.units[$0] != true }
    }

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(
                childName: app.profile.name,
                grade: app.profile.grade,
                heroImage: app.profile.heroId.map { _ in app.hero.bust(for: app.level) },
                context: "今日训练",
                onProfile: { app.route = .profiles }
            )
            .overlay(alignment: .trailing) {
                HStack(spacing: 12) {
                    DemoTag()
                    HStack(spacing: 6) {
                        Ico(key: "clock", size: 14).foregroundStyle(Theme.energy)
                        Text("约 15 分钟").font(.kid(13))
                    }
                    .foregroundStyle(Theme.onDarkMuted)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .overlay(RoundedRectangle(cornerRadius: 5).stroke(Theme.lineDark))
                }
                .padding(.trailing, 24)
            }

            GeometryReader { geo in
                HStack(spacing: 20) {
                    BattlePanel(
                        mode: .base,
                        hero: app.hero, heroLevel: app.level,
                        monster: app.stage.monster, stage: app.stage.stage,
                        monsterHp: app.monsterHp, exp: app.exp, expMax: app.expMax,
                        stateText: "待出发",
                        note: "角色经验只用于战斗反馈，不代表掌握程度。"
                    )
                    .frame(width: geo.size.width * 0.34)

                    missionPanel
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 20)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
    }

    private var missionPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            ConsoleLabel(text: "TODAY / 01", color: Theme.energy)
            Text("今天的训练").font(.kid(32, weight: .heavy)).foregroundStyle(Theme.ink).padding(.top, 6)
            Text("约 15 分钟 · \(available.isEmpty ? "四科待家长勾选" : "\(available.count) 科巩固") · 演示会话每科 1 题")
                .font(.kid(17))
                .foregroundStyle(Theme.ink600)
                .padding(.top, 6)

            if available.isEmpty {
                emptyMission
                    .padding(.top, 20)
            } else {
                ScrollView {
                    VStack(spacing: 10) {
                        ForEach(Subject.allCases) { subject in
                            missionRow(subject)
                        }
                        if !offSubjects.isEmpty {
                            notice
                        }
                    }
                }
                .padding(.top, 14)
            }

            Spacer(minLength: 12)

            HStack(spacing: 12) {
                if available.isEmpty {
                    Button("等待家长勾选") {}
                        .buttonStyle(KidButtonStyle(kind: .primary, light: true))
                        .disabled(true)
                } else {
                    Button {
                        app.startSession()
                    } label: {
                        HStack(spacing: 8) {
                            Text(app.savedProgress == nil ? "开始训练" : "继续训练")
                            Ico(key: "arrow-right", size: 17)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(KidButtonStyle(kind: .primary, light: true))
                }
                Button("更换档案") { app.route = .profiles }
                    .buttonStyle(KidButtonStyle(kind: .ghost, light: true))
            }
            .padding(.top, 16)

            Text("答错不扣经验；帮助后答对仍会奖励，但会保留复习标记。")
                .font(.kid(12))
                .foregroundStyle(Theme.ink500)
                .padding(.top, 12)
        }
        .padding(24)
        .background(RoundedRectangle(cornerRadius: Theme.panelRadius).fill(Theme.cloud))
        .overlay(RoundedRectangle(cornerRadius: Theme.panelRadius).stroke(Theme.silver))
    }

    private func missionRow(_ subject: Subject) -> some View {
        let on = app.profile.units[subject] == true
        return HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 8).fill(on ? Theme.silverSoft : .clear)
                if !on {
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(Theme.silverDeep, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                }
                Ico(key: subject.icon, size: 19)
                    .foregroundStyle(on ? Theme.ink : Theme.ink400)
            }
            .frame(width: 44, height: 44)

            VStack(alignment: .leading, spacing: 2) {
                Text(subject.name).font(.kid(17, weight: .bold)).foregroundStyle(Theme.ink)
                Text(UnitCatalog.unit(app.activeChildId, subject))
                    .font(.kid(13))
                    .foregroundStyle(Theme.ink500)
            }
            Spacer()
            if on {
                VStack(alignment: .trailing, spacing: 2) {
                    Text("1 题").font(.kid(14, weight: .semibold))
                    Text("待开始").font(.kid(12)).foregroundStyle(Theme.ink500)
                }
            } else {
                Text("家长未勾选")
                    .font(.kid(12, weight: .semibold))
                    .foregroundStyle(Theme.amber)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Theme.amberSoft))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(on ? Theme.paper : Theme.silverSoft)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(on ? Theme.silver : Theme.silverDeep, style: StrokeStyle(lineWidth: 1, dash: on ? [] : [5, 4]))
        )
    }

    private var emptyMission: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Ico(key: "info", size: 22).foregroundStyle(Theme.amber)
                Text("还没有可训练的单元").font(.kid(19, weight: .bold)).foregroundStyle(Theme.ink)
            }
            Text("家长还没有勾选任何已学单元，训练暂时不能开始。请家长在课堂进度里至少勾选一个单元。")
                .font(.kid(15))
                .foregroundStyle(Theme.ink600)
                .lineSpacing(4)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12).fill(Theme.amberSoft))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.amber.opacity(0.3)))
    }

    private var notice: some View {
        HStack(spacing: 10) {
            Ico(key: "info", size: 16).foregroundStyle(Theme.ink500)
            Text("\(offSubjects.map(\.name).joined(separator: "、")) 尚未勾选已学单元，本次不出题。")
                .font(.kid(13))
                .foregroundStyle(Theme.ink600)
            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(RoundedRectangle(cornerRadius: 10).fill(Theme.silverSoft))
    }
}
