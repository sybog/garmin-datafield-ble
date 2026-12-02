import Toybox.Application;
import Toybox.BluetoothLowEnergy;
import Toybox.Lang;
import Toybox.WatchUi;

//! AppBase for the data field.
//!
//! A data field has no view of its own beyond compute(), so this class exists to
//! own the BLE delegate and hand the field a single tick function. The delegate
//! lives exactly as long as the app: built in initialize(), closed in onStop().
class RunnerBleApp extends Application.AppBase {

    //! Link to the phone; non-null from initialize() onward.
    var ble as BleCentralDelegate;

    function initialize() {
        AppBase.initialize();
        ble = new BleCentralDelegate();
    }

    function onStart(state as Dictionary?) as Void {
        BluetoothLowEnergy.setDelegate(ble);
        // The scan window opens on the first tick(): compute() is the only
        // clock a data field gets, so the delegate paces itself from there.
    }

    function onStop(state as Dictionary?) as Void {
        ble.close();
    }

    function getInitialView() {
        return [
            new TickField(
                WatchUi.loadResource($.Rez.Strings.FieldLabel) as String,
                ble.method(:tick)
            )
        ];
    }
}
