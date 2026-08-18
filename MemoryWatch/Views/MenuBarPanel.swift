import AppKit
import SwiftUI

struct MenuBarPanel: View {
    @ObservedObject var monitor: MemoryPressureMonitor
    @ObservedObject var notificationManager: NotificationManager

    var body: some View {
        VStack(spacing: 0) {
            header

            Divider()
                .opacity(0.45)

            VStack(spacing: 16) {
                pressureSection
                memorySection
                notificationSection
                footer
            }
            .padding(18)
        }
        .frame(width: 352)
        .background(.ultraThinMaterial)
        .onAppear {
            monitor.refreshNow()
            notificationManager.refreshPermissionState()
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(Color.primary.opacity(0.07))
                Image(systemName: "memorychip.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(monitor.pressureLevel.color)
            }
            .frame(width: 42, height: 42)

            VStack(alignment: .leading, spacing: 2) {
                Text("MemoryWatch")
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                Text("系统内存压力监控")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Circle()
                .fill(monitor.pressureLevel.color)
                .frame(width: 8, height: 8)
                .shadow(color: monitor.pressureLevel.color.opacity(0.7), radius: 4)

            Text(monitor.pressureLevel.title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(monitor.pressureLevel.color)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 15)
    }

    private var pressureSection: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack {
                Text("MEMORY PRESSURE")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .tracking(1.15)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(monitor.snapshot.updatedAt.formatted(date: .omitted, time: .standard))
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.tertiary)
            }

            HStack(spacing: 5) {
                pressureSegment(level: .normal)
                pressureSegment(level: .warning)
                pressureSegment(level: .critical)
            }
            .frame(height: 8)

            Text(monitor.pressureLevel.subtitle)
                .font(.system(size: 12.5))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func pressureSegment(level: MemoryPressureLevel) -> some View {
        RoundedRectangle(cornerRadius: 4, style: .continuous)
            .fill(
                level.rawValue <= monitor.pressureLevel.rawValue
                    ? level.color
                    : Color.primary.opacity(0.08)
            )
            .animation(.easeInOut(duration: 0.25), value: monitor.pressureLevel)
    }

    private var memorySection: some View {
        HStack(spacing: 16) {
            MemoryRing(
                fraction: monitor.snapshot.usedFraction,
                percentage: monitor.snapshot.usedPercentage,
                tint: monitor.pressureLevel.color
            )

            VStack(spacing: 9) {
                MetricRow(
                    label: "已使用",
                    value: "\(MemorySnapshot.formattedBytes(monitor.snapshot.usedBytes)) / \(MemorySnapshot.formattedBytes(monitor.snapshot.totalBytes))",
                    color: monitor.pressureLevel.color
                )
                MetricRow(
                    label: "已压缩",
                    value: MemorySnapshot.formattedBytes(monitor.snapshot.compressedBytes),
                    color: Color(red: 0.42, green: 0.53, blue: 0.96)
                )
                MetricRow(
                    label: "交换空间",
                    value: MemorySnapshot.formattedBytes(monitor.snapshot.swapUsedBytes),
                    color: Color(red: 0.66, green: 0.48, blue: 0.91)
                )
            }
        }
        .padding(14)
        .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.065))
        }
    }

    private var notificationSection: some View {
        HStack(spacing: 10) {
            Image(systemName: notificationManager.permissionState.symbol)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(notificationManager.permissionState == .authorized ? Color.green : Color.secondary)
                .frame(width: 20)

            Text(notificationManager.permissionState.title)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)

            Spacer()

            notificationAction
        }
        .padding(.horizontal, 2)
    }

    @ViewBuilder
    private var notificationAction: some View {
        switch notificationManager.permissionState {
        case .authorized:
            Button("测试") {
                notificationManager.sendTestNotification()
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        case .denied:
            Button("设置") {
                openNotificationSettings()
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        case .unknown:
            Button("开启") {
                notificationManager.requestAuthorization()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
        case .requesting:
            ProgressView()
                .controlSize(.small)
                .frame(width: 44)
        }
    }

    private var footer: some View {
        HStack {
            Button {
                monitor.refreshNow()
            } label: {
                Label("刷新", systemImage: "arrow.clockwise")
            }
            .buttonStyle(.plain)
            .font(.system(size: 11.5))
            .foregroundStyle(.secondary)

            Spacer()

            Button("退出 MemoryWatch") {
                NSApplication.shared.terminate(nil)
            }
            .buttonStyle(.plain)
            .font(.system(size: 11.5))
            .foregroundStyle(.secondary)
        }
    }

    private func openNotificationSettings() {
        guard let url = URL(
            string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension"
        ) else { return }
        NSWorkspace.shared.open(url)
    }
}

private struct MemoryRing: View {
    let fraction: Double
    let percentage: Int
    let tint: Color

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.primary.opacity(0.08), lineWidth: 8)
            Circle()
                .trim(from: 0, to: fraction)
                .stroke(
                    tint,
                    style: StrokeStyle(lineWidth: 8, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.easeInOut(duration: 0.35), value: fraction)

            VStack(spacing: -1) {
                Text("\(percentage)")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .monospacedDigit()
                Text("%")
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: 78, height: 78)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("物理内存使用率 \(percentage)%")
    }
}

private struct MetricRow: View {
    let label: String
    let value: String
    let color: Color

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(color)
                .frame(width: 6, height: 6)

            Text(label)
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)

            Spacer(minLength: 8)

            Text(value)
                .font(.system(size: 11.5, weight: .medium, design: .rounded))
                .monospacedDigit()
        }
    }
}
