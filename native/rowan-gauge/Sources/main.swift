import AppKit
import Foundation

typealias Object = [String: Any]

func localized(_ key: String) -> String {
  Bundle.main.localizedString(forKey: key, value: key, table: nil)
}
struct Fault: LocalizedError {
  let message: String
  init(_ message: String) { self.message = message }
  var errorDescription: String? { localized(message) }
}

final class Menu: NSObject, NSApplicationDelegate {
  private var item: NSStatusItem!
  private let status = NSMenuItem(title: localized("Ready"), action: nil, keyEquivalent: "")
  private var connection: FooterConnection?
  private var waiting: NSObjectProtocol?
  private var timeout: DispatchWorkItem?
  private var showingDialog = false
  private let codexID = "com.openai.codex"
  private var clients: [NSRunningApplication] {
    NSRunningApplication.runningApplications(withBundleIdentifier: codexID).filter { !$0.isTerminated }
  }

  func applicationDidFinishLaunching(_ note: Notification) {
    item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    item.button?.image = NSImage(systemSymbolName: "chart.bar.fill", accessibilityDescription: localized("Rowan Gauge"))
    item.button?.toolTip = localized("Rowan Gauge")
    if item.button?.image == nil { item.button?.title = localized("Usage") }
    let menu = NSMenu()
    menu.addItem(status)
    menu.addItem(.separator())
    for (title, action) in [(localized("Open Codex with Usage Bar"), #selector(enable)), (localized("Hide Usage Bar"), #selector(disable))] {
      menu.addItem(withTitle: title, action: action, keyEquivalent: "").target = self
    }
    item.menu = menu
    enable()
  }

  private func dialog(_ title: String, _ text: String, buttons: [String]) -> NSApplication.ModalResponse {
    showingDialog = true
    defer { showingDialog = false }
    let alert = NSAlert()
    alert.messageText = title
    alert.informativeText = text
    buttons.forEach { alert.addButton(withTitle: $0) }
    if buttons.count > 1 { alert.buttons.last?.keyEquivalent = "\u{1b}" }
    NSApp.activate(ignoringOtherApps: true)
    return alert.runModal()
  }

  @objc func enable() {
    guard !showingDialog else { return }
    if let connection, connection.running {
      connection.setPaused(false)
      status.title = localized("Open a local chat to see usage")
      clients.first?.activate(options: [.activateAllWindows])
      return
    }
    guard waiting == nil else { clients.first?.activate(options: [.activateAllWindows]); return }
    guard let bundle = FooterConnection.bundle() else {
      _ = dialog(localized("Install Codex Desktop first"), localized("After installing Codex, open Rowan Gauge again."), buttons: [localized("OK")])
      NSApp.terminate(nil)
      return
    }
    guard !clients.isEmpty else { start(bundle); return }
    guard dialog(localized("Enable the usage bar in Codex?"), localized("Codex needs to reopen to show the bar. If a reply is in progress, choose Keep Chatting and open Rowan Gauge again when it finishes."), buttons: [localized("Quit and Reopen Codex"), localized("Keep Chatting")]) == .alertFirstButtonReturn else {
      clients.first?.activate(options: [.activateAllWindows])
      NSApp.terminate(nil)
      return
    }
    requestSwitch(bundle)
  }

  private func requestSwitch(_ bundle: URL) {
    let center = NSWorkspace.shared.notificationCenter
    waiting = center.addObserver(forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main) { [weak self] note in
      guard let self, let exited = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication, exited.bundleIdentifier == self.codexID else { return }
      DispatchQueue.main.async { self.startIfClosed(bundle) }
    }
    let expiry = DispatchWorkItem { [weak self] in
      guard let self, self.waiting != nil else { return }
      self.startIfClosed(bundle)
      guard self.waiting != nil else { return }
      self.cancelWait()
      self.status.title = localized("Codex is still running. Use the menu to try again.")
    }
    timeout = expiry
    DispatchQueue.main.asyncAfter(deadline: .now() + 45, execute: expiry)
    status.title = localized("Waiting for Codex to quit…")
    for client in clients where !client.terminate() && !client.isTerminated {
      cancelWait()
      _ = dialog(localized("Quit Codex when you are ready"), localized("Press ⌘Q in Codex, then open Rowan Gauge again."), buttons: [localized("OK")])
      status.title = localized("Ready for next launch")
      return
    }
    startIfClosed(bundle)
  }

  private func cancelWait() {
    if let waiting { NSWorkspace.shared.notificationCenter.removeObserver(waiting) }
    waiting = nil
    timeout?.cancel()
    timeout = nil
  }

  private func startIfClosed(_ bundle: URL) {
    guard waiting != nil, clients.isEmpty else { return }
    cancelWait()
    start(bundle)
  }

  private func start(_ bundle: URL) {
    let root = ProcessInfo.processInfo.environment["CODEX_HOME"].map { URL(fileURLWithPath: $0) } ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".codex")
    let footer = FooterConnection(root: root.appendingPathComponent("sessions"))
    connection = footer
    footer.changed = { [weak self, weak footer] text in
      guard let self, let footer, self.connection === footer else { return }
      self.status.title = localized(text)
      if text == "Codex has quit." { NSApp.terminate(nil) }
    }
    do {
      try footer.launch(bundle: bundle)
      status.title = localized("Open a local chat to see usage")
    } catch {
      connection = nil
      _ = dialog(localized("Could not open Codex"), error.localizedDescription, buttons: [localized("OK")])
      NSApp.terminate(nil)
    }
  }

  @objc func disable() {
    cancelWait()
    status.title = localized("Usage bar hidden")
    if let connection, connection.running { connection.setPaused(true) } else { NSApp.terminate(nil) }
  }

  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
    if item != nil { enable() }
    return false
  }
}
let app = NSApplication.shared
let menu = Menu(); app.delegate = menu
app.setActivationPolicy(.accessory); app.run()
