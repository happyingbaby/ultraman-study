import SwiftUI

struct BattlePanel: View {
    enum Mode {
        case base, quiz, summary

        var label: String {
            switch self {
            case .base: "TRAINING / READY"
            case .quiz: "BATTLE / LIVE"
            case .summary: "RESULT / UNSAVED"
            }
        }
    }

    let mode: Mode
    let hero: Hero
    let heroLevel: Int
    let monster: Monster
    let stage: Int
    let monsterHp: Int
    let exp: Int
    let expMax: Int
    var stateText: String
    var stateKind: StatusDot.Kind = .energy
    var note: String

    private var heroImage: String { hero.side(for: heroLevel) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                ConsoleLabel(text: mode.label)
                Spacer()
                Text("STAGE \(String(format: "%02d", stage))")
                    .font(.mono(9, weight: .semibold))
                    .tracking(1)
                    .foregroundStyle(Theme.focusDark)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Theme.focusDark.opacity(0.08)))
                    .overlay(Capsule().stroke(Theme.focusDark.opacity(0.22)))
                Spacer()
                HStack(spacing: 7) {
                    StatusDot(kind: stateKind)
                    Text(stateText).font(.kid(11)).foregroundStyle(Theme.onDarkMuted)
                }
            }

            Spacer(minLength: 0)

            HStack(alignment: .bottom, spacing: 2) {
                fighter(image: heroImage, name: hero.name)
                Text("VS")
                    .font(.mono(11))
                    .tracking(1.2)
                    .foregroundStyle(Theme.onDarkFaint)
                    .padding(.bottom, 34)
                fighter(image: monster.image, name: monster.name, monsterStyle: true)
            }
            .padding(.vertical, 10)

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("怪兽体力").font(.kid(12))
                    Spacer()
                    Text("\(monsterHp)%").font(.mono(12))
                }
                .foregroundStyle(Theme.onDarkMuted)
                Bars.hp(Double(monsterHp) / 100)
            }

            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    Text(heroTitle).font(.kid(12, weight: .semibold))
                    Spacer()
                    Text("\(exp) / \(expMax)").font(.mono(12))
                }
                .foregroundStyle(Theme.onDarkMuted)
                Bars.exp(Double(exp) / Double(max(1, expMax)))
            }
            .padding(.top, 14)

            Text(note)
                .font(.kid(11))
                .foregroundStyle(Theme.onDarkFaint)
                .padding(.top, 14)
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: Theme.panelRadius)
                .fill(Color(hex: 0x142F46))
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.panelRadius)
                .strokeBorder(Theme.lineDark)
        )
    }

    private var heroTitle: String {
        var text = "\(hero.name) · Lv.\(heroLevel)"
        if let form = hero.formName(for: heroLevel) { text += " · \(form)" }
        return text
    }

    // 图高 300 对齐原型 clamp(230px, 38vh, 340px)；不要给外框固定高度，否则 scaledToFit 会在框内居中留白
    private func fighter(image: String, name: String, monsterStyle: Bool = false) -> some View {
        VStack(spacing: 4) {
            BundleImage(name: image)
                .frame(maxHeight: 300)
                .grayscale(monsterHp <= 0 && monsterStyle ? 0.9 : 0)
                .opacity(monsterHp <= 0 && monsterStyle ? 0.45 : 1)
            Text(name)
                .font(.kid(13, weight: .bold))
                .foregroundStyle(monsterStyle ? Color(hex: 0xF2C3C8) : Theme.onDark)
        }
        .frame(maxWidth: .infinity)
    }
}
