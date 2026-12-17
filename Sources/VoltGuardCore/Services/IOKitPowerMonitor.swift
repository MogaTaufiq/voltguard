import Foundation
import IOKit.ps

public final class IOKitPowerMonitor: PowerMonitoring {
    public private(set) var currentStatus: PowerStatus
    public var onPowerStatusChange: (@Sendable (PowerStatus) -> Void)?

    private var runLoopSource: CFRunLoopSource?
    private var isMonitoring = false

    public init() {
        self.currentStatus = Self.readPowerStatus()
    }

    deinit {
        stopMonitoring()
    }

    public func startMonitoring() {
        guard !isMonitoring else { return }
        isMonitoring = true

        refreshStatus(notifyIfUnchanged: false)

        let context = Unmanaged.passUnretained(self).toOpaque()
        let callback: IOPowerSourceCallbackType = { context in
            guard let context else { return }
            let monitor = Unmanaged<IOKitPowerMonitor>.fromOpaque(context).takeUnretainedValue()
            monitor.handlePowerNotification()
        }

        if let source = IOPSNotificationCreateRunLoopSource(callback, context)?.takeRetainedValue() {
            runLoopSource = source
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .defaultMode)
        }
    }

    public func stopMonitoring() {
        guard isMonitoring else { return }
        isMonitoring = false

        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .defaultMode)
            runLoopSource = nil
        }
    }

    private func handlePowerNotification() {
        refreshStatus(notifyIfUnchanged: false)
    }

    public func refreshStatus(notifyIfUnchanged: Bool = false) {
        let updated = Self.readPowerStatus()
        let changed = updated != currentStatus
        currentStatus = updated

        if changed || notifyIfUnchanged {
            let handler = onPowerStatusChange
            if Thread.isMainThread {
                handler?(updated)
            } else {
                DispatchQueue.main.async {
                    handler?(updated)
                }
            }
        }
    }

    public static func readPowerStatus() -> PowerStatus {
        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef]
        else {
            return PowerStatus(source: .unknown, hasBattery: false)
        }

        let adapterWatts = readAdapterWatts()

        if sources.isEmpty {
            // Desktop Macs without an internal battery are always on AC power.
            return PowerStatus(
                source: .acPower,
                batteryLevel: nil,
                isCharging: false,
                adapterWatts: adapterWatts,
                hasBattery: false
            )
        }

        var detectedSource: PowerSource = .unknown
        var detectedLevel: Int?
        var isCharging = false
        var hasBattery = false

        for ps in sources {
            guard let description = IOPSGetPowerSourceDescription(snapshot, ps)?.takeUnretainedValue() as? [String: Any] else {
                continue
            }

            if let type = description[kIOPSTypeKey as String] as? String,
               type == kIOPSInternalBatteryType as String {
                hasBattery = true
            }

            if let state = description[kIOPSPowerSourceStateKey as String] as? String {
                if state == kIOPSACPowerValue as String {
                    detectedSource = .acPower
                } else if state == kIOPSBatteryPowerValue as String {
                    detectedSource = .battery
                }
            }

            if let current = description[kIOPSCurrentCapacityKey as String] as? Int,
               let maxCapacity = description[kIOPSMaxCapacityKey as String] as? Int,
               maxCapacity > 0 {
                let pct = Int((Double(current) / Double(maxCapacity) * 100.0).rounded())
                detectedLevel = Swift.max(0, Swift.min(100, pct))
            }

            if let charging = description[kIOPSIsChargingKey as String] as? Bool {
                isCharging = charging
            }
        }

        if detectedSource == .unknown {
            if let providingSource = IOPSGetProvidingPowerSourceType(snapshot)?.takeRetainedValue() as String? {
                if providingSource == kIOPSACPowerValue as String {
                    detectedSource = .acPower
                } else if providingSource == kIOPSBatteryPowerValue as String {
                    detectedSource = .battery
                }
            }
        }

        return PowerStatus(
            source: detectedSource,
            batteryLevel: detectedLevel,
            isCharging: isCharging,
            adapterWatts: detectedSource == .acPower ? adapterWatts : nil,
            hasBattery: hasBattery
        )
    }

    private static func readAdapterWatts() -> Int? {
        guard let details = IOPSCopyExternalPowerAdapterDetails()?.takeRetainedValue() as? [String: Any] else {
            return nil
        }
        return details[kIOPSPowerAdapterWattsKey as String] as? Int
    }
}
