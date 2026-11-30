import AppKit
import CertKit
import SwiftUI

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
            tabs.addTabViewItem(tab("About", "info.circle", About.view(updates: Services.updater)))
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
        host.title = title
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
                    Text("None yet, trust one from the menu bar").foregroundStyle(.secondary)
                }
            }

            Section {
                Toggle("Add it again after a slicer updates", isOn: $model.fixAfterUpdates)
                Toggle("Open at login", isOn: Binding(get: { model.opensAtLogin }, set: { model.opensAtLogin = $0 }))
            } footer: {
                Text("An update puts back the slicer's own file, so the app adds the certificate again once the slicer is closed")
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
    func footer() -> some View {
        foregroundStyle(.secondary).multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
    }
}
