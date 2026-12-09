import Foundation

enum JIT {
    // Приложение под отладчиком (StikDebug) = JIT доступен
    static var debuggerAttached: Bool {
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        let r = sysctl(&mib, 4, &info, &size, nil, 0)
        return r == 0 && (info.kp_proc.p_flag & 0x800) != 0
    }
}
