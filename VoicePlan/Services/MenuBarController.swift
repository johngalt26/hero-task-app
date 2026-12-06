#if os(macOS)
import AppKit
import SwiftUI

// AppDelegate manages the menu bar status item, popover, and global hotkey.
// Registered via @NSApplicationDelegateAdaptor in VoicePlanApp.
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?
    private var popover: NSPopover?
    private var globalMonitor: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupStatusItem()
        setupGlobalHotkey()
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let monitor = globalMonitor {
            NSEvent.removeMonitor(monitor)
        }
    }

    // MARK: - Status Item

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem?.button {
            button.image = NSImage(systemSymbolName: "mic.fill", accessibilityDescription: "Hero Task")
            button.action = #selector(togglePopover)
            button.target = self
        }

        let captureView = MenuBarCaptureView(onDismiss: { [weak self] in
            self?.closePopover()
        })
        .modelContainer(ModelContainerProvider.shared)

        let hosting = NSHostingController(rootView: captureView)
        hosting.preferredContentSize = NSSize(width: 320, height: 360)

        let pop = NSPopover()
        pop.contentViewController = hosting
        pop.behavior = .transient
        pop.animates = true
        popover = pop
    }

    @objc private func togglePopover() {
        guard let button = statusItem?.button, let popover else { return }
        if popover.isShown {
            popover.performClose(nil)
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    private func closePopover() {
        popover?.performClose(nil)
    }

    // MARK: - Global Hotkey (⌘⇧V)

    private func setupGlobalHotkey() {
        if AXIsProcessTrusted() {
            registerHotkey()
        } else {
            // Prompt user to grant Accessibility permission; hotkey won't work until granted.
            let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
            AXIsProcessTrustedWithOptions(options)
            // Re-check after a short delay — user may have just granted access.
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
                if AXIsProcessTrusted() { self?.registerHotkey() }
            }
        }
    }

    private func registerHotkey() {
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            // ⌘⇧V: Command + Shift, key code 9 = V on standard layouts
            let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            if flags == [.command, .shift] && event.keyCode == 9 {
                DispatchQueue.main.async { self?.togglePopover() }
            }
        }
    }
}
#endif
