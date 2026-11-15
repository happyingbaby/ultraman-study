import SwiftUI

enum Icon {
    static func name(_ key: String) -> String {
        switch key {
        case "book": "book"
        case "calc": "function"
        case "globe": "globe"
        case "flask": "flask"
        case "clock": "clock"
        case "check": "checkmark"
        case "check-circle": "checkmark.circle"
        case "x": "xmark"
        case "x-circle": "xmark.circle"
        case "arrow-right": "arrow.right"
        case "arrow-left": "arrow.left"
        case "arrow-up-right": "arrow.up.right"
        case "chevron-right": "chevron.right"
        case "play": "play.fill"
        case "stop": "stop.fill"
        case "pause": "pause.fill"
        case "mic": "mic"
        case "camera": "camera"
        case "refresh": "arrow.clockwise"
        case "rotate": "arrow.triangle.2.circlepath"
        case "spark": "sparkles"
        case "lifebuoy": "lifepreserver"
        case "volume": "speaker.wave.2"
        case "info": "info.circle"
        case "alert": "exclamationmark.triangle"
        case "upload": "arrow.up.circle"
        case "cloud-off": "icloud.slash"
        case "lock": "lock"
        default: "circle"
        }
    }
}

struct Ico: View {
    var key: String
    var size: CGFloat = 18
    var weight: Font.Weight = .medium
    var body: some View {
        Image(systemName: Icon.name(key))
            .font(.system(size: size, weight: weight))
            .frame(width: size + 2, height: size + 2)
    }
}

struct ScreenHeader: View {
    let childName: String
    let grade: String
    let heroImage: String?
    var context: String
    var onProfile: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: 12) {
            Button {
                onProfile?()
            } label: {
                HStack(spacing: 10) {
                    AvatarView(image: heroImage, size: 34)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(childName).font(.kid(15, weight: .bold))
                        Text(grade).font(.kid(11)).foregroundStyle(Theme.onDarkMuted)
                    }
                }
                .padding(.vertical, 4)
                .padding(.horizontal, 4)
            }
            .buttonStyle(.plain)
            .disabled(onProfile == nil)

            Rectangle().fill(Theme.lineDark).frame(width: 1, height: 24)
            Text(context).font(.kid(14)).foregroundStyle(Theme.onDarkMuted)
            Spacer()
        }
        .padding(.horizontal, 24)
        .frame(height: 72)
        .background(Theme.ink900)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Theme.lineDark).frame(height: 1)
        }
    }
}

struct AvatarView: View {
    var image: String?
    var size: CGFloat
    var body: some View {
        ZStack {
            Circle().fill(Theme.ink800)
            Circle().stroke(Theme.lineDarkStrong, lineWidth: 1)
            if let image {
                BundleImage(name: image)
                    .frame(width: size, height: size)
                    .clipShape(Circle())
            } else {
                Text("?").font(.mono(size * 0.4)).foregroundStyle(Theme.onDarkMuted)
            }
        }
        .frame(width: size, height: size)
    }
}
