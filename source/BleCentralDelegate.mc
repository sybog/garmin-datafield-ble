import Toybox.BluetoothLowEnergy;
import Toybox.Lang;
import Toybox.System;

// ---------------------------------------------------------------------------
// BLE central 委托：扫描 -> 匹配 -> pairDevice -> 连上后发现 characteristic
// ---------------------------------------------------------------------------
class BleCentralDelegate extends BluetoothLowEnergy.BleDelegate {

    private var _device as BluetoothLowEnergy.Device? = null;
    private var _chr as BluetoothLowEnergy.Characteristic? = null;
    private var _connected as Boolean = false;
    private var _diagCount as Number = 0;
    private var _scanStartTime as Number = 0;   // 上次启动扫描的时间戳(ms)

    function initialize() {
        BluetoothLowEnergy.BleDelegate.initialize();
        // 注册 profile：告诉 BLE 栈监听我们的 service/characteristic，连接后自动发现
        var profile = {
            :uuid => BluetoothLowEnergy.stringToUuid(BleProtocol.NUS_SVC_UUID),
            :characteristics => [{
                :uuid => BluetoothLowEnergy.stringToUuid(BleProtocol.NUS_RX_UUID),
                :descriptors => [] as Array<BluetoothLowEnergy.Uuid>
            }]
        };
        BluetoothLowEnergy.registerProfile(profile);
    }

    function startScan() as Void {
        BluetoothLowEnergy.setScanState(BluetoothLowEnergy.SCAN_STATE_SCANNING);
        _scanStartTime = System.getTimer();
    }

    //! 手表到手机的链路是否已建立
    function isConnected() as Boolean {
        return _connected;
    }

    //! 取消配对并忘记链路，由 AppBase.onStop() 调用
    function close() as Void {
        if (_device != null) {
            BluetoothLowEnergy.unpairDevice(_device);
            _device = null;
        }
        _connected = false;
        _chr = null;
    }

    //! 由 compute() 每秒调用，检查是否需要重启扫描
    function checkRescan() as Void {
        if (_connected) { return; }
        var now = System.getTimer();
        if (now - _scanStartTime > BleProtocol.BLE_SCAN_RETRY_MS) {
            System.println("ble: rescan");
            startScan();
        }
    }

    function onScanResults(scanResults as BluetoothLowEnergy.Iterator) as Void {
        while (true) {
            var item = scanResults.next();
            if (!(item instanceof BluetoothLowEnergy.ScanResult)) { break; }
            // The iterator yields Lang.Object and the checker will not narrow it,
            // so cast once the runtime check has passed.
            var sr = item as BluetoothLowEnergy.ScanResult;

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
                _device = BluetoothLowEnergy.pairDevice(sr);   // 触发连接
                return;
            }
        }
    }

    //! 广播里携带目标 Service UUID 即匹配
    private function matchesService(sr as BluetoothLowEnergy.ScanResult) as Boolean {
        // getServiceUuids() yields an empty iterator, never null, when no
        // service UUIDs were advertised.
        var uuidIter = sr.getServiceUuids();
        var target = BluetoothLowEnergy.stringToUuid(BleProtocol.NUS_SVC_UUID);
        while (true) {
            var u = uuidIter.next();
            if (u == null) { break; }
            if (u.equals(target)) { return true; }
        }
        return false;
    }

    function onScanStateChange(scanState as BluetoothLowEnergy.ScanState, status as BluetoothLowEnergy.Status) as Void {
        // 诊断用
    }

    function onConnectedStateChanged(device as BluetoothLowEnergy.Device, state as BluetoothLowEnergy.ConnectionState) as Void {
        if (state == BluetoothLowEnergy.CONNECTION_STATE_CONNECTED) {
            _connected = true;
            System.println("ble: connected");
            discover(device);
        } else {
            _connected = false;
            _chr = null;
            System.println("ble: disconnected");
        }
    }

    private function discover(device as BluetoothLowEnergy.Device) as Void {
        try {
            var svc = device.getService(BluetoothLowEnergy.stringToUuid(BleProtocol.NUS_SVC_UUID));
            if (svc != null) {
                _chr = svc.getCharacteristic(BluetoothLowEnergy.stringToUuid(BleProtocol.NUS_RX_UUID));
                System.println("ble: char found=" + (_chr != null));
            } else {
                System.println("ble: service not found");
            }
        } catch (ex instanceof BluetoothLowEnergy.InvalidRequestException) {
            // Leave _chr null so retryDiscover() tries again on the next compute().
            _chr = null;
            System.println("ble: discover failed: " + ex);
        }
    }

    //! 重试服务发现（由 compute 调用，处理异步发现延迟）
    function retryDiscover() as Void {
        if (!_connected || _chr != null || _device == null) { return; }
        discover(_device);
    }

    // 把 payload 写到 iOS 的 characteristic（≤20 字节）
    function writePacket(bytes as ByteArray) as Void {
        if (_connected && _chr != null) {
            try {
                _chr.requestWrite(bytes, { :writeType => BluetoothLowEnergy.WRITE_TYPE_DEFAULT });
            } catch (ex instanceof BluetoothLowEnergy.InvalidRequestException) {
                // The characteristic handle went stale; dropping it makes
                // retryDiscover() fetch a fresh one on the next compute().
                _chr = null;
                System.println("ble: write failed: " + ex);
            }
        }
    }

    function onCharacteristicWrite(characteristic as BluetoothLowEnergy.Characteristic, status as BluetoothLowEnergy.Status) as Void {
        // 可选：确认写成功
    }
}
