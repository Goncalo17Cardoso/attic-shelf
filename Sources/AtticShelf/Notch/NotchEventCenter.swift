import AppKit
import AtticShelfCore
import IOBluetooth

/// Watches the Mac for things worth a notice in the closed island and feeds the queue.
@MainActor
final class NotchEventCenter: NSObject {
    private let services: AppServices
    private let model: NotchModel
    private var queue = NotchActivityQueue()
    private var timer: Timer?

    private var lastBattery: BatteryState?
    private var lastUsage: ClaudeUsage?
    private var lastClipboardID: UUID?
    private var lastCleanup: CleanupResult?
    private var bluetoothNotification: IOBluetoothUserNotification?

    init(services: AppServices, model: NotchModel) {
        self.services = services
        self.model = model
    }

    func start() {
        guard timer == nil else { return }
        lastBattery = services.battery.state
        lastUsage = services.claude.lastUsage
        lastClipboardID = services.clipboard.history.items.first?.id
        lastCleanup = services.cleanup.lastResult
        let timer = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        bluetoothNotification = IOBluetoothDevice.register(forConnectNotifications: self, selector: #selector(deviceConnected(_:device:)))
    }

    func post(_ activity: NotchActivity) {
        queue.enqueue(activity, at: Date())
        tick()
    }

    private func tick() {
        detectChanges()
        let current = queue.current(at: Date())
        if current != model.activity { model.activity = current }
    }

    private func detectChanges() {
        if let battery = services.battery.state, battery != lastBattery {
            if let activity = NotchEvents.battery(from: lastBattery, to: battery) { queue.enqueue(activity, at: Date()) }
            lastBattery = battery
        }
        if let usage = services.claude.lastUsage, usage != lastUsage {
            if let activity = NotchEvents.claude(from: lastUsage, to: usage) { queue.enqueue(activity, at: Date()) }
            lastUsage = usage
        }
        let clipboardID = services.clipboard.history.items.first?.id
        if clipboardID != lastClipboardID {
            if clipboardID != nil {
                queue.enqueue(NotchActivity(symbol: "doc.on.clipboard", title: "Copied", duration: 1.6), at: Date())
            }
            lastClipboardID = clipboardID
        }
        if let result = services.cleanup.lastResult, result != lastCleanup {
            queue.enqueue(NotchActivity(symbol: "trash", title: "Moved to Trash", detail: Formatters.bytes(result.movedSize)), at: Date())
            lastCleanup = result
        }
    }

    @objc private func deviceConnected(_ notification: IOBluetoothUserNotification, device: IOBluetoothDevice) {
        let name = device.name ?? "Bluetooth device"
        MainActor.assumeIsolated {
            post(NotchActivity(symbol: "headphones", title: name, detail: "Connected"))
        }
    }
}
