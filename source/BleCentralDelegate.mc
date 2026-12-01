import Toybox.BluetoothLowEnergy;
import Toybox.Lang;
import Toybox.System;

// ---------------------------------------------------------------------------
// BLE central 委托：扫描 -> 匹配 -> pairDevice -> 连上后发现 characteristic
// ---------------------------------------------------------------------------
class BleCentralDelegate extends BluetoothLowEnergy.BleDelegate {

    public var device = null;   // BluetoothLowEnergy.Device or Null
    public var chr = null;      // BluetoothLowEnergy.Characteristic or Null
    public var connected = false;
    private var _diagCount = 0;
    private var _scanStartTime = 0;   // 上次启动扫描的时间戳(ms)

    function initialize() {
        BluetoothLowEnergy.BleDelegate.initialize();
        // 注册 profile：告诉 BLE 栈监听我们的 service/characteristic，连接后自动发现
        var profile = {
            :uuid => BluetoothLowEnergy.stringToUuid(BleProtocol.SVC_UUID),
            :characteristics => [{
                :uuid => BluetoothLowEnergy.stringToUuid(BleProtocol.CHR_UUID),
                :descriptors => []
            }]
        };
        BluetoothLowEnergy.registerProfile(profile);
    }

    function startScan() {
        BluetoothLowEnergy.setScanState(BluetoothLowEnergy.SCAN_STATE_SCANNING);
        _scanStartTime = System.getTimer();
    }

    //! 由 compute() 每秒调用，检查是否需要重启扫描
    function checkRescan() {
        if (connected) { return; }
        var now = System.getTimer();
        if (now - _scanStartTime > BleProtocol.SCAN_RETRY_MS) {
            System.println("ble: rescan");
            startScan();
        }
    }

    function onScanResults(results) {
        while (true) {
            var r = results.next();
            if (r == null) { break; }
            var sr = r as BluetoothLowEnergy.ScanResult;

            // 诊断：打印前几个扫描结果
            if (_diagCount < 5) {
                _diagCount += 1;
                var dname = sr.getDeviceName();
                var rssi = sr.getRssi();
                System.println("ble: scan#" + _diagCount.toNumber() + " name=" + dname + " rssi=" + rssi);
            }

            // 标准发现姿势：按广播里的 Service UUID 过滤（设备名不参与寻址）
            if (matchesService(sr)) {
                BluetoothLowEnergy.setScanState(BluetoothLowEnergy.SCAN_STATE_OFF);
                System.println("ble: match by service uuid, pairing");
                device = BluetoothLowEnergy.pairDevice(sr);   // 触发连接
                return;
            }
        }
    }

    //! 广播里携带目标 Service UUID 即匹配
    private function matchesService(sr) {
        var uuidIter = sr.getServiceUuids();
        if (uuidIter == null) { return false; }
        var target = BluetoothLowEnergy.stringToUuid(BleProtocol.SVC_UUID);
        while (true) {
            var u = uuidIter.next();
            if (u == null) { break; }
            if (u.equals(target)) { return true; }
        }
        return false;
    }

    function onScanStateChange(state, status) {
        // 诊断用
    }

    function onConnectedStateChanged(dev, state) {
        if (state == BluetoothLowEnergy.CONNECTION_STATE_CONNECTED) {
            connected = true;
            System.println("ble: connected");
            discover(dev);
        } else {
            connected = false;
            chr = null;
            System.println("ble: disconnected");
        }
    }

    private function discover(dev) {
        try {
            var svc = dev.getService(BluetoothLowEnergy.stringToUuid(BleProtocol.SVC_UUID));
            if (svc != null) {
                chr = svc.getCharacteristic(BluetoothLowEnergy.stringToUuid(BleProtocol.CHR_UUID));
                System.println("ble: char found=" + (chr != null));
            } else {
                System.println("ble: service not found");
            }
        } catch (ex instanceof Lang.InvalidValueException) {
            // Leave chr null so retryDiscover() tries again on the next compute().
            chr = null;
            System.println("ble: discover failed: " + ex);
        }
    }

    //! 重试服务发现（由 compute 调用，处理异步发现延迟）
    function retryDiscover() {
        if (!connected || chr != null || device == null) { return; }
        discover(device);
    }

    // 把 payload 写到 iOS 的 characteristic（≤20 字节）
    function writePacket(bytes) {
        if (connected && chr != null) {
            try {
                chr.requestWrite(bytes, { :writeType => BluetoothLowEnergy.WRITE_TYPE_DEFAULT });
            } catch (ex instanceof Lang.InvalidValueException) {
                // The characteristic handle went stale; dropping it makes
                // retryDiscover() fetch a fresh one on the next compute().
                chr = null;
                System.println("ble: write failed: " + ex);
            }
        }
    }

    function onCharacteristicWrite(characteristic, status) {
        // 可选：确认写成功
    }
}
