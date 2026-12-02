import Toybox.Activity;
import Toybox.Lang;
import Toybox.Time;
import Toybox.WatchUi;

class TickField extends WatchUi.SimpleDataField {

    private var _tick as Method(info as Activity.Info) as String;

    function initialize(fieldLabel as String, tick as Method(info as Activity.Info) as String) {
        SimpleDataField.initialize();
        label = fieldLabel;
        _tick = tick;
    }

    function compute(info as Activity.Info)
        as Lang.Numeric or Time.Duration or Lang.String or Null {
        return _tick.invoke(info);
    }
}
