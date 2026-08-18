import Foundation
import Darwin

struct MemorySnapshot: Equatable {
    let totalBytes: UInt64
    let usedBytes: UInt64
    let availableBytes: UInt64
    let compressedBytes: UInt64
    let swapUsedBytes: UInt64
    let updatedAt: Date

    var usedFraction: Double {
        guard totalBytes > 0 else { return 0 }
        return min(max(Double(usedBytes) / Double(totalBytes), 0), 1)
    }

    var usedPercentage: Int {
        Int((usedFraction * 100).rounded())
    }

    static func capture() -> MemorySnapshot {
        let total = ProcessInfo.processInfo.physicalMemory
        var pageSize: vm_size_t = 0
        host_page_size(mach_host_self(), &pageSize)

        var statistics = vm_statistics64()
        var count = mach_msg_type_number_t(
            MemoryLayout<vm_statistics64_data_t>.size / MemoryLayout<integer_t>.size
        )

        let result = withUnsafeMutablePointer(to: &statistics) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { reboundPointer in
                host_statistics64(
                    mach_host_self(),
                    HOST_VM_INFO64,
                    reboundPointer,
                    &count
                )
            }
        }

        guard result == KERN_SUCCESS else {
            return MemorySnapshot(
                totalBytes: total,
                usedBytes: 0,
                availableBytes: total,
                compressedBytes: 0,
                swapUsedBytes: swapUsedBytes(),
                updatedAt: Date()
            )
        }

        let pageBytes = UInt64(pageSize)
        let free = UInt64(statistics.free_count + statistics.speculative_count) * pageBytes
        let inactive = UInt64(statistics.inactive_count) * pageBytes
        let available = min(total, free + inactive)
        let used = total >= available ? total - available : 0
        let compressed = UInt64(statistics.compressor_page_count) * pageBytes

        return MemorySnapshot(
            totalBytes: total,
            usedBytes: used,
            availableBytes: available,
            compressedBytes: compressed,
            swapUsedBytes: swapUsedBytes(),
            updatedAt: Date()
        )
    }

    private static func swapUsedBytes() -> UInt64 {
        var usage = xsw_usage()
        var size = MemoryLayout<xsw_usage>.size
        let result = sysctlbyname("vm.swapusage", &usage, &size, nil, 0)
        return result == 0 ? usage.xsu_used : 0
    }

    static func formattedBytes(_ bytes: UInt64) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(clamping: bytes), countStyle: .memory)
    }
}
