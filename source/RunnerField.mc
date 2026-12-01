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
        // Activity.Info fields are nullable; copy them into locals so the type
        // checker can narrow the null checks below.
        var hrOpt = info.currentHeartRate;
        var metersOpt = info.elapsedDistance;
        var msOpt = info.timerTime;
        // A data field and its AppBase are one app, so getApp() is our own class.
        var ble = Application.getApp().ble;
        if (ble == null) { return "scanning..."; }

        ble.checkRescan();
        ble.retryDiscover();
        ble.writePacket(encode(info));
        if (!ble.isConnected()) { return "scanning..."; }

        label = "RUN";
        var hr = 0;
        if (hrOpt != null) { hr = hrOpt; }
        var meters = 0.0;
        if (metersOpt != null) { meters = metersOpt; }
        var ms = 0;
        if (msOpt != null) { ms = msOpt; }
        return "H" + hr.format("%d") + " " + (meters / 1000.0).format("%.1f") + "km " + formatDuration(ms);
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
        var speed = info.currentSpeed;
        if (speed != null && speed > 0.1) {
            return Math.round(1000.0 / speed).toNumber();
        }
        return 0;
    }

    // 编 14 字节 ByteArray：magic "RUN1" + 5 指标（见 README 表）
    private function encode(info as Activity.Info) as ByteArray {
        var hrOpt = info.currentHeartRate;
        var hr = 0;
        if (hrOpt != null) { hr = hrOpt; }
        var cadOpt = info.currentCadence;
        var cad = 0;
        if (cadOpt != null) { cad = cadOpt; }
        // The frame carries integers: Float meters become whole meters toward 0,
        // and all bit shifts below operate on Number only.
        var metersOpt = info.elapsedDistance;
        var dist = 0;
        if (metersOpt != null) { dist = metersOpt.toNumber(); }
        var pace = paceSec(info);
        var msOpt = info.timerTime;
        var time = 0;
        if (msOpt != null) { time = msOpt / 1000; }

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
