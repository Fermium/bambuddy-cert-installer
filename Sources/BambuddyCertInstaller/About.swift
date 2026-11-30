import AppKit
import FermiumCore
import FermiumUI
import SwiftUI

@MainActor
enum About {
    static let issuesURL = URL(string: "https://github.com/Fermium/bambuddy-cert-installer/issues/new")!

    static func view(updates: UpdateControls?) -> some View {
        AboutView(
            identity: .current(),
            icon: Image(systemName: "checkmark.shield.fill").symbolRenderingMode(.hierarchical),
            updates: updates,
            licence: licence(),
            credits: [Credit(name: "Sparkle", url: URL(string: "https://sparkle-project.org"), role: "updates")]
        ) {
            VStack(spacing: 0) {
                Text("Not affiliated with Bambu Lab or Bambuddy")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.top, 12)
                Button("Open an Issue on GitHub") { NSWorkspace.shared.open(issuesURL) }
                    .padding(.top, 12)
            }
        }
    }

    private static func licence() -> Licence {
        let sparkle = Bundle.main.url(forResource: "LICENSE-Sparkle", withExtension: nil)
            .flatMap { try? String(contentsOf: $0, encoding: .utf8) }
        return .bundled(thirdParty: [
            .init(name: "Sparkle", licence: "MIT", url: URL(string: "https://sparkle-project.org"), text: sparkle),
        ])
    }
}
