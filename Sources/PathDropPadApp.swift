import AppKit
import SwiftUI

@main
struct PathDropPadApp: App {
    @NSApplicationDelegateAdaptor(PathDropPadAppDelegate.self) private var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}

@MainActor
final class PathDropPadAppDelegate: NSObject, NSApplicationDelegate {
    private let model = PathDropPadModel.shared
    private var statusItemController: PathDropPadStatusItemController?
    private var studioWindowController: PathDropPadStudioWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        let studioWindowController = PathDropPadStudioWindowController(model: model)
        self.studioWindowController = studioWindowController
        self.statusItemController = PathDropPadStatusItemController(
            model: model,
            openStudio: { [weak studioWindowController] in
                studioWindowController?.showWindowAndActivate()
            }
        )

        model.activeTab = .paths
        model.appendLaunchArgumentsIfNeeded()
        PathDropPadUpdater.shared.checkOnLaunch { [weak model] message in
            model?.setStatus(message)
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        model.appendIncomingURLs(urls)
        statusItemController?.showPopover()
        NSApp.activate(ignoringOtherApps: true)
    }
}
