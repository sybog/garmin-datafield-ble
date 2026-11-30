import UIKit
import CoreBluetooth

/// 极简验证 app：把 iPhone 变成一个 BLE peripheral，暴露一个可写 characteristic，
/// 接收手表 CIQ DataField 每秒 requestWrite 过来的 "RUN1" 帧（14 字节）并显示。
///
/// 用法见 ios/README.md。
final class VerifyViewController: UIViewController, CBPeripheralManagerDelegate {

    // —— 与手表端一致：事实标准 Nordic UART Service (NUS) ——
    // 手表按广播里的 Service UUID 发现本机，advName 仅供人眼识别
    private let advName = "GARMIN-VERIFY"
    private let svcUUID = CBUUID(string: "6E400001-B5A3-F393-E0A9-E50E24DCCA9E") // NUS Service
    private let chrUUID = CBUUID(string: "6E400002-B5A3-F393-E0A9-E50E24DCCA9E") // NUS RX (central 写)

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
            CBAdvertisementDataLocalNameKey: advName,          // 仅供人眼识别；手表按 Service UUID 匹配
            CBAdvertisementDataServiceUUIDsKey: [svcUUID]
        ])
        write("广播中: \(advName)\n等待手表连接…")
    }

    // 手表 requestWrite 落这里
    func peripheralManager(_ peripheral: CBPeripheralManager, didReceiveWrite requests: [CBATTRequest]) {
        for req in requests {
            let b = [UInt8](req.value)
            // magic "RUN1" = 52 55 4E 31；版本焊在末位，不认即整帧丢弃
            if b.count >= 14, b[0] == 0x52, b[1] == 0x55, b[2] == 0x4E, b[3] == 0x31 {
                let hr = Int(b[4])
                let pace = (Int(b[5]) << 8) | Int(b[6])        // 秒/公里
                let cad = Int(b[7])                            // 步/分
                let dist = (Int(b[8]) << 16) | (Int(b[9]) << 8) | Int(b[10]) // 米
                let time = (Int(b[11]) << 16) | (Int(b[12]) << 8) | Int(b[13]) // 秒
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
