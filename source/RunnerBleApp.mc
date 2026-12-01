import Toybox.Application;
import Toybox.BluetoothLowEnergy;

// ---------------------------------------------------------------------------
// DataField 的 AppBase：生命周期 + 持有 BLE delegate
// ---------------------------------------------------------------------------
class RunnerBleApp extends Application.AppBase {

    public var ble = null;   // BleCentralDelegate

    function initialize() {
        AppBase.initialize();
    }

    function onStart(state) {
        ble = new BleCentralDelegate();
        BluetoothLowEnergy.setDelegate(ble);
        ble.startScan();
    }

    function onStop(state) {
        if (ble != null && ble.device != null) {
            BluetoothLowEnergy.unpairDevice(ble.device);
        }
    }

    function getInitialView() {
        return [new RunnerField()];
    }
}
