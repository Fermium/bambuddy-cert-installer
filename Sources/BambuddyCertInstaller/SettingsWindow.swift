import AppKit
import CertKit
import SwiftUI

/// A toolbar-style Settings window, one tab per pane, as in Peel Good Inc.
@MainActor
final class SettingsWindowController {
    private let model: Model
    private var window: NSWindow?

    init(model: Model) { self.model = model }

    func show() {
        if window == nil {
            let tabs = NSTabViewController()
            tabs.tabStyle = .toolbar
            tabs.addTabViewItem(tab("General", "gearshape", GeneralPane(model: model)))
            tabs.addTabViewItem(tab("About", "info.circle", AboutView(updater: Updater.current)))
            let window = NSWindow(contentViewController: tabs)
            window.styleMask = [.titled, .closable]
            window.toolbarStyle = .preference
            window.isReleasedWhenClosed = false
            window.center()
            self.window = window
        }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }

    private func tab<V: View>(_ title: String, _ symbol: String, _ view: V) -> NSTabViewItem {
        let host = NSHostingController(rootView: view)
        host.sizingOptions = .preferredContentSize
        host.title = title   // the window's title follows the selected tab
        let item = NSTabViewItem(viewController: host)
        item.label = title
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: title)
        return item
    }
}

struct GeneralPane: View {
    @ObservedObject var model: Model
    @State private var typed = ""

    var body: some View {
        Form {
            Section {
                TextField("Address", text: $typed, prompt: Text("Find automatically"))
                    .onSubmit { save() }
                LabeledContent("Status") {
                    Text(model.bambuddy.map { "Found at \($0.address.host() ?? "")" } ?? (model.checking ? "Looking…" : "Not found"))
                        .foregroundStyle(.secondary)
                }
                HStack {
                    Spacer()
                    Button("Check Again") { save() }.disabled(model.checking)
                }
            } header: {
                Text("Bambuddy")
            } footer: {
                Text("Leave it empty to find Bambuddy automatically, or type an address such as bambuddy.lan or 192.168.1.50:8000")
                    .footer()
            }

            Section("Trusted Certificate") {
                if let trusted = model.trusted {
                    Text(Self.lines(trusted)).font(.caption.monospaced()).textSelection(.enabled)
                    HStack {
                        Spacer()
                        Button("Forget") { model.forgetTrust() }
                    }
                } else {
                    Text("None yet. Trust one from the menu bar").foregroundStyle(.secondary)
                }
            }

            Section {
                Toggle("Add it again after a slicer updates", isOn: $model.fixAfterUpdates)
                Toggle("Open at login", isOn: Binding(get: { model.opensAtLogin }, set: { model.opensAtLogin = $0 }))
            } footer: {
                Text("An update puts back the slicer's own file. The app then adds the certificate again, once the slicer is closed.")
                    .footer()
            }

            Section("Backups") {
                LabeledContent("Space used", value: model.backupSize)
                HStack {
                    Spacer()
                    Button("Show in Finder") { model.showBackups() }
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 480)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear { typed = model.address }
    }

    /// The fingerprint in lines of `pairs` bytes, broken only between bytes, so every line is the same length.
    static func lines(_ fingerprint: String, pairs: Int = 16) -> String {
        let bytes = fingerprint.split(separator: ":")
        return stride(from: 0, to: bytes.count, by: pairs)
            .map { bytes[$0..<min($0 + pairs, bytes.count)].joined(separator: ":") }
            .joined(separator: ":\n")
    }

    private func save() {
        model.address = typed.trimmingCharacters(in: .whitespaces)
        Task { await model.refresh() }
    }
}

private extension Text {
    /// A form footer: secondary, aligned with the rows above it.
    func footer() -> some View {
        foregroundStyle(.secondary).multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct AboutView: View {
    /// nil in the snapshot mode, which shows the defaults.
    let updater: Updater?
    @State private var showLicense = false
    @State private var checks = true
    @State private var installs = false

    static let companyURL = URL(string: "https://find-and-update.company-information.service.gov.uk/company/12425065")!
    static let issuesURL = URL(string: "https://github.com/Fermium/bambuddy-cert-installer/issues/new")!

    private var version: String {
        let info = Bundle.main.infoDictionary ?? [:]
        let short = info["CFBundleShortVersionString"] as? String ?? "dev"
        let build = info["CFBundleVersion"] as? String
        return build.map { "Version \(short) (\($0))" } ?? "Version \(short)"
    }

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            Image(systemName: "checkmark.shield.fill").font(.system(size: 64)).symbolRenderingMode(.hierarchical).foregroundStyle(.secondary)
            Text("Bambuddy Cert Installer").font(.title.weight(.semibold)).padding(.top, 12)
            Text(version).font(.callout).foregroundStyle(.secondary).textSelection(.enabled).padding(.top, 4)

            VStack(alignment: .leading, spacing: 8) {
                Toggle("Check for updates automatically", isOn: $checks)
                    .onChange(of: checks) { _, on in updater?.checksAutomatically = on }
                Toggle("Install updates automatically", isOn: $installs)
                    .onChange(of: installs) { _, on in updater?.installsAutomatically = on }
                    .disabled(!checks)
            }
            .toggleStyle(.checkbox)
            .padding(.top, 20)
            Button("Check for Updates…") { updater?.checkForUpdates() }.padding(.top, 12)

            VStack(spacing: 4) {
                Text("© 2026 Fermium Ltd")
                Link("Company number 12425065", destination: Self.companyURL).font(.callout)
            }
            .padding(.top, 20)

            Button("MIT License") { showLicense = true }.padding(.top, 12)
            Text("Not affiliated with Bambu Lab or Bambuddy").font(.subheadline).foregroundStyle(.secondary).padding(.top, 8)

            Divider().frame(width: 260).padding(.vertical, 20)

            Text("Questions or problems?").font(.headline)
            Button("Open an Issue on GitHub") { NSWorkspace.shared.open(Self.issuesURL) }
                .padding(.top, 8)
            Spacer(minLength: 0)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(32)
        .frame(width: 480, height: 540)
        .sheet(isPresented: $showLicense) { LicenseSheet() }
        .onAppear {
            guard let updater else { return }
            checks = updater.checksAutomatically
            installs = updater.installsAutomatically
        }
    }
}

private struct LicenseSheet: View {
    @Environment(\.dismiss) private var dismiss
    private let text = (Bundle.main.url(forResource: "LICENSE", withExtension: nil)
        .flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? "MIT License\n\nCopyright (c) 2026 Fermium Ltd")
        + (Bundle.main.url(forResource: "LICENSE-Sparkle", withExtension: nil)
            .flatMap { try? String(contentsOf: $0, encoding: .utf8) }
            .map { "\n\nUpdates use Sparkle (sparkle-project.org):\n\n" + $0 } ?? "")

    var body: some View {
        VStack(alignment: .trailing, spacing: 12) {
            ScrollView {
                Text(text).font(.system(.callout, design: .monospaced)).textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
        }
        .padding(20)
        .frame(width: 520, height: 400)
    }
}
