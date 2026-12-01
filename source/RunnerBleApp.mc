import Toybox.Application;
import Toybox.BluetoothLowEnergy;
import Toybox.Lang;

//! AppBase for the data field.
//!
//! A data field has no view of its own beyond compute(), so this class exists to
//! hold the BLE delegate for the lifetime of the hosting activity.
class RunnerBleApp extends Application.AppBase {

    //! Link to the phone; created in onStart(), null before that.
    var ble as BleCentralDelegate? = null;

    function initialize() {
        AppBase.initialize();
    }

    function onStart(state as Dictionary?) as Void {
        ble = new BleCentralDelegate();
        BluetoothLowEnergy.setDelegate(ble);
        ble.startScan();
    }

    function onStop(state as Dictionary?) as Void {
        if (ble != null) {
            ble.close();
        }
    }

    function getInitialView() {
        return [new RunnerField()];
    }
}
