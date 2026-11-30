import UIKit
import CoreBluetooth

/// 极简验证 app：把 iPhone 变成一个 BLE peripheral，暴露一个可写 characteristic，
/// 接收手表 CIQ DataField 每秒 requestWrite 过来的 11 字节包并显示。
///
/// 用法见 ios/README.md。
final class VerifyViewController: UIViewController, CBPeripheralManagerDelegate {

    // —— 必须与手表端 manifest/monkeyc 里的常量一致 ——
    private let advName = "GARMIN-VERIFY"
    private let svcUUID = CBUUID(string: "7A1B0001-2C3D-4E5F-6A7B-8C9D0E1F2A3B")
    private let chrUUID = CBUUID(string: "7A1B0002-2C3D-4E5F-6A7B-8C9D0E1F2A3B")

    private var pm: CBPeripheralManager!
    private var chr: CBMutableCharacteristic!
    private let log = UITextView()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        log.frame = view.bounds.insetBy(dx: 12, dy: 60)
        log.isEditable = false
        log.backgroundColor = .black
        log.textColor = .green
        log.font = .monospacedSystemFont(ofSize: 15, weight: .regular)
        view.addSubview(log)

        pm = CBPeripheralManager(delegate: self, queue: nil)
    }

    // 蓝牙就绪后：加 service + characteristic，开始广播
    func peripheralManagerDidUpdateState(_ peripheral: CBPeripheralManager) {
        guard peripheral.state == .poweredOn else {
            write("蓝牙未就绪 state=\(peripheral.state.rawValue)")
            return
        }
        let service = CBMutableService(type: svcUUID, primary: true)
        chr = CBMutableCharacteristic(
            type: chrUUID,
            properties: [.write, .writeWithoutResponse],
            value: nil,
            permissions: [.writeable]
        )
        service.characteristics = [chr]
        peripheral.add(service)
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, didAdd service: CBService, error: Error?) {
        peripheral.startAdvertising([
            CBAdvertisementDataLocalNameKey: advName,          // 手表按此 local name 匹配
            CBAdvertisementDataServiceUUIDsKey: [svcUUID]
        ])
        write("广播中: \(advName)\n等待手表连接…")
    }

    // 手表 requestWrite 落这里
    func peripheralManager(_ peripheral: CBPeripheralManager, didReceiveWrite requests: [CBATTRequest]) {
        for req in requests {
            let b = [UInt8](req.value)
            if b.count >= 11 && b[0] == 0x52 {
                let hr = Int(b[1])
                let pace = (Int(b[2]) << 8) | Int(b[3])        // 秒/公里
                let cad = Int(b[4])                            // 步/分
                let dist = (Int(b[5]) << 16) | (Int(b[6]) << 8) | Int(b[7]) // 米
                let time = (Int(b[8]) << 16) | (Int(b[9]) << 8) | Int(b[10]) // 秒
                let pk = String(format: "%d:%02d", pace / 60, pace % 60)
                write("HR \(hr)  配速 \(pk)/km  步频 \(cad)  距离 \(String(format: "%.2f", Double(dist)/1000))km  时间 \(time)s")
            } else {
                write("收到 \(b.count) 字节: \(b.map { String(format: "%02x", $0) }.joined(separator: " "))")
            }
            peripheral.respond(to: req, withResult: .success)
        }
    }

    private func write(_ s: String) {
        log.text = s + "\n" + (log.text ?? "")
    }
}
