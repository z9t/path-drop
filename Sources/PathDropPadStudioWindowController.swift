import AppKit
import SwiftUI

@MainActor
final class PathDropPadStudioWindowController: NSWindowController {
    init(model: PathDropPadModel) {
        let contentViewController = NSHostingController(rootView: PathDropPadView(model: model))
        let window = NSWindow(contentViewController: contentViewController)
        window.title = "Path Drop Pad Studio"
        window.setContentSize(NSSize(width: 760, height: 700))
        window.minSize = NSSize(width: 760, height: 700)
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.isReleasedWhenClosed = false
        super.init(window: window)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func showWindowAndActivate() {
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
