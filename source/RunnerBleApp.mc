import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

//! AppBase for the prototype data field.
//! Shows the first natively paired device and its connection status.
class RunnerBleApp extends Application.AppBase {

    var probe as PairedDevicesProbe;

    function initialize() {
        AppBase.initialize();
        probe = new PairedDevicesProbe();
    }

    function onStart(state as Dictionary?) as Void {}

    function onStop(state as Dictionary?) as Void {}

    function getInitialView() {
        return [
            new TickField(
                WatchUi.loadResource($.Rez.Strings.FieldLabel) as String,
                probe.method(:tick)
            )
        ];
    }
}
