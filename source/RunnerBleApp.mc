import Toybox.Application;
import Toybox.BluetoothLowEnergy;
import Toybox.Lang;

// ---------------------------------------------------------------------------
// DataField 的 AppBase：生命周期 + 持有 BLE delegate
// ---------------------------------------------------------------------------
class RunnerBleApp extends Application.AppBase {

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
