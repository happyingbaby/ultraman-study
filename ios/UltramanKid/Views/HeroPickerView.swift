import SwiftUI

struct HeroPickerView: View {
    @EnvironmentObject private var app: AppState
    @State private var pick: String?

    private var profile: LearningProfile {
        app.profiles.first { $0.id == app.pickerChildId } ?? app.profiles[1]
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ConsoleLabel(text: "FIRST SETUP / PARTNER", color: Theme.energy)
                        .padding(.top, 24)
                    Text("选择你的光之战士")
                        .font(.kid(44, weight: .heavy))
                        .padding(.top, 8)
                    Text("每个档案独立保存角色。之后可以在基地里看到等级、经验与战斗反馈。")
                        .font(.kid(16))
                        .foregroundStyle(Theme.onDarkMuted)
                        .padding(.top, 8)

                    HStack(spacing: 18) {
                        ForEach(DemoArt.heroes) { hero in
                            heroCard(hero)
                        }
                    }
                    .padding(.top, 22)

                    HStack(alignment: .center, spacing: 24) {
                        Text("角色形象来自圆谷官方赛罗、梦比优斯、赛文与怪兽图鉴，仅用于原型评审；正式发布需取得授权。")
                            .font(.kid(12))
                            .foregroundStyle(Theme.onDarkFaint)
                            .frame(maxWidth: 520, alignment: .leading)
                        Spacer()
                        Button {
                            guard let pick else { return }
                            app.setHero(profile.id, pick)
                            app.enterProfile(profile.id)
                        } label: {
                            HStack(spacing: 8) {
                                Text("确认并进入基地")
                                Ico(key: "arrow-right", size: 17)
                            }
                            .frame(minWidth: 240)
                        }
                        .buttonStyle(KidButtonStyle(kind: .primary))
                        .disabled(pick == nil)
                        .opacity(pick == nil ? 0.45 : 1)
                    }
                    .padding(.top, 20)
                    .padding(.bottom, 24)
                }
                .padding(.horizontal, 40)
            }
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Button {
                app.route = .profiles
            } label: {
                Ico(key: "arrow-left", size: 18)
                    .frame(width: 48, height: 48)
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(Theme.lineDark))
            }
            .buttonStyle(.plain)
            Text("选择奥特曼").font(.kid(17, weight: .heavy))
            DemoTag(text: "首次进入")
            Spacer()
            Text("\(profile.name) · \(profile.grade)")
                .font(.kid(13))
                .foregroundStyle(Theme.onDarkMuted)
        }
        .padding(.horizontal, 24)
        .frame(height: 64)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Theme.lineDark).frame(height: 1)
        }
    }

    private func heroCard(_ hero: Hero) -> some View {
        let selected = pick == hero.id
        return Button {
            withAnimation(.easeOut(duration: 0.15)) { pick = hero.id }
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                ZStack(alignment: .topTrailing) {
                    BundleImage(name: hero.bustImage)
                        .frame(maxWidth: .infinity)
                        .frame(height: 230)
                        .clipped()
                    Circle()
                        .fill(selected ? Theme.hero : Color(hex: 0x0D2132).opacity(0.4))
                        .overlay(Circle().stroke(Theme.lineDarkStrong))
                        .overlay {
                            if selected {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(.white)
                            }
                        }
                        .frame(width: 26, height: 26)
                        .padding(14)
                }
                Rectangle().fill(Theme.lineDark).frame(height: 1)
                    .padding(.horizontal, 18)
                VStack(alignment: .leading, spacing: 3) {
                    Text(hero.name).font(.kid(22, weight: .heavy))
                    Text(hero.trait)
                        .font(.mono(12))
                        .foregroundStyle(Theme.onDarkMuted)
                    Text("\(hero.name)系列 · 官方形象")
                        .font(.kid(11))
                        .foregroundStyle(Theme.onDarkFaint)
                        .padding(.top, 4)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 18)
                .padding(.top, 12)
                .padding(.bottom, 18)
            }
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: Theme.panelRadius)
                    .fill(selected ? Color(hex: 0x24425C) : Theme.ink800)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.panelRadius)
                    .strokeBorder(selected ? Theme.hero : Theme.lineDarkStrong, lineWidth: selected ? 1.5 : 1)
            )
        }
        .buttonStyle(.plain)
    }
}
