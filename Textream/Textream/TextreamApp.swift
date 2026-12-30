//
//  TextreamApp.swift
//  Textream
//
//  Created by Fatih Kadir Akın on 8.02.2026.
//

import SwiftUI
import OSLog
import TranscribeCpp

extension Notification.Name {
    static let openSettings = Notification.Name("openSettings")
    static let openAbout = Notification.Name("openAbout")
    static let startPrompter = Notification.Name("startPrompter")
}

class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let lifecycleLogger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "io.github.suwonyoo.CamWhisper",
        category: "AppLifecycle"
    )

    func applicationWillFinishLaunching(_ notification: Notification) {
        NSWindow.allowsAutomaticWindowTabbing = false
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        if CommandLine.arguments.contains("--check-launch") {
            // Exercise the real scene, without opening a microphone or starting servers.
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                guard let window = NSApp.windows.first(where: {
                    !($0 is NSPanel) && $0.isVisible && $0.screen != nil &&
                    $0.frame.width >= 760 && $0.frame.height >= 504
                }) else {
                    fputs("No visible session window\n", stderr)
                    exit(1)
                }
                print("Launch check passed: \(Int(window.frame.width)) x \(Int(window.frame.height))")
                exit(0)
            }
            return
        }
        NSApp.servicesProvider = TextreamService.shared
        NSUpdateDynamicServices()

        // Route native transcribe.cpp diagnostics to the system log. ggml emits
        // verbose per-kernel detail at info level; keep only warnings/errors.
        let logSubsystem = Bundle.main.bundleIdentifier ?? "io.github.suwonyoo.CamWhisper"
        Transcribe.setLogHandler { level, message in
            guard level == .warn || level == .error else { return }
            let logger = Logger(subsystem: logSubsystem, category: "LocalSpeech")
            if level == .error {
                logger.error("\(message, privacy: .private)")
            } else {
                logger.warning("\(message, privacy: .private)")
            }
        }

        // Set window delegate to intercept close, disable tabs and fullscreen
        DispatchQueue.main.async {
            for window in NSApp.windows where !(window is NSPanel) {
                window.delegate = self
                window.tabbingMode = .disallowed
                window.collectionBehavior.remove(.fullScreenPrimary)
                window.collectionBehavior.insert(.fullScreenNone)
            }
            self.removeUnwantedMenus()
        }
    }

    private func removeUnwantedMenus() {
        guard let mainMenu = NSApp.mainMenu else { return }
        // Remove View and Window menus (keep Edit for copy/paste)
        let menusToRemove = ["View", "Window"]
        for title in menusToRemove {
            if let index = mainMenu.items.firstIndex(where: { $0.title == title }) {
                mainMenu.removeItem(at: index)
            }
        }
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        if TextreamService.shared.hasUnsavedChanges {
            guard TextreamService.shared.confirmDiscardIfNeeded() else { return false }
        }
        NSApp.terminate(nil)
        return false
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard
            TextreamService.shared.overlayController.isShowing,
            let event = NSAppleEventManager.shared().currentAppleEvent,
            event.eventClass == kCoreEventClass,
            event.eventID == kAEQuitApplication,
            event.paramDescriptor(forKeyword: kAEQuitReason) == nil
        else {
            return .terminateNow
        }

        lifecycleLogger.warning("Blocked external quit while the teleprompter was active")
        return .terminateCancel
    }

    func applicationWillTerminate(_ notification: Notification) {
        // Release the local model while the process is still fully alive: the
        // native Metal backend asserts if its device tears down during static
        // destruction while a model is still loaded (upstream ggml constraint).
        LocalSpeechEngine.shared.unloadModelSynchronously()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if TextreamService.shared.launchedExternally {
            TextreamService.shared.launchedExternally = false
            NSApp.setActivationPolicy(.regular)
        }
        if !flag {
            // Show existing window instead of letting SwiftUI create a duplicate
            for window in NSApp.windows where !(window is NSPanel) {
                window.makeKeyAndOrderFront(nil)
                return false
            }
        }
        return true
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls {
            TextreamService.shared.handleURL(url)
        }
    }
}

@main
struct TextreamApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        WindowGroup {
            ConversationRoot()
                .onOpenURL { url in
                    TextreamService.shared.handleURL(url)
                }
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)

        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("About CamWhisper") {
                    NotificationCenter.default.post(name: .openAbout, object: nil)
                }
            }
            CommandGroup(after: .appSettings) {
                Button("Settings…") {
                    NotificationCenter.default.post(name: .openSettings, object: nil)
                }
                .keyboardShortcut(",", modifiers: .command)
            }
            CommandGroup(replacing: .newItem) {
                Button("Open File or Presentation…") {
                    TextreamService.shared.openFile()
                }
                .keyboardShortcut("o", modifiers: .command)

                Divider()

                Button("Save") {
                    TextreamService.shared.saveFile()
                }
                .keyboardShortcut("s", modifiers: .command)

                Button("Save As…") {
                    TextreamService.shared.saveFileAs()
                }
                .keyboardShortcut("s", modifiers: [.command, .shift])

                Divider()

                Button("Start Prompter") {
                    NotificationCenter.default.post(name: .startPrompter, object: nil)
                }
                .keyboardShortcut(.return, modifiers: .command)
            }
            CommandMenu("Cues") {
                Button("Preview Camera Cues") { CameraCues.shared.showPreview() }
                    .keyboardShortcut("k", modifiers: [.command, .shift])
                Button("Suggest Now") { Conversation.shared.suggestNow() }
                    .keyboardShortcut("j", modifiers: [.command, .shift])
                Button("Prompter Cue List…") { CameraCues.shared.configure() }
            }
            CommandGroup(replacing: .windowArrangement) { }
            CommandGroup(replacing: .help) {
                Button("CamWhisper Help") {
                    if let url = URL(string: "https://github.com/suwonyoo/CamWhisper") {
                        NSWorkspace.shared.open(url)
                    }
                }
                Button("Keyboard Shortcuts") {
                    KeyboardShortcutsWindowController.shared.show()
                }
                .keyboardShortcut("/", modifiers: .command)
            }
        }
    }
}
