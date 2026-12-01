import Toybox.Activity;
import Toybox.Application;
import Toybox.BluetoothLowEnergy;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.WatchUi;

// —— 与 iOS 端一致：采用事实标准 Nordic UART Service (NUS) ——
// Service 6E400001-…  RX(central 写) 6E400002-…  TX(notify) 6E400003-…
const SVC_UUID = "6e400001-b5a3-f393-e0a9-e50e24dcca9e"; // NUS Service
const CHR_UUID = "6e400002-b5a3-f393-e0a9-e50e24dcca9e"; // NUS RX (central 写)

// 载荷帧 Magic：ASCII "RUN1" = 52 55 4E 31
//   · 十六进制 / nRF Connect 里直接读出 "RUN1"，一眼知是跑步遥测
//   · 末位 '1' 把 schema 版本焊进 magic：改布局即改末位，
//     接收端不认就整帧不匹配 —— 天然 Fail Fast，不会静默错位解析
const MAGIC = [0x52, 0x55, 0x4E, 0x31]; // "RUN1"

// ---------------------------------------------------------------------------
// BLE central 委托：扫描 -> 匹配 -> pairDevice -> 连上后发现 characteristic
// ---------------------------------------------------------------------------
class BleCentralDelegate extends BluetoothLowEnergy.BleDelegate {

    public var device = null;   // BluetoothLowEnergy.Device or Null
    public var chr = null;      // BluetoothLowEnergy.Characteristic or Null
    public var connected = false;
    private var diagCount = 0;
    private var scanStartTime = 0;   // 上次启动扫描的时间戳(ms)
    private const SCAN_RETRY_MS = 15000;  // 每15秒重启扫描

    function initialize() {
        BluetoothLowEnergy.BleDelegate.initialize();
        // 注册 profile：告诉 BLE 栈监听我们的 service/characteristic，连接后自动发现
        var profile = {
            :uuid => BluetoothLowEnergy.stringToUuid(SVC_UUID),
            :characteristics => [{
                :uuid => BluetoothLowEnergy.stringToUuid(CHR_UUID),
                :descriptors => []
            }]
        };
        BluetoothLowEnergy.registerProfile(profile);
    }

    function startScan() {
        BluetoothLowEnergy.setScanState(BluetoothLowEnergy.SCAN_STATE_SCANNING);
        scanStartTime = System.getTimer();
    }

    //! 由 compute() 每秒调用，检查是否需要重启扫描
    function checkRescan() {
        if (connected) { return; }
        var now = System.getTimer();
        if (now - scanStartTime > SCAN_RETRY_MS) {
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
            if (diagCount < 5) {
                diagCount += 1;
                var dname = sr.getDeviceName();
                var rssi = sr.getRssi();
                System.println("ble: scan#" + diagCount.toNumber() + " name=" + dname + " rssi=" + rssi);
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
        var target = BluetoothLowEnergy.stringToUuid(SVC_UUID);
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
            var svc = dev.getService(BluetoothLowEnergy.stringToUuid(SVC_UUID));
            if (svc != null) {
                chr = svc.getCharacteristic(BluetoothLowEnergy.stringToUuid(CHR_UUID));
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

// ---------------------------------------------------------------------------
// DataField 本体：每秒 compute(info) 被调用 -> 读 5 指标 -> write -> 显示
// ---------------------------------------------------------------------------
class RunnerField extends WatchUi.SimpleDataField {

    function initialize() {
        SimpleDataField.initialize();
        label = "BLE";
    }

    function compute(info) {
        // A data field can be hosted by any activity, so check the entry class at
        // runtime instead of trusting an `as` cast (casts are compile-time only).
        var app = Application.getApp();
        if (app instanceof RunnerBleApp && app.ble != null) {
            app.ble.checkRescan();
            app.ble.retryDiscover();
            app.ble.writePacket(encode(info));
            // 连接后：显示设备名 + 数据
            if (app.ble.connected) {
                label = "RUN";
                var hr = (info.currentHeartRate != null) ? info.currentHeartRate : 0;
                var distKm = ((info.elapsedDistance != null) ? info.elapsedDistance.toNumber() : 0.0) / 1000.0;
                var ms = (info.timerTime != null) ? info.timerTime : 0;
                return "H" + hr.format("%d") + " " + distKm.format("%.1f") + "km " + formatDuration(ms);
            }
        }
        // 未连接：显示扫描状态
        return "scanning...";
    }

    // 毫秒 -> "h:mm:ss"（不足一小时则 "m:ss"）
    private function formatDuration(ms) {
        var total = ms / 1000;          // 整数秒
        var h = total / 3600;
        var m = (total % 3600) / 60;
        var s = total % 60;
        if (h > 0) {
            return h.format("%d") + ":" + m.format("%02d") + ":" + s.format("%02d");
        }
        return m.format("%d") + ":" + s.format("%02d");
    }

    //! Whole seconds per kilometer; 0 when no speed is available.
    //! The frame carries an integer, so the Float is landed here instead of at
    //! the bit-shifting call site in encode().
    private function paceSec(info) {
        var sp = info.currentSpeed;
        if (sp != null && sp > 0.1) {
            return Math.round(1000.0 / sp);
        }
        return 0;
    }

    // 编 14 字节 ByteArray：magic "RUN1" + 5 指标（见 README 表）
    private function encode(info) {
        var hr = (info.currentHeartRate != null) ? info.currentHeartRate : 0;
        var cad = (info.currentCadence != null) ? info.currentCadence : 0;            // rpm
        // The frame carries integers: Float meters become whole meters toward 0,
        // and all bit shifts below operate on Number only.
        var dist = (info.elapsedDistance != null) ? info.elapsedDistance.toNumber() : 0;
        var pace = paceSec(info);
        var time = ((info.timerTime != null) ? info.timerTime : 0) / 1000;

        return [
            MAGIC[0], MAGIC[1], MAGIC[2], MAGIC[3],
            hr & 0xFF,
            (pace >> 8) & 0xFF,
            pace & 0xFF,
            cad & 0xFF,
            (dist >> 16) & 0xFF,
            (dist >> 8) & 0xFF,
            dist & 0xFF,
            (time >> 16) & 0xFF,
            (time >> 8) & 0xFF,
            time & 0xFF
        ]b;
    }
}

// ---------------------------------------------------------------------------
// DataField 的 AppBase：生命周期 + 持有 BLE delegate
// ---------------------------------------------------------------------------
class RunnerBleApp extends Application.AppBase {

    public var ble = null;   // BleCentralDelegate

    function initialize() {
        AppBase.initialize();
    }

    function onStart(state) {
        ble = new BleCentralDelegate();
        BluetoothLowEnergy.setDelegate(ble);
        ble.startScan();
    }

    function onStop(state) {
        if (ble != null && ble.device != null) {
            BluetoothLowEnergy.unpairDevice(ble.device);
        }
    }

    function getInitialView() {
        return [new RunnerField()];
    }
}
