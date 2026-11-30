import Foundation
import CoreBluetooth

// MARK: - Config (must match watch-side constants)
let advName = "GARMIN-VERIFY"
let svcUUID = CBUUID(string: "7A1B0001-2C3D-4E5F-6A7B-8C9D0E1F2A3B")
let chrUUID = CBUUID(string: "7A1B0002-2C3D-4E5F-6A7B-8C9D0E1F2A3B")

// MARK: - Peripheral Delegate
class Peripheral: NSObject, CBPeripheralManagerDelegate {
    var pm: CBPeripheralManager!
    var chr: CBMutableCharacteristic!

    func start() {
        pm = CBPeripheralManager(delegate: self, queue: nil)
    }

    func peripheralManagerDidUpdateState(_ peripheral: CBPeripheralManager) {
        switch peripheral.state {
        case .poweredOn:
            log("✓ Bluetooth powered on")
            let service = CBMutableService(type: svcUUID, primary: true)
            chr = CBMutableCharacteristic(
                type: chrUUID,
                properties: [.write, .writeWithoutResponse],
                value: nil,
                permissions: [.writeable]
            )
            service.characteristics = [chr]
            peripheral.add(service)
        case .unauthorized:
            fatalError("✗ Bluetooth permission denied")
        case .unsupported:
            fatalError("✗ Bluetooth LE not supported")
        default:
            log("⏳ Bluetooth state: \(peripheral.state.rawValue)")
        }
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, didAdd service: CBService, error: Error?) {
        if let err = error {
            fatalError("✗ Failed to add service: \(err)")
        }
        log("✓ Service added")
        peripheral.startAdvertising([
            CBAdvertisementDataLocalNameKey: advName,
            CBAdvertisementDataServiceUUIDsKey: [svcUUID]
        ])
        log("📡 Advertising as '\(advName)', waiting for watch...")
    }

    func peripheralManagerDidStartAdvertising(_ peripheral: CBPeripheralManager, error: Error?) {
        if let err = error {
            fatalError("✗ Failed to advertise: \(err)")
        }
        log("✓ Advertising started")
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, didReceiveWrite requests: [CBATTRequest]) {
        for req in requests {
            guard let value = req.value else { continue }
            let b = [UInt8](value)
            if b.count >= 11 && b[0] == 0x52 {
                let hr = Int(b[1])
                let pace = (Int(b[2]) << 8) | Int(b[3])
                let cad = Int(b[4])
                let dist = (Int(b[5]) << 16) | (Int(b[6]) << 8) | Int(b[7])
                let time = (Int(b[8]) << 16) | Int(b[9]) << 8 | Int(b[10])

                let paceStr = pace > 0 ? String(format: "%d:%02d", pace / 60, pace % 60) : "--:--"
                let distKm = Double(dist) / 1000.0
                let timeStr = String(format: "%d:%02d:%02d", time / 3600, (time % 3600) / 60, time % 60)

                // Overwrite same line with \r for live feel
                log("\r  HR \(String(format: "%3d", hr))  Pace \(paceStr)/km  Cad \(String(format: "%3d", cad))  Dist \(String(format: "%6.2f", distKm))km  Time \(timeStr)")
            } else {
                log("  RAW(\(b.count)): \(b.map { String(format: "%02x", $0) }.joined(separator: " "))")
            }
            peripheral.respond(to: req, withResult: .success)
        }
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, didConnect central: CBCentral) {
        log("🔗 Watch connected: \(central.identifier)")
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, didDisconnect central: CBCentral, error: Error?) {
        log("⚠️  Watch disconnected: \(central.identifier)")
    }

    func peripheralManagerIsReady(toUpdateSubscribers peripheral: CBPeripheralManager) {
        log("📝 Ready to update subscribers")
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, central: CBCentral, didSubscribeTo characteristic: CBCharacteristic) {
        log("📥 Central subscribed to: \(characteristic.uuid)")
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, didReceiveRead request: CBATTRequest) {
        log("📖 Read request: \(request.characteristic.uuid)")
        peripheral.respond(to: request, withResult: .success)
    }
}

// MARK: - Main
setbuf(stdout, nil)  // disable buffering so output is immediate

// Also log to file (for `open` launched apps where stdout is invisible)
let logPath = "/tmp/runnerble_live.log"
FileManager.default.createFile(atPath: logPath, contents: nil)
let logFile = FileHandle(forWritingAtPath: logPath)!

func log(_ s: String) {
    print(s)
    logFile.write((s + "\n").data(using: .utf8)!)
}

log("=== Runner BLE Verify (macOS) ===")
log("Advertising '\(advName)' — start a Run activity on your watch")
log("Press Ctrl+C to quit\n")

let p = Peripheral()
p.start()

// Heartbeat timer to confirm RunLoop is alive
var tick = 0
Timer.scheduledTimer(withTimeInterval: 3.0, repeats: true) { _ in
    tick += 1
    log("⏰ heartbeat \(tick)")
}

RunLoop.main.run()
