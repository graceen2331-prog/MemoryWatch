import Combine
import Darwin
import Foundation

final class MemoryPressureMonitor: ObservableObject {
    @Published private(set) var pressureLevel: MemoryPressureLevel
    @Published private(set) var snapshot: MemorySnapshot

    private let notificationManager: NotificationManager
    private let eventQueue = DispatchQueue(label: "com.zhishi.MemoryWatch.pressure", qos: .utility)
    private let pressureSource: DispatchSourceMemoryPressure
    private let refreshTimer: DispatchSourceTimer

    init(notificationManager: NotificationManager) {
        self.notificationManager = notificationManager
        self.pressureLevel = Self.readCurrentPressureLevel()
        self.snapshot = MemorySnapshot.capture()
        self.pressureSource = DispatchSource.makeMemoryPressureSource(
            eventMask: [.normal, .warning, .critical],
            queue: eventQueue
        )
        self.refreshTimer = DispatchSource.makeTimerSource(queue: eventQueue)

        configurePressureSource()
        configureRefreshTimer()

        if pressureLevel == .critical {
            notificationManager.sendCriticalNotification(snapshot: snapshot)
        }
    }

    deinit {
        pressureSource.cancel()
        refreshTimer.cancel()
    }

    func refreshNow() {
        let latestSnapshot = MemorySnapshot.capture()
        let latestLevel = Self.readCurrentPressureLevel()
        apply(level: latestLevel, snapshot: latestSnapshot)
    }

    private func configurePressureSource() {
        pressureSource.setEventHandler { [weak self] in
            guard let self else { return }
            let data = self.pressureSource.data
            let level: MemoryPressureLevel

            if data.contains(.critical) {
                level = .critical
            } else if data.contains(.warning) {
                level = .warning
            } else {
                level = .normal
            }

            let latestSnapshot = MemorySnapshot.capture()
            DispatchQueue.main.async { [weak self] in
                self?.apply(level: level, snapshot: latestSnapshot)
            }
        }
        pressureSource.resume()
    }

    private func configureRefreshTimer() {
        refreshTimer.schedule(deadline: .now() + 2, repeating: 3, leeway: .milliseconds(300))
        refreshTimer.setEventHandler { [weak self] in
            guard let self else { return }
            let latestSnapshot = MemorySnapshot.capture()
            let latestLevel = Self.readCurrentPressureLevel()
            DispatchQueue.main.async { [weak self] in
                self?.apply(level: latestLevel, snapshot: latestSnapshot)
            }
        }
        refreshTimer.resume()
    }

    private func apply(level: MemoryPressureLevel, snapshot: MemorySnapshot) {
        let previousLevel = pressureLevel
        pressureLevel = level
        self.snapshot = snapshot

        if level == .critical, previousLevel != .critical {
            notificationManager.sendCriticalNotification(snapshot: snapshot)
        }
    }

    private static func readCurrentPressureLevel() -> MemoryPressureLevel {
        var rawValue: Int32 = 1
        var size = MemoryLayout<Int32>.size
        let result = sysctlbyname(
            "kern.memorystatus_vm_pressure_level",
            &rawValue,
            &size,
            nil,
            0
        )
        return result == 0 ? .fromKernelValue(rawValue) : .normal
    }
}
