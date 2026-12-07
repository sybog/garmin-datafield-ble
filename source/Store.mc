import Toybox.Application.Storage;
import Toybox.BluetoothLowEnergy;

module Able {
    const SR_KEY = "ble_scan_result";

    function storeScanResult(sr as ScanResult) as Void {
        Storage.setValue(SR_KEY, sr);
    }

    function loadScanResult() as ScanResult? {
        var v = Storage.getValue(SR_KEY);

        if (v == null) {
            return null;
        }

        return v as ScanResult;
    }

    function deleteScanResult() as Void {
        Storage.deleteValue(SR_KEY);
    }
}
