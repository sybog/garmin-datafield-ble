import Toybox.Activity;
import Toybox.Application;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.Lang;
import Toybox.System;
import Toybox.Math;
import Toybox.WatchUi;

//! Data field that streams run metrics to the phone over BLE.
//!
//! compute() runs once a second: it drives the BLE lifecycle through the app's
//! delegate, writes one encoded frame, and renders a short summary for the watch.
class RunnerField extends WatchUi.SimpleDataField {

    // User facing text, loaded once: loadResource() is expensive and must not run
    // inside compute(), which fires every second.
    private var _idleLabel as String = "";
    private var _connectedLabel as String = "";
    private var _scanningText as String = "";
    private var _heartRatePrefix as String = "";
    private var _kilometersLabel as String = "";
    private var _milesLabel as String = "";
    private var _distanceLabel as String = "";
    private var _metersPerDistanceUnit as Float = Units.METERS_PER_KM;

    function initialize() {
        SimpleDataField.initialize();
        _idleLabel = WatchUi.loadResource($.Rez.Strings.FieldLabelIdle) as String;
        _connectedLabel = WatchUi.loadResource($.Rez.Strings.FieldLabelConnected) as String;
        _scanningText = WatchUi.loadResource($.Rez.Strings.FieldScanning) as String;
        _heartRatePrefix = WatchUi.loadResource($.Rez.Strings.FieldHeartRatePrefix) as String;
        _kilometersLabel = WatchUi.loadResource($.Rez.Strings.UnitKilometers) as String;
        _milesLabel = WatchUi.loadResource($.Rez.Strings.UnitMiles) as String;
        // Read the unit setting once: the field is rebuilt whenever the activity
        // starts, and getDeviceSettings() allocates on every call.
        if (System.getDeviceSettings().distanceUnits == System.UNIT_METRIC) {
            _distanceLabel = _kilometersLabel;
            _metersPerDistanceUnit = Units.METERS_PER_KM;
        } else {
            _distanceLabel = _milesLabel;
            _metersPerDistanceUnit = Units.METERS_PER_MILE;
        }
        label = _idleLabel;
    }

    function compute(info as Activity.Info) as Lang.Numeric or Time.Duration or Lang.String or Null {
        // Activity.Info fields are nullable; copy them into locals so the type
        // checker can narrow the null checks below.
        var hrOpt = info.currentHeartRate;
        var metersOpt = info.elapsedDistance;
        var msOpt = info.timerTime;
        // A data field and its AppBase are one app, so getApp() is our own class.
        var ble = Application.getApp().ble;
        if (ble == null) { return _scanningText; }

        ble.checkRescan();
        ble.retryDiscover();
        ble.writePacket(encode(info));
        if (!ble.isConnected()) { return _scanningText; }

        label = _connectedLabel;
        var hr = 0;
        if (hrOpt != null) { hr = hrOpt; }
        var meters = 0.0;
        if (metersOpt != null) { meters = metersOpt; }
        var ms = 0;
        if (msOpt != null) { ms = msOpt; }
        var distance = meters / _metersPerDistanceUnit;
        return _heartRatePrefix + hr.format("%d") + " " + distance.format("%.1f")
            + _distanceLabel + " " + formatDuration(ms);
    }

    //! Format a duration as "h:mm:ss", or "m:ss" when under an hour.
    //! @param ms Duration in milliseconds
    //! @return The formatted duration, e.g. "1:05" or "1:02:05"
    private function formatDuration(ms as Number) as String {
        var total = ms / 1000;
        var h = total / 3600;
        var m = (total % 3600) / 60;
        var s = total % 60;
        if (h > 0) {
            return h.format("%d") + ":" + m.format("%02d") + ":" + s.format("%02d");
        }
        return m.format("%d") + ":" + s.format("%02d");
    }

    //! Whole seconds per kilometer; the frame carries an integer, so the Float is
    //! landed here instead of at the bit-shifting call site in encode().
    //! @param info Current activity metrics
    //! @return Pace in seconds per kilometer, 0 when no speed is available
    private function paceSec(info as Activity.Info) as Number {
        var speed = info.currentSpeed;
        if (speed != null && speed > 0.1) {
            return Math.round(1000.0 / speed).toNumber();
        }
        return 0;
    }

    //! Build the telemetry frame: "RUN1" magic plus five metrics, 14 bytes big
    //! endian (byte layout table in README).
    //! @param info Current activity metrics, any field may be null
    //! @return The frame ready for BleCentralDelegate.writePacket()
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
