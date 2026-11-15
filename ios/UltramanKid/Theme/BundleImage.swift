import SwiftUI

struct BundleImage: View {
    let name: String

    var body: some View {
        if let ui = UIImage(named: name) ?? UIImage(contentsOfFile: Bundle.main.path(forResource: name, ofType: "png") ?? "") {
            Image(uiImage: ui)
                .resizable()
                .scaledToFit()
        } else {
            Rectangle().fill(Theme.ink700)
        }
    }
}
