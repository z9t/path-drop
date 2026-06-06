import AppKit
import Combine
import SwiftUI

@MainActor
final class PathDropPadStatusItemController: NSObject {
    private let model: PathDropPadModel
    private let openStudio: () -> Void
    private let statusItem: NSStatusItem
    private let popover: NSPopover
    private var cancellables: Set<AnyCancellable> = []

    init(model: PathDropPadModel, openStudio: @escaping () -> Void) {
        self.model = model
        self.openStudio = openStudio
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        self.popover = NSPopover()
        super.init()

        configurePopover()
        configureStatusItem()
        bindModel()
    }

    func showPopover() {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            return
        }
        model.activeTab = .paths
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }

    private func configurePopover() {
        popover.behavior = .transient
        popover.contentSize = NSSize(width: 440, height: 700)
        popover.contentViewController = NSHostingController(
            rootView: PathDropPadView(model: model, compactMode: true)
        )
    }

    private func configureStatusItem() {
        guard let button = statusItem.button else { return }
        button.image = PathDropPadMenuBarIcon.image(for: model.menuBarIconState)
        button.imagePosition = .imageOnly
        button.target = self
        button.action = #selector(handleStatusItemClick(_:))
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
    }

    private func bindModel() {
        model.$activeTab
            .combineLatest(model.$entries, model.$noteText)
            .receive(on: RunLoop.main)
            .sink { [weak self] _, _, _ in
                self?.updateButtonImage()
            }
            .store(in: &cancellables)
    }

    private func updateButtonImage() {
        statusItem.button?.image = PathDropPadMenuBarIcon.image(for: model.menuBarIconState)
    }

    @objc
    private func handleStatusItemClick(_ sender: NSStatusBarButton) {
        guard let event = NSApp.currentEvent else {
            togglePopover()
            return
        }

        switch event.type {
        case .rightMouseUp:
            showContextMenu()
        default:
            togglePopover()
        }
    }

    private func togglePopover() {
        if popover.isShown {
            popover.performClose(nil)
        } else {
            showPopover()
        }
    }

    private func showContextMenu() {
        let menu = NSMenu()

        let openStudioItem = NSMenuItem(title: "Open Studio", action: #selector(openStudioAction), keyEquivalent: "")
        openStudioItem.target = self
        menu.addItem(openStudioItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit Path Drop Pad", action: #selector(quitAction), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc
    private func openStudioAction() {
        openStudio()
    }

    @objc
    private func quitAction() {
        NSApp.terminate(nil)
    }
}
