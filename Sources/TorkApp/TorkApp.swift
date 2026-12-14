import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    var onOpenURLs: (([URL]) -> Void)?
    private var pendingURLs: [URL] = []

    func application(_ application: NSApplication, open urls: [URL]) {
        if let onOpenURLs {
            onOpenURLs(urls)
        } else {
            pendingURLs.append(contentsOf: urls)
        }
    }

    /// Fermer la fenêtre ne quitte pas : les téléchargements continuent, le Dock la rouvre.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func flushPendingURLs() -> [URL] {
        let urls = pendingURLs
        pendingURLs.removeAll()
        return urls
    }
}

@main
struct TorkApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var viewModel = SearchViewModel()

    init() {
        NSApplication.shared.setActivationPolicy(.regular)
        // La version de développement et le mode `--silent` ne prennent jamais le focus.
        if !AppEnvironment.isDev, !CommandLine.arguments.contains("--silent") {
            NSApplication.shared.activate(ignoringOtherApps: true)
        }
    }

    var body: some Scene {
        // Une seule fenêtre : avec WindowGroup, chaque magnet ou fichier .torrent ouvert en créait une autre.
        Window(AppEnvironment.name, id: "main") {
            ContentView(vm: viewModel).tint(FlatMatTheme.accent)
                .appFont(viewModel.legibleFont, viewModel.textScale)
                .frame(minWidth: 1020, minHeight: 640)
                .background(WindowConfigurator())
                .preferredColorScheme(viewModel.appearance.colorScheme)
                .onAppear {
                    Updater.shared.isBusy = { [model = viewModel] in model.hasActiveWork }
                    Updater.shared.start()
                    viewModel.startAutomation()
                    appDelegate.onOpenURLs = { urls in
                        for url in urls {
                            viewModel.handleIncomingURL(url)
                        }
                    }
                    for url in appDelegate.flushPendingURLs() {
                        viewModel.handleIncomingURL(url)
                    }
                }
                .onOpenURL { url in
                    viewModel.handleIncomingURL(url)
                }
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1180, height: 700)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button(L10n.t("about.menu", viewModel.appLanguage)) {
                    AboutWindow.show(viewModel.appLanguage, appearance: viewModel.appearance)
                }
            }
            CommandGroup(replacing: .appSettings) {
                Button(L10n.t("settings.menu", viewModel.appLanguage)) {
                    SettingsWindow.show(viewModel)
                }
                .keyboardShortcut(",", modifiers: .command)
            }
        }
    }
}

/// Configures the hosting `NSWindow` for Flat Mat Design (opaque `#131316`/`#f5f5f7`, hidden titlebar, centered on pointer screen, traffic lights aligned on 31 px axis).
private struct WindowConfigurator: NSViewRepresentable {
    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            guard let window = view.window else { return }
            context.coordinator.attach(to: window)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async {
            guard let window = nsView.window else { return }
            window.backgroundColor = FlatMatTheme.windowBgNS
            context.coordinator.layoutTrafficLights(in: window)
        }
    }

    @MainActor
    final class Coordinator: NSObject {
        private weak var configuredWindow: NSWindow?
        nonisolated(unsafe) private var observers: [NSObjectProtocol] = []

        deinit {
            for observer in observers {
                NotificationCenter.default.removeObserver(observer)
            }
        }

        func attach(to window: NSWindow) {
            if configuredWindow === window {
                layoutTrafficLights(in: window)
                return
            }
            configuredWindow = window

            window.styleMask.insert(.fullSizeContentView)
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.titlebarSeparatorStyle = .none
            window.isMovableByWindowBackground = false
            window.backgroundColor = FlatMatTheme.windowBgNS
            window.setFrameAutosaveName("")

            // Restore saved window size (default 1180x700) and always center on the pointer screen.
            let defaults = UserDefaults.standard
            let savedW = defaults.double(forKey: "tork.windowWidth")
            let savedH = defaults.double(forKey: "tork.windowHeight")
            let desiredW: CGFloat = savedW >= 1020 ? savedW : 1180
            let desiredH: CGFloat = savedH >= 640 ? savedH : 700

            let mouseLocation = NSEvent.mouseLocation
            let targetScreen = NSScreen.screens.first(where: { NSMouseInRect(mouseLocation, $0.frame, false) }) ?? NSScreen.main
            if let visible = targetScreen?.visibleFrame {
                let targetWidth = min(max(1020, desiredW), visible.width - 32)
                let targetHeight = min(max(640, desiredH), visible.height - 32)
                let x = visible.origin.x + (visible.width - targetWidth) / 2
                let y = visible.origin.y + (visible.height - targetHeight) / 2
                window.setFrame(NSRect(x: x, y: y, width: targetWidth, height: targetHeight), display: true)
            }

            layoutTrafficLights(in: window)

            let nc = NotificationCenter.default
            let names: [NSNotification.Name] = [
                NSWindow.didResizeNotification,
                NSWindow.didBecomeKeyNotification,
                NSWindow.didResignKeyNotification,
                NSWindow.didExitFullScreenNotification
            ]
            for name in names {
                let isResize = (name == NSWindow.didResizeNotification)
                let token = nc.addObserver(forName: name, object: window, queue: .main) { [weak self, weak window] _ in
                    guard let self, let window else { return }
                    MainActor.assumeIsolated {
                        self.layoutTrafficLights(in: window)
                        if isResize,
                           !window.styleMask.contains(.fullScreen) {
                            let size = window.frame.size
                            if size.width >= 1020, size.height >= 640 {
                                UserDefaults.standard.set(Double(size.width), forKey: "tork.windowWidth")
                                UserDefaults.standard.set(Double(size.height), forKey: "tork.windowHeight")
                            }
                        }
                    }
                }
                observers.append(token)
            }
        }

        func layoutTrafficLights(in window: NSWindow) {
            let types: [NSWindow.ButtonType] = [.closeButton, .miniaturizeButton, .zoomButton]
            let buttons = types.compactMap { window.standardWindowButton($0) }
            guard let first = buttons.first, let container = first.superview else { return }

            container.clipsToBounds = false
            container.superview?.clipsToBounds = false

            // Align vertical center with the 46 px sidebar header row (8 px top margin + 23 px = 31 px from window top).
            let targetCenterYFromTop: CGFloat = 31
            let startX: CGFloat = 20
            let stepX: CGFloat = 20

            for (index, button) in buttons.enumerated() {
                let size = button.frame.size
                let originY: CGFloat
                if container.isFlipped {
                    originY = targetCenterYFromTop - size.height / 2
                } else {
                    originY = container.bounds.height - targetCenterYFromTop - size.height / 2
                }
                button.setFrameOrigin(NSPoint(x: startX + CGFloat(index) * stepX, y: originY))
            }
        }
    }
}
