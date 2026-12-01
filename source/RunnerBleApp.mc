import Toybox.Application;
import Toybox.BluetoothLowEnergy;

// ---------------------------------------------------------------------------
// DataField 的 AppBase：生命周期 + 持有 BLE delegate
// ---------------------------------------------------------------------------
class RunnerBleApp extends Application.AppBase {

    var ble = null;   // BleCentralDelegate，由 onStart() 创建

    function initialize() {
        AppBase.initialize();
    }

    function onStart(state) {
        ble = new BleCentralDelegate();
        BluetoothLowEnergy.setDelegate(ble);
        ble.startScan();
    }

    function onStop(state) {
        if (ble != null) {
            ble.close();
        }
    }

    function getInitialView() {
        return [new RunnerField()];
    }
}
