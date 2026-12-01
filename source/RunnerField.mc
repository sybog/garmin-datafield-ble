import Toybox.Activity;
import Toybox.Application;
import Toybox.Time;
import Toybox.Lang;
import Toybox.Math;
import Toybox.WatchUi;

// ---------------------------------------------------------------------------
// DataField 本体：每秒 compute(info) 被调用 -> 读 5 指标 -> write -> 显示
// ---------------------------------------------------------------------------
class RunnerField extends WatchUi.SimpleDataField {

    function initialize() {
        SimpleDataField.initialize();
        label = "BLE";
    }

    function compute(info as Activity.Info) as Lang.Numeric or Time.Duration or Lang.String or Null {
        // A data field can be hosted by any activity, so check the entry class at
        // runtime instead of trusting an `as` cast (casts are compile-time only).
        var app = Application.getApp();
        if (app instanceof RunnerBleApp && app.ble != null) {
            app.ble.checkRescan();
            app.ble.retryDiscover();
            app.ble.writePacket(encode(info));
            // 连接后：显示设备名 + 数据
            if (app.ble.isConnected()) {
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
    private function formatDuration(ms as Number) as String {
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
    private function paceSec(info as Activity.Info) as Number {
        var sp = info.currentSpeed;
        if (sp != null && sp > 0.1) {
            return Math.round(1000.0 / sp);
        }
        return 0;
    }

    // 编 14 字节 ByteArray：magic "RUN1" + 5 指标（见 README 表）
    private function encode(info as Activity.Info) as ByteArray {
        var hr = (info.currentHeartRate != null) ? info.currentHeartRate : 0;
        var cad = (info.currentCadence != null) ? info.currentCadence : 0;            // rpm
        // The frame carries integers: Float meters become whole meters toward 0,
        // and all bit shifts below operate on Number only.
        var dist = (info.elapsedDistance != null) ? info.elapsedDistance.toNumber() : 0;
        var pace = paceSec(info);
        var time = ((info.timerTime != null) ? info.timerTime : 0) / 1000;

        return [
            BleProtocol.RUN_MAGIC[0], BleProtocol.RUN_MAGIC[1], BleProtocol.RUN_MAGIC[2], BleProtocol.RUN_MAGIC[3],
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
