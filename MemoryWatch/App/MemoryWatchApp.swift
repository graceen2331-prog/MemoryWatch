import AppKit
import Combine
import SwiftUI

@main
struct MemoryWatchApp: App {
    @NSApplicationDelegateAdaptor(MemoryWatchAppDelegate.self) private var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}

/// AppKit owns the status item so it remains visible for the entire process lifetime.
/// SwiftUI is still used for the actual popover content.
@MainActor
final class MemoryWatchAppDelegate: NSObject, NSApplicationDelegate {
    private let notificationManager = NotificationManager()
    private lazy var monitor = MemoryPressureMonitor(
        notificationManager: notificationManager
    )

    private var statusItem: NSStatusItem?
    private let popover = NSPopover()
    private var cancellables = Set<AnyCancellable>()

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Keep a Dock presence as a reliable fallback when a crowded MacBook
        // menu bar pushes third-party status items behind the notch.
        NSApplication.shared.setActivationPolicy(.regular)
        ProcessInfo.processInfo.disableAutomaticTermination(
            "MemoryWatch 正在持续监听系统内存压力"
        )
        notificationManager.start()
        configurePopover()
        configureStatusItem()
        bindStatusItem()

        // A menu-bar-only app must visibly acknowledge every launch.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
            self?.showPopover()
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationShouldHandleReopen(
        _ sender: NSApplication,
        hasVisibleWindows flag: Bool
    ) -> Bool {
        showPopover()
        return true
    }

    private func configurePopover() {
        let content = MenuBarPanel(
            monitor: monitor,
            notificationManager: notificationManager
        )
        let hostingController = NSHostingController(rootView: content)
        hostingController.view.frame = NSRect(x: 0, y: 0, width: 352, height: 410)

        popover.contentViewController = hostingController
        popover.contentSize = NSSize(width: 352, height: 410)
        popover.behavior = .transient
        popover.animates = true
    }

    private func configureStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem = item
        item.isVisible = false

        guard let button = item.button else { return }
        button.target = self
        button.action = #selector(togglePopover(_:))
        button.imagePosition = .imageOnly
        button.imageScaling = .scaleProportionallyDown
        button.toolTip = "MemoryWatch · 点击查看系统内存压力"
        button.setAccessibilityLabel("MemoryWatch 内存监控")

        updateStatusItem(
            level: monitor.pressureLevel,
            snapshot: monitor.snapshot
        )

        // macOS 26 snapshots the button when publishing it to Control Center.
        // Publish only after image, title, color, target, and sizing are ready.
        item.isVisible = true
    }

    private func bindStatusItem() {
        monitor.$pressureLevel
            .combineLatest(monitor.$snapshot)
            .receive(on: RunLoop.main)
            .sink { [weak self] level, snapshot in
                self?.updateStatusItem(level: level, snapshot: snapshot)
            }
            .store(in: &cancellables)
    }

    private func updateStatusItem(
        level: MemoryPressureLevel,
        snapshot: MemorySnapshot
    ) {
        guard let button = statusItem?.button else { return }

        let symbolName = level == .critical
            ? "exclamationmark.triangle.fill"
            : "memorychip.fill"
        let image = NSImage(
            systemSymbolName: symbolName,
            accessibilityDescription: "内存压力：\(level.title)"
        )?.withSymbolConfiguration(
            .init(pointSize: 14, weight: .semibold)
        )
        image?.isTemplate = true

        button.image = image
        button.title = ""

        // Keep the item compact enough to fit beside a MacBook notch while
        // retaining an unmistakable pressure-state color.
        switch level {
        case .normal:
            button.contentTintColor = .systemGreen
        case .warning:
            button.contentTintColor = .systemOrange
        case .critical:
            button.contentTintColor = .systemRed
        }
        button.toolTip = "内存压力：\(level.title) · 已使用 \(snapshot.usedPercentage)%"
        button.setAccessibilityValue("内存压力 \(level.title)，已使用 \(snapshot.usedPercentage)%")
        NSApplication.shared.dockTile.badgeLabel = "\(snapshot.usedPercentage)%"
    }

    @objc
    private func togglePopover(_ sender: Any?) {
        if popover.isShown {
            popover.performClose(sender)
        } else {
            showPopover()
        }
    }

    private func showPopover() {
        guard let button = statusItem?.button else { return }

        monitor.refreshNow()
        notificationManager.refreshPermissionState()
        popover.show(
            relativeTo: button.bounds,
            of: button,
            preferredEdge: .minY
        )
        NSApplication.shared.activate(ignoringOtherApps: true)
    }
}
