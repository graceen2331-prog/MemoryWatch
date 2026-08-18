import Combine
import Foundation
import UserNotifications

enum NotificationPermissionState: Equatable {
    case unknown
    case requesting
    case authorized
    case denied

    var title: String {
        switch self {
        case .unknown: "通知状态未知"
        case .requesting: "正在请求通知权限"
        case .authorized: "临界通知已开启"
        case .denied: "临界通知未开启"
        }
    }

    var symbol: String {
        switch self {
        case .unknown, .requesting: "bell.badge"
        case .authorized: "bell.badge.fill"
        case .denied: "bell.slash.fill"
        }
    }
}

final class NotificationManager: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    @Published private(set) var permissionState: NotificationPermissionState = .unknown

    private let center = UNUserNotificationCenter.current()
    private var hasStarted = false

    func start() {
        guard !hasStarted else { return }
        hasStarted = true
        center.delegate = self
        refreshPermissionState()
        requestAuthorization()
    }

    func requestAuthorization() {
        permissionState = .requesting
        center.requestAuthorization(options: [.alert, .sound]) { [weak self] granted, _ in
            DispatchQueue.main.async {
                self?.permissionState = granted ? .authorized : .denied
            }
        }
    }

    func refreshPermissionState() {
        center.getNotificationSettings { [weak self] settings in
            let state: NotificationPermissionState
            switch settings.authorizationStatus {
            case .authorized, .provisional, .ephemeral:
                state = .authorized
            case .denied:
                state = .denied
            case .notDetermined:
                state = .unknown
            @unknown default:
                state = .unknown
            }

            DispatchQueue.main.async {
                self?.permissionState = state
            }
        }
    }

    func sendCriticalNotification(snapshot: MemorySnapshot) {
        deliverNotification(
            identifier: "memory-critical-\(UUID().uuidString)",
            title: "内存压力已达到临界状态",
            body: "已使用 \(MemorySnapshot.formattedBytes(snapshot.usedBytes))，可用 \(MemorySnapshot.formattedBytes(snapshot.availableBytes))。建议尽快关闭占用内存较高的应用。"
        )
    }

    func sendTestNotification() {
        deliverNotification(
            identifier: "memory-test-\(UUID().uuidString)",
            title: "MemoryWatch 通知测试",
            body: "通知工作正常。当系统内存压力变为严重时，我会提醒你。"
        )
    }

    private func deliverNotification(identifier: String, title: String, body: String) {
        center.getNotificationSettings { [weak self] settings in
            guard let self else { return }

            if settings.authorizationStatus == .notDetermined {
                self.center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
                    DispatchQueue.main.async {
                        self.permissionState = granted ? .authorized : .denied
                    }
                    if granted {
                        self.addNotification(identifier: identifier, title: title, body: body)
                    }
                }
                return
            }

            guard settings.authorizationStatus == .authorized ||
                    settings.authorizationStatus == .provisional else {
                DispatchQueue.main.async {
                    self.permissionState = .denied
                }
                return
            }

            self.addNotification(identifier: identifier, title: title, body: body)
        }
    }

    private func addNotification(identifier: String, title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.threadIdentifier = "memory-pressure"

        center.add(
            UNNotificationRequest(identifier: identifier, content: content, trigger: nil)
        )
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }
}
