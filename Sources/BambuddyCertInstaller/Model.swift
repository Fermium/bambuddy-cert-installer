import AppKit
import CertKit
import FermiumCore
import Foundation

@MainActor
final class Model: ObservableObject {
    struct Row: Identifiable {
        var slicer: Slicer
        var state: Installer.State?
        var running = false
        var version: String
        var id: String { slicer.id }
    }

    @Published private(set) var bambuddy: Bambuddy?
    @Published private(set) var cert: CACertificate?
    @Published private(set) var rows: [Row] = []
    @Published private(set) var checking = false
    @Published private(set) var busy: Set<String> = []
    @Published private(set) var lastCheck: Date?
    @Published var message: String?
    @Published private(set) var note: String?

    @Published private(set) var trusted = UserDefaults.standard.string(forKey: Keys.trusted)
    @Published var address = UserDefaults.standard.string(forKey: Keys.address) ?? "" {
        didSet { UserDefaults.standard.set(address.trimmingCharacters(in: .whitespaces), forKey: Keys.address) }
    }
    @Published var fixAfterUpdates = UserDefaults.standard.object(forKey: Keys.fix) as? Bool ?? true {
        didSet { UserDefaults.standard.set(fixAfterUpdates, forKey: Keys.fix) }
    }

    private enum Keys {
        static let trusted = "trustedFingerprint", address = "bambuddyAddress", fix = "fixAfterUpdates", managed = "managedSlicers"
    }

    private var managed: Set<String> {
        get { Set(UserDefaults.standard.stringArray(forKey: Keys.managed) ?? []) }
        set { UserDefaults.standard.set(newValue.sorted(), forKey: Keys.managed) }
    }

    let installer = Installer()
    private var timer: Timer?
    private var watcher: FolderWatcher?
    private var pending: Task<Void, Never>?

    var needsConfirming: Bool { cert != nil && trusted == nil }
    var changed: Bool { cert != nil && trusted != nil && cert?.fingerprint != trusted }
    var ready: Bool { cert != nil && trusted == cert?.fingerprint }
    var allGood: Bool { ready && !rows.isEmpty && rows.allSatisfy { $0.state?.trusted == true && $0.state?.signatureValid == true } }

