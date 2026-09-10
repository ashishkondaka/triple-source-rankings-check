import Foundation
import IOKit
import IOKit.pwr_mgt

enum LidEvent {
    case opened
    case closed
}

/// Watches the clamshell (lid) state via `IOPMrootDomain`.
///
/// Rather than decoding the power-management message subtype — those constants
/// are C macros and are not imported into Swift — this subscribes to general
/// interest on the root domain and re-reads `AppleClamshellState` whenever
/// anything happens. That keeps the logic honest on machines where the message
/// numbering differs.
final class LidMonitor {
    private var rootDomain: io_service_t = 0
    private var notificationPort: IONotificationPortRef?
    private var interestNotifier: io_object_t = 0
    private var lastClosed: Bool?
    private let handler: (LidEvent) -> Void

    /// `nil` when the machine does not publish a clamshell state (desktops, and
    /// some models where the key is absent).
    var isLidOpen: Bool? {
        LidMonitor.readClamshellClosed().map { !$0 }
    }

    var reportsClamshellState: Bool {
        LidMonitor.readClamshellClosed() != nil
    }

    init(handler: @escaping (LidEvent) -> Void) {
        self.handler = handler
        self.lastClosed = LidMonitor.readClamshellClosed()
        start()
    }

    deinit {
        if interestNotifier != 0 { IOObjectRelease(interestNotifier) }
        if rootDomain != 0 { IOObjectRelease(rootDomain) }
        if let notificationPort { IONotificationPortDestroy(notificationPort) }
    }

    private func start() {
        rootDomain = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
        guard rootDomain != 0 else {
            NSLog("MacFold: IOPMrootDomain unavailable; falling back to wake notifications only")
            return
        }
        guard let port = IONotificationPortCreate(kIOMainPortDefault) else { return }
        notificationPort = port
        IONotificationPortSetDispatchQueue(port, DispatchQueue.main)

        let context = Unmanaged.passUnretained(self).toOpaque()
        let callback: IOServiceInterestCallback = { context, _, _, _ in
            guard let context else { return }
            Unmanaged<LidMonitor>.fromOpaque(context).takeUnretainedValue().refresh()
        }
        let result = IOServiceAddInterestNotification(
            port, rootDomain, kIOGeneralInterest, callback, context, &interestNotifier
        )
        if result != KERN_SUCCESS {
            NSLog("MacFold: IOServiceAddInterestNotification failed (\(result))")
        }
    }

    /// Re-reads the clamshell state and emits an event only on an actual edge.
    func refresh() {
        guard let closed = LidMonitor.readClamshellClosed() else { return }
        guard closed != lastClosed else { return }
        lastClosed = closed
        handler(closed ? .closed : .opened)
    }

    /// The property can lag the wake notification by a beat, so callers poll a
    /// few times after a wake instead of trusting a single read.
    func refreshRepeatedly(delays: [TimeInterval] = [0.2, 0.6, 1.2, 2.0]) {
        for delay in delays {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                self?.refresh()
            }
        }
    }

    static func readClamshellClosed() -> Bool? {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        guard let property = IORegistryEntryCreateCFProperty(
            service, "AppleClamshellState" as CFString, kCFAllocatorDefault, 0
        )?.takeRetainedValue() else { return nil }
        if let value = property as? Bool { return value }
        if let number = property as? NSNumber { return number.boolValue }
        return nil
    }
}
