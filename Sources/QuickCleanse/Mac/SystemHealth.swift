import Foundation

enum SystemHealth {
    static func read(home: URL) -> Health {
        Health(disk: disk(holding: home), memory: memory())
    }

    private static func disk(holding url: URL) -> DiskUse? {
        let keys: Set<URLResourceKey> = [.volumeLocalizedNameKey, .volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey]
        guard let values = try? url.resourceValues(forKeys: keys), let total = values.volumeTotalCapacity, let available = values.volumeAvailableCapacityForImportantUsage
        else { return nil }
        return DiskUse(name: values.volumeLocalizedName ?? "This Mac", total: Int64(total), available: available)
    }

    private static func memory() -> MemoryUse? {
        var pages = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride)
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }
        let result = withUnsafeMutablePointer(to: &pages) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { host_statistics64(host, HOST_VM_INFO64, $0, &count) }
        }
        guard result == KERN_SUCCESS else { return nil }
        let used = MemoryUse.used(
            internalPages: Int64(pages.internal_page_count), purgeable: Int64(pages.purgeable_count), wired: Int64(pages.wire_count),
            compressed: Int64(pages.compressor_page_count), pageSize: Int64(getpagesize())
        )
        let swap = value("vm.swapusage", xsw_usage()).map { Int64($0.xsu_used) } ?? 0
        let level = value("kern.memorystatus_vm_pressure_level", Int32(1)) ?? 1
        return MemoryUse(total: Int64(ProcessInfo.processInfo.physicalMemory), used: used, swap: swap, pressure: .init(level: level))
    }

    private static func value<Value: BitwiseCopyable>(_ name: String, _ start: Value) -> Value? {
        var value = start
        var size = MemoryLayout<Value>.size
        return sysctlbyname(name, &value, &size, nil, 0) == 0 ? value : nil
    }
}
