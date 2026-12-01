import Toybox.Activity;
import Toybox.Lang;
import Toybox.Time;
import Toybox.WatchUi;

//! Data field that shows the BLE link state and forwards raw activity metrics
//! to the phone.
//!
//! The field knows no BLE details: it holds one injected function,
//! tick(info), which drives the whole link and answers with a LinkStatus.State.
//! compute() runs once a second; it formats nothing on the hot path — the
//! display string is rebuilt only when the state object itself changes.
class RunnerField extends WatchUi.SimpleDataField {

    // Longest device name shown; SimpleDataField only shrinks the font for
    // long values, so we truncate ourselves.
    const NAME_MAX_LEN = 10;

    private var _tick as Method(info as Activity.Info) as LinkStatus.State;

    // User facing text, loaded once: loadResource() is expensive and must not
    // run inside compute(), which fires every second.
    private var _scanningText as String = "";
    private var _timeoutText as String = "";
    private var _connectedText as String = "";

    // Last state object seen; identity, not content, marks a transition
    // because the delegate hands out one cached instance per state.
    private var _lastStatus as LinkStatus.State? = null;
    private var _displayText as String = "";

    function initialize(tick as Method(info as Activity.Info) as LinkStatus.State) {
        SimpleDataField.initialize();
        _tick = tick;
        label = WatchUi.loadResource($.Rez.Strings.FieldLabel) as String;
        _scanningText = WatchUi.loadResource($.Rez.Strings.FieldScanning) as String;
        _timeoutText = WatchUi.loadResource($.Rez.Strings.FieldScanTimeout) as String;
        _connectedText = WatchUi.loadResource($.Rez.Strings.FieldConnected) as String;
    }

    function compute(info as Activity.Info)
        as Lang.Numeric or Time.Duration or Lang.String or Null {
        var status = _tick.invoke(info);
        if (status != _lastStatus) {
            _lastStatus = status;
            _displayText = buildText(status);
        }
        return _displayText;
    }

    //! Map a link state to display text. A connect with no known device name
    //! falls back to the plain "connected" label.
    //! @param status The state object returned by tick()
    //! @return The value text for the field
    private function buildText(status as LinkStatus.State) as String {
        if (status.kind == LinkStatus.STATE_CONNECTED) {
            return truncateName(status.deviceName);
        }
        if (status.kind == LinkStatus.STATE_TIMEOUT) {
            return _timeoutText;
        }
        return _scanningText;
    }

    //! Cap a device name at NAME_MAX_LEN characters, marking the cut with "..".
    //! @param name The advertised or GATT name, possibly empty
    //! @return The name as it fits the field
    private function truncateName(name as String) as String {
        if (name.length() == 0) {
            return _connectedText;
        }
        if (name.length() > NAME_MAX_LEN) {
            return name.substring(0, NAME_MAX_LEN - 2) + "..";
        }
        return name;
    }
}