    init() {
        Task {
            await refresh()
            for wait in [3, 10, 30] where cert == nil {
                try? await Task.sleep(for: .seconds(wait))
                await refresh()
            }
        }
        timer = Timer.scheduledTimer(withTimeInterval: 1800, repeats: true) { [weak self] _ in
            Task { @MainActor in await self?.refresh() }
        }
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.soon() }
        }
        center.addObserver(forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main) { [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            MainActor.assumeIsolated {
                if let id = app?.bundleIdentifier, self?.rows.contains(where: { $0.slicer.bundleID == id }) == true { self?.soon() }
            }
        }
        watchApplications()
    }


    func soon(_ seconds: Double = 5) {
        pending?.cancel()
        pending = Task {
            try? await Task.sleep(for: .seconds(seconds))
            if !Task.isCancelled { await refresh() }
        }
    }

    func refresh() async {
        guard !checking else { AppLog.info("app", "check skipped: one is running"); return }
        AppLog.info("app", "checking")
        checking = true
        defer { checking = false }
        let typed = address.trimmingCharacters(in: .whitespaces)
        if !typed.isEmpty {
            do {
                guard let server = Self.server(from: typed) else { throw CertError.notBambuddy(typed) }
                cert = try await server.certificate()
                bambuddy = server
                message = nil
            } catch {
                bambuddy = nil
                cert = nil
                message = "\(error)"
            }
        } else if let (server, found) = await Bambuddy.find() {
            bambuddy = server
            cert = found
            message = nil
        } else {
            bambuddy = nil
            cert = nil
            message = "Turn on its Virtual Printer, or type its address in Settings"
        }
        await reloadSlicers()
        if fixAfterUpdates { await fixUpdated() }
        lastCheck = Date()
    }

    func reloadSlicers() async {
        let slicers = Slicer.installed()
        let installer = installer, cert = cert
        let states = await Task.detached { slicers.map { installer.state(of: $0, for: cert) } }.value
        rows = zip(slicers, states).map { slicer, state in
            let info = Bundle(url: slicer.app)?.infoDictionary
            return Row(slicer: slicer, state: state, running: slicer.isRunning, version: info?["CFBundleShortVersionString"] as? String ?? "")
        }
    }

    private func fixUpdated() async {
        guard ready, let cert else { return }
        let slicers = rows.map(\.slicer), managed = managed, installer = installer
        let running = Set(rows.filter { $0.slicer.isRunning }.map(\.id))
        guard slicers.contains(where: { managed.contains($0.bundleID) }) else { return }
        let result = await Task.detached { installer.fixUpdated(slicers, cert: cert, managed: managed, running: running) }.value
        AppLog.info("app", "after-update check of \(slicers.count) slicers: fixed \(result.fixed.map(\.name)), failed \(result.failed.count)")
        if !result.fixed.isEmpty {
            note = "Added the certificate again to \(result.fixed.map(\.name).joined(separator: " and ")) after an update"
            await reloadSlicers()
        }
        if let (slicer, error) = result.failed.first { message = "\(slicer.name) updated. Adding the certificate again failed: \(error)" }
    }

    private func watchApplications() {
        let folders = ["/Applications", FileManager.default.homeDirectoryForCurrentUser.appending(path: "Applications").path]
        watcher = FolderWatcher(folders) { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.busy.isEmpty else { return }
                AppLog.info("app", "Applications changed")
                self.soon(10)
            }
        }
    }


    func trust() {
        guard let cert else { return }
        trusted = cert.fingerprint
        UserDefaults.standard.set(cert.fingerprint, forKey: Keys.trusted)
    }

    func forgetTrust() {
        trusted = nil
        UserDefaults.standard.removeObject(forKey: Keys.trusted)
    }

    func add(_ row: Row) {
        guard ready, let cert else { return }
        run(row) { installer, slicer in try installer.install(cert, into: slicer) }
        managed.insert(row.slicer.bundleID)
    }

    func undo(_ row: Row) {
        run(row) { installer, slicer in try installer.undo(slicer) }
        managed.remove(row.slicer.bundleID)
    }

    private func run(_ row: Row, _ action: @escaping @Sendable (Installer, Slicer) throws -> Void) {
        if row.slicer.isRunning {
            message = "\(CertError.slicerRunning(row.slicer.name))"
            return
        }
        busy.insert(row.id)
        message = nil
        note = nil
        let installer = installer, slicer = row.slicer
        Task {
            do {
                try await Task.detached { try action(installer, slicer) }.value
            } catch {
                message = "\(error)"
            }
            await reloadSlicers()
            busy.remove(row.id)
        }
    }

    func openBambuddy() {
        if let address = bambuddy?.address { NSWorkspace.shared.open(address) }
    }


    let loginItem = LoginItem()

    var opensAtLogin: Bool {
        get { loginItem.isOn }
        set {
            loginItem.set(newValue)
            if let error = loginItem.lastError {
                message = "macOS didn't change Open at Login: \(error)"
            }
            objectWillChange.send()
        }
    }

    var backupSize: String {
        let files = FileManager.default.enumerator(at: installer.backups, includingPropertiesForKeys: [.totalFileAllocatedSizeKey])
        var total = 0
        while let file = files?.nextObject() as? URL {
            total += (try? file.resourceValues(forKeys: [.totalFileAllocatedSizeKey]).totalFileAllocatedSize) ?? 0
        }
        return total == 0 ? "None" : ByteCountFormatter.string(fromByteCount: Int64(total), countStyle: .file)
    }

    func showBackups() {
        try? FileManager.default.createDirectory(at: installer.backups, withIntermediateDirectories: true)
        NSWorkspace.shared.activateFileViewerSelecting([installer.backups])
    }

    static func server(from text: String) -> Bambuddy? {
        guard var parts = URLComponents(string: text.contains("://") ? text : "http://\(text)"), parts.host?.isEmpty == false else { return nil }
        if parts.port == nil, !text.contains("://") { parts.port = Bambuddy.port }
        return parts.url.map { Bambuddy(address: $0) }
    }
}
