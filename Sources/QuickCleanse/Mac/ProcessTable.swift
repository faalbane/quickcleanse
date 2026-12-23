import Darwin
import Foundation

/// The programs that are running, as far as macOS shows them without a password.
enum ProcessTable {
    static func usage() -> [ProcessUsage] {
        pids().compactMap { pid in
            guard let path = path(of: pid), let bytes = footprint(of: pid) else { return nil }
            return ProcessUsage(path: path, bytes: bytes)
        }
    }

    static func programs() -> [RunningProgram] {
        pids().compactMap { pid in path(of: pid).map { RunningProgram(id: pid, path: $0) } }
    }

    static func isRunning(_ program: String) -> Bool {
        programs().contains { $0.path.hasSuffix("/\(program)") }
    }

    /// Ends a program that is not an app the way macOS does at log out. A number can go to another program
    /// in the meantime, so the path has to be the same.
    static func quit(_ program: RunningProgram) {
        if path(of: program.id) == program.path { kill(program.id, SIGTERM) }
    }

    private static func pids() -> [pid_t] {
        // New ones can start between the two calls.
        var pids = [pid_t](repeating: 0, count: Int(proc_listallpids(nil, 0)) + 64)
        let count = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.stride))
        return pids.prefix(Int(max(0, count))).filter { $0 > 0 }
    }

    private static func path(of pid: pid_t) -> String? {
        var buffer = [UInt8](repeating: 0, count: 4 * Int(MAXPATHLEN))
        let length = proc_pidpath(pid, &buffer, UInt32(buffer.count))
        return length > 0 ? String(decoding: buffer.prefix(Int(length)), as: UTF8.self) : nil
    }

    /// The number Activity Monitor shows as Memory. Nil for programs of other people and of macOS itself.
    private static func footprint(of pid: pid_t) -> Int64? {
        var info = rusage_info_v4()
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(pid, RUSAGE_INFO_V4, $0) }
        }
        return result == 0 ? Int64(info.ri_phys_footprint) : nil
    }
}
