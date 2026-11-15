import SwiftUI

struct RootView: View {
    @EnvironmentObject private var app: AppState

    var body: some View {
        ZStack {
            TrainingBackground()
            Group {
                switch app.route {
                case .profiles: ProfilesView()
                case .heroPicker: HeroPickerView()
                case .base: BaseView()
                case .quiz: QuizView()
                case .summary: SummaryView()
                }
            }
            .transition(.opacity)
        }
        .animation(.easeOut(duration: 0.2), value: app.route)
    }
}

struct ProfilesView: View {
    @EnvironmentObject private var app: AppState

    var body: some View {
        VStack(spacing: 0) {
            brandBar
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ConsoleLabel(text: "TRAINING BASE / SELECT PROFILE", color: Theme.energy)
                        .padding(.top, 28)
                    Text("选择学习档案")
                        .font(.kid(52, weight: .heavy))
                        .padding(.top, 10)
                    Text("两个档案各自保存角色、等级、经验、错题与课堂进度。训练只从家长勾选的已学单元出题。")
                        .font(.kid(18))
                        .foregroundStyle(Theme.onDarkMuted)
                        .lineSpacing(5)
                        .frame(maxWidth: 560, alignment: .leading)
                        .padding(.top, 14)

                    HStack(spacing: 22) {
                        ForEach(app.profiles) { profile in
                            ProfileCard(profile: profile) {
                                app.enterProfile(profile.id)
                            }
                        }
                    }
                    .padding(.top, 32)

                    HStack {
                        Text("角色形象来自圆谷官方赛罗、梦比优斯与赛文图鉴，仅用于原型评审。")
                        Spacer()
                    }
                    .font(.kid(12))
                    .foregroundStyle(Theme.onDarkFaint)
                    .padding(.top, 28)
                    .padding(.bottom, 20)
                }
                .padding(.horizontal, 40)
            }
        }
    }

    private var brandBar: some View {
        HStack(spacing: 12) {
            Image(systemName: "diamond")
                .font(.system(size: 22, weight: .light))
            Text("光之训练基地").font(.kid(17, weight: .heavy))
            DemoTag()
            Spacer()
            Text("家庭自用 · 共用 iPad")
                .font(.kid(13))
                .foregroundStyle(Theme.onDarkMuted)
        }
        .padding(.horizontal, 24)
        .frame(height: 64)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Theme.lineDark).frame(height: 1)
        }
    }
}

private struct ProfileCard: View {
    let profile: LearningProfile
    let action: () -> Void
    @State private var hovering = false

    private var hero: Hero? { profile.heroId.map { DemoArt.hero($0) } }
    private var availableCount: Int { Subject.allCases.filter { profile.units[$0] == true }.count }
    private var offSubjects: [Subject] { Subject.allCases.filter { profile.units[$0] != true } }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .top, spacing: 18) {
                    Group {
                        if let hero {
                            BundleImage(name: hero.bust(for: profile.level))
                                .frame(width: 96, height: 124)
                                .clipShape(RoundedRectangle(cornerRadius: 4))
                        } else {
                            RoundedRectangle(cornerRadius: 10)
                                .strokeBorder(Theme.lineDarkStrong, style: StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
                                .frame(width: 80, height: 80)
                                .overlay(Text("?").font(.mono(28)).foregroundStyle(Theme.onDarkMuted))
                                .padding(.top, 8)
                        }
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(profile.grade) · 档案 \(profile.id == "p3" ? "01" : "02")")
                            .font(.kid(12))
                            .foregroundStyle(Theme.onDarkMuted)
                        Text(profile.name).font(.kid(30, weight: .heavy))
                        if let hero {
                            HStack(spacing: 6) {
                                Text(hero.name)
                                Text("·").opacity(0.5)
                                Text("Lv.\(profile.level)")
                            }
                            .font(.kid(15))
                            .foregroundStyle(Theme.onDarkMuted)
                        } else {
                            Text("首次进入 · 还没选角色")
                                .font(.kid(13))
                                .foregroundStyle(Color(hex: 0xF0C07F))
                        }
                    }
                    Spacer(minLength: 0)
                    Text(profile.id == "p3" ? "01" : "02")
                        .font(.mono(12))
                        .foregroundStyle(Theme.onDarkFaint)
                        .padding(.top, 2)
                }

                Spacer(minLength: 0)

                VStack(alignment: .leading, spacing: 12) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("角色经验").font(.kid(12))
                            Spacer()
                            Text(hero == nil ? "—" : "\(profile.exp) / \(profile.expMax)")
                                .font(.mono(12))
                        }
                        .foregroundStyle(Theme.onDarkMuted)
                        Bars.exp(Double(profile.exp) / Double(max(1, profile.expMax)))
                            .opacity(hero == nil ? 0.35 : 1)
                    }

                    HStack(spacing: 8) {
                        StatusDot(kind: offSubjects.isEmpty ? .energy : .amber)
                        Text(todayText).font(.kid(13)).foregroundStyle(Theme.onDarkMuted)
                    }
                }

                Rectangle().fill(Theme.lineDark).frame(height: 1)

                HStack {
                    Text(hero == nil ? "选择角色并进入" : "进入训练基地")
                        .font(.kid(16, weight: .bold))
                    Spacer()
                    Image(systemName: "arrow.right")
                        .offset(x: hovering ? 4 : 0)
                        .animation(.easeOut(duration: 0.16), value: hovering)
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, minHeight: 286, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: Theme.panelRadius)
                    .fill(hero == nil ? Color(hex: 0x18364E) : Theme.ink800)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.panelRadius)
                    .strokeBorder(
                        Theme.lineDarkStrong,
                        style: StrokeStyle(lineWidth: 1, dash: hero == nil ? [6, 5] : [])
                    )
            )
            .offset(y: hovering ? -3 : 0)
            .animation(.easeOut(duration: 0.16), value: hovering)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }

    private var todayText: String {
        var text = "今日 \(availableCount) 科 · 约 15 分钟"
        if !offSubjects.isEmpty {
            text += " · " + offSubjects.map(\.name).joined(separator: "、") + "待家长勾选"
        }
        return text
    }
}
