import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: 1
        )
    }
}

enum Theme {
    static let ink950 = Color(hex: 0x0D2132)
    static let ink900 = Color(hex: 0x122B41)
    static let ink = Color(hex: 0x17324D)
    static let ink800 = Color(hex: 0x1E3B54)
    static let ink700 = Color(hex: 0x2A4A62)
    static let ink600 = Color(hex: 0x3C5A70)
    static let ink500 = Color(hex: 0x527086)
    static let ink400 = Color(hex: 0x7B93A5)
    static let ink300 = Color(hex: 0xA6B8C6)
    static let ink200 = Color(hex: 0xC8D5E0)
    static let ink100 = Color(hex: 0xE4ECF3)

    static let cloud = Color(hex: 0xF7FAFD)
    static let paper = Color(hex: 0xFFFFFF)
    static let silver = Color(hex: 0xDDE5ED)
    static let silverSoft = Color(hex: 0xEDF3F8)
    static let silverDeep = Color(hex: 0xCBD9E4)

    static let hero = Color(hex: 0xC63748)
    static let hero600 = Color(hex: 0xAC2C3D)
    static let heroSoft = Color(hex: 0xF9E7EA)
    static let energy = Color(hex: 0x007C83)
    static let energySoft = Color(hex: 0xE0F1F1)
    static let amber = Color(hex: 0x7A4A0E)
    static let amberSoft = Color(hex: 0xFBF0DC)
    static let danger = Color(hex: 0x9E2533)
    static let dangerSoft = Color(hex: 0xFBE8EB)

    static let onDark = Color(hex: 0xF2F7FB)
    static let onDarkMuted = Color(hex: 0xAFC2D2)
    static let onDarkFaint = Color(hex: 0x8BA1B3)
    static let lineDark = Color.white.opacity(0.14)
    static let lineDarkStrong = Color.white.opacity(0.28)

    static let hpFill = Color(hex: 0xD2606B)
    static let expFill = Color(hex: 0x58C9CD)
    static let focusDark = Color(hex: 0x8FE3E6)
    static let focusLight = Color(hex: 0x005F66)

    static let panelRadius: CGFloat = 18
}

extension Font {
    static func kid(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .default)
    }
    static func mono(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }
}

struct ConsoleLabel: View {
    let text: String
    var color: Color = Theme.onDarkMuted
    var body: some View {
        Text(text)
            .font(.mono(11, weight: .semibold))
            .tracking(1.8)
            .foregroundStyle(color)
    }
}

struct DemoTag: View {
    var text = "演示数据"
    var body: some View {
        Text(text)
            .font(.mono(10, weight: .semibold))
            .tracking(1.2)
            .foregroundStyle(Theme.onDarkMuted)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .overlay(RoundedRectangle(cornerRadius: 4).stroke(Theme.lineDarkStrong))
    }
}

struct StatusDot: View {
    enum Kind { case energy, amber, muted }
    var kind: Kind = .energy
    var body: some View {
        Circle()
            .fill(kind == .energy ? Theme.energy : kind == .amber ? Theme.amber : Theme.ink400)
            .frame(width: 7, height: 7)
            .overlay(
                Circle().stroke(
                    (kind == .energy ? Theme.energy : kind == .amber ? Theme.amber : Theme.ink400).opacity(0.16),
                    lineWidth: 3
                )
            )
    }
}

struct Bars {
    static func hp(_ value: Double) -> some View {
        SegmentedBar(value: value, fill: Theme.hpFill, height: 10, segments: 10)
    }
    static func exp(_ value: Double, height: CGFloat = 5) -> some View {
        Capsule()
            .fill(Color.white.opacity(0.14))
            .frame(height: height)
            .overlay(alignment: .leading) {
                GeometryReader { geo in
                    Capsule()
                        .fill(Theme.expFill)
                        .frame(width: geo.size.width * max(0, min(1, value)))
                }
            }
    }
}

struct SegmentedBar: View {
    let value: Double
    let fill: Color
    let height: CGFloat
    let segments: Int
    var body: some View {
        GeometryReader { geo in
            let gap: CGFloat = 2
            let w = (geo.size.width - gap * CGFloat(segments - 1)) / CGFloat(segments)
            HStack(spacing: gap) {
                ForEach(0..<segments, id: \.self) { i in
                    let segStart = Double(i) / Double(segments)
                    RoundedRectangle(cornerRadius: 2)
                        .fill(segStart < value ? fill : Color.white.opacity(0.14))
                        .frame(width: w, height: height)
                }
            }
        }
        .frame(height: height)
    }
}

struct TrainingBackground: View {
    var body: some View {
        ZStack {
            Theme.ink950
            LinearGradient(
                colors: [Color(hex: 0x143A4C).opacity(0.55), .clear],
                startPoint: .topLeading,
                endPoint: .center
            )
            Canvas { context, size in
                let step: CGFloat = 40
                let line = Color(hex: 0xDDE8F1).opacity(0.05)
                var path = Path()
                var x: CGFloat = 0
                while x < size.width {
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x, y: size.height))
                    x += step
                }
                var y: CGFloat = 0
                while y < size.height {
                    path.move(to: CGPoint(x: 0, y: y))
                    path.addLine(to: CGPoint(x: size.width, y: y))
                    y += step
                }
                context.stroke(path, with: .color(line), lineWidth: 1)
            }
        }
        .ignoresSafeArea()
    }
}

struct KidButtonStyle: ButtonStyle {
    enum Kind { case primary, secondary, ghost, quiet, dangerQuiet }
    var kind: Kind = .primary
    var light = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.kid(17, weight: .bold))
            .padding(.horizontal, kind == .ghost ? 12 : 22)
            .frame(minHeight: 48)
            .foregroundStyle(foreground)
            .background(background, in: RoundedRectangle(cornerRadius: 10))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(border, lineWidth: kind == .secondary || kind == .dangerQuiet ? 1 : 0)
            )
            .opacity(configuration.isPressed ? 0.85 : 1)
            .scaleEffect(configuration.isPressed ? 0.99 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }

    private var foreground: Color {
        switch kind {
        case .primary: .white
        case .secondary, .dangerQuiet: light ? Theme.ink : Theme.onDark
        case .ghost: light ? Theme.ink500 : Theme.onDarkMuted
        case .quiet: Theme.onDarkMuted
        }
    }

    private var background: Color {
        switch kind {
        case .primary: Theme.hero
        case .secondary: light ? Theme.paper : .clear
        case .ghost: .clear
        case .quiet: .clear
        case .dangerQuiet: light ? Theme.paper : .clear
        }
    }

    private var border: Color {
        switch kind {
        case .secondary: light ? Theme.silverDeep : Theme.lineDarkStrong
        case .quiet: Theme.lineDarkStrong
        case .dangerQuiet: Theme.danger
        case .primary, .ghost: .clear
        }
    }
}
