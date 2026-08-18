# MemoryWatch

一个纯 Swift / SwiftUI 实现的 macOS 菜单栏内存压力监控工具。

## 功能

- 使用 `DispatchSourceMemoryPressure` 持续监听系统内存压力变化。
- 使用 `kern.memorystatus_vm_pressure_level` 获取启动时与定时刷新的真实状态。
- 压力从正常/偏高进入严重时，通过 `UserNotifications` 发送系统通知。
- 展示物理内存使用率、压缩内存与交换空间。
- 使用 AppKit `NSStatusItem` 强持有菜单栏入口，进程运行期间始终常驻，并持续显示内存使用率。
- 每次启动会自动展开一次状态面板，重复打开 App 时也会重新显示面板。
- 菜单栏使用适配刘海屏的紧凑彩色芯片：正常绿色、警告橙色、严重红色；使用率在点击后的面板中显示。
- 保留 Dock 图标作为刘海屏菜单栏溢出时的可靠入口，并在徽标中实时显示内存使用率。
- 点击 Dock 图标或重复打开 App，都会重新展开监控面板。

## 构建

用 Xcode 打开 `MemoryWatch.xcodeproj`，选择 **My Mac** 后运行即可。最低系统版本为 macOS 13。

首次运行会请求通知权限。若曾拒绝，可在菜单面板中点击“设置”前往系统通知设置。

## 开源许可

本项目基于 [MIT License](LICENSE) 开源。
