//
//  MWMStatusPopoverController.swift
//  MWM
//
//  The shortcuts panel that hangs below the menu bar icon. It's a panel of our
//  own rather than an NSPopover so we decide where it goes (always inside the
//  visible part of the screen) and when it closes (click outside, or Esc).
//

import Cocoa
import SwiftUI

private final class MWMPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

@objcMembers
final class MWMStatusPopoverController: NSObject {
    private var panel: MWMPanel?
    private var monitors: [Any] = []
    private let onOpenSettings: () -> Void
    private let onOpenMenu: () -> Void
    private let onManageScreens: () -> Void
    private let onReload: () -> Void
    private let onNewShortcut: () -> Void
    private let shortcutsProvider: () -> [MWMShortcutInfo]
    private let onEdit: (MWMShortcutInfo, Bool) -> Void
    private let onDelete: ([MWMShortcutInfo]) -> Void

    init(
        shortcutsProvider: @escaping () -> [MWMShortcutInfo],
        onOpenSettings: @escaping () -> Void,
        onOpenMenu: @escaping () -> Void,
        onManageScreens: @escaping () -> Void,
        onReload: @escaping () -> Void,
        onNewShortcut: @escaping () -> Void,
        onEdit: @escaping (MWMShortcutInfo, Bool) -> Void,
        onDelete: @escaping ([MWMShortcutInfo]) -> Void
    ) {
        self.shortcutsProvider = shortcutsProvider
        self.onOpenSettings = onOpenSettings
        self.onOpenMenu = onOpenMenu
        self.onManageScreens = onManageScreens
        self.onReload = onReload
        self.onNewShortcut = onNewShortcut
        self.onEdit = onEdit
        self.onDelete = onDelete
        super.init()
    }

    var isShown: Bool {
        panel != nil
    }

    @objc(toggleRelativeTo:)
    func toggle(relativeTo button: NSStatusBarButton) {
        if isShown {
            close()
        } else {
            show(relativeTo: button)
        }
    }

    @objc(showRelativeTo:)
    func show(relativeTo button: NSStatusBarButton) {
        close()

        // With several displays each menu bar has its own copy of the icon, and
        // the button only reports one of them. A click tells us which was used.
        let mouse = NSEvent.mouseLocation
        let clicked = NSApp.currentEvent?.type == .leftMouseUp
        let screen = (clicked ? NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } : nil)
            ?? button.window?.screen
            ?? NSScreen.main
        guard let visible = screen?.visibleFrame else { return }
        let anchorX = clicked ? mouse.x : (button.window?.frame.midX ?? visible.maxX)

        let margin: CGFloat = 8
        let size = NSSize(
            width: min(1120, visible.width - margin * 2),
            height: min(660, visible.height - margin * 2)
        )
        let wantedX = anchorX - size.width / 2
        let x = min(max(wantedX, visible.minX + margin), visible.maxX - size.width - margin)
        // visibleFrame ends where the menu bar begins.
        let y = visible.maxY - size.height - 1

        let view = MWMStatusPopoverView(
            arrowX: anchorX - x,
            shortcuts: shortcutsProvider().map { ShortcutItem(info: $0) },
            onOpenSettings: { [weak self] in
                self?.close()
                self?.onOpenSettings()
            },
            onOpenMenu: { [weak self] in
                // After the button's click has finished.
                DispatchQueue.main.async { self?.showMenu() }
            },
            onManageScreens: { [weak self] in
                self?.close()
                self?.onManageScreens()
            },
            onReload: { [weak self] in
                self?.close()
                self?.onReload()
            },
            onNewShortcut: { [weak self] in
                self?.close()
                self?.onNewShortcut()
            },
            onEdit: { [weak self] shortcut, pickingKeys in
                self?.close()
                self?.onEdit(shortcut, pickingKeys)
            },
            onDelete: { [weak self] shortcuts in
                self?.close()
                self?.onDelete(shortcuts)
            }
        )

        let panel = MWMPanel(
            contentRect: NSRect(origin: NSPoint(x: x, y: y), size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.appearance = NSAppearance(named: .darkAqua)
        panel.isReleasedWhenClosed = false
        panel.contentView = NSHostingView(rootView: view)
        panel.makeKeyAndOrderFront(nil)
        self.panel = panel

        watchForDismissal(statusButton: button, iconX: anchorX, menuBarBottom: visible.maxY)
    }

    /// The menu bar menu, over the panel. Choosing something in it closes the panel, so
    /// whatever the item opens isn't left underneath.
    private func showMenu() {
        let chosen = NotificationCenter.default.addObserver(
            forName: NSMenu.willSendActionNotification, object: nil, queue: nil
        ) { [weak self] _ in self?.close() }
        onOpenMenu()
        NotificationCenter.default.removeObserver(chosen)
    }

    func close() {
        monitors.forEach { NSEvent.removeMonitor($0) }
        monitors.removeAll()
        panel?.orderOut(nil)
        panel = nil
    }

    private func watchForDismissal(statusButton button: NSStatusBarButton, iconX: CGFloat, menuBarBottom: CGFloat) {
        let halfIcon = button.bounds.width / 2 + 2
        let clicks: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]

        // Clicks in other apps and on the desktop.
        if let global = NSEvent.addGlobalMonitorForEvents(matching: clicks, handler: { [weak self] _ in
            // A click on our own icon is left to the toggle.
            let mouse = NSEvent.mouseLocation
            if mouse.y >= menuBarBottom && abs(mouse.x - iconX) <= halfIcon { return }
            self?.close()
        }) {
            monitors.append(global)
        }

        // Clicks in MWM's own windows, and Esc.
        if let local = NSEvent.addLocalMonitorForEvents(matching: clicks.union(.keyDown), handler: { [weak self, weak button] event in
            guard let self = self else { return event }
            if event.type == .keyDown {
                if event.keyCode == 53 {
                    self.close()
                    return nil
                }
            } else if event.window !== self.panel && event.window !== button?.window {
                self.close()
            }
            return event
        }) {
            monitors.append(local)
        }
    }
}
