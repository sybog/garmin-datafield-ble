import Toybox.Activity;
import Toybox.Application;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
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

    function compute(info as Activity.Info)
        as Lang.Numeric or Time.Duration or Lang.String or Null {
        // Activity.Info fields are nullable; land them as plain numbers once and
        // let both the encoder and the display read the same values.
        var hr = orZero(info.currentHeartRate);
        var meters = orZero(info.elapsedDistance);
        var seconds = orZero(info.timerTime) / Units.MS_PER_SECOND;

        // A data field and its AppBase are one app, so getApp() is our own class.
        var ble = Application.getApp().ble;
        if (ble == null) { return _scanningText; }

        ble.checkRescan();
        ble.retryDiscover();
        if (!ble.isConnected()) { return _scanningText; }

        // Encode only when the frame can actually go out: writePacket() drops it
        // while the link is down, and most seconds are spent before the first pair.
        ble.writePacket(
            BleProtocol.encodeFrame(
                hr,
                BleProtocol.paceSeconds(info.currentSpeed),
                orZero(info.currentCadence),
                meters,
                seconds
            )
        );
        label = _connectedLabel;

        var distance = meters / _metersPerDistanceUnit;
        return _heartRatePrefix + hr.format("%d") + " " + distance.format("%.1f")
            + _distanceLabel + " " + formatDuration(seconds);
    }

    //! @param value An Activity.Info metric, null when the sensor has nothing
    //! @return The metric as a whole number, 0 when null
    private function orZero(value as Lang.Numeric or Null) as Number {
        if (value == null) { return 0; }
        return value.toNumber();
    }

    //! Format a duration as "h:mm:ss", or "m:ss" when under an hour.
    //! @param total Duration in whole seconds
    //! @return The formatted duration, e.g. "1:05" or "1:02:05"
    private function formatDuration(total as Number) as String {
        var h = total / Units.SECONDS_PER_HOUR;
        var m = (total % Units.SECONDS_PER_HOUR) / Units.SECONDS_PER_MINUTE;
        var s = total % Units.SECONDS_PER_MINUTE;
        if (h > 0) {
            return h.format("%d") + ":" + m.format("%02d") + ":" + s.format("%02d");
        }
        return m.format("%d") + ":" + s.format("%02d");
    }
}
