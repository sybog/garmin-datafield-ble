import Toybox.BluetoothLowEnergy;
import Toybox.Lang;

module Able {

    class Delegate extends BluetoothLowEnergy.BleDelegate {
        (:initialized)
        private var _set as Set;
        (:initialized)
        private var _scanning as Compute;

        function initialize(set as Set) {
            BluetoothLowEnergy.BleDelegate.initialize();
            _set = set;
            _scanning = new ScanState(30, self.method(:turnOff)).method(:compute);
        }

        function onCharacteristicWrite(
            characteristic as BluetoothLowEnergy.Characteristic,
            status as BluetoothLowEnergy.Status
        ) as Void {}

        function onConnectedStateChanged(
            device as BluetoothLowEnergy.Device,
            state as BluetoothLowEnergy.ConnectionState
        ) as Void {}

        function onProfileRegister(
            uuid as BluetoothLowEnergy.Uuid,
            status as BluetoothLowEnergy.Status
        ) as Void {
            if (status == BluetoothLowEnergy.STATUS_SUCCESS) {
                BluetoothLowEnergy.setScanState(BluetoothLowEnergy.SCAN_STATE_SCANNING);
                _set.invoke(_scanning);
            } else {
                _set.invoke(complain(status));
            }
        }

        function onScanResults(scanResults as BluetoothLowEnergy.Iterator) as Void {
            var sr = findByServiceUUID(scanResults);

            if (sr == null) {
                return;
            }

            if (null == BluetoothLowEnergy.pairDevice(sr)) {
                _set.invoke("ERR:pair");
            }
        }

        function onScanStateChange(
            scanState as BluetoothLowEnergy.ScanState,
            status as BluetoothLowEnergy.Status
        ) as Void {
            if (status != BluetoothLowEnergy.STATUS_SUCCESS) {
                _set.invoke(complain(status));
            }
        }

        function turnOff() as Void {
            BluetoothLowEnergy.setScanState(BluetoothLowEnergy.SCAN_STATE_OFF);
        }

        private function complain(status as BluetoothLowEnergy.Status) as String {
            switch (status) {
                case BluetoothLowEnergy.STATUS_NOT_ENOUGH_RESOURCES:
                    return "ERR:no room";
                case BluetoothLowEnergy.STATUS_WRITE_FAIL:
                    return "ERR:write";
                default:
                    throw new Lang.InvalidValueException("unexpected ble status " + status);
            }
        }
    }
}
