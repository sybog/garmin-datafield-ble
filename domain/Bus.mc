import Toybox.Lang;
import Toybox.Activity;
import Toybox.BluetoothLowEnergy;

module Arc {
    class Bus extends BluetoothLowEnergy.BleDelegate {
        private var _phase as Phase;

        function initialize(phase as Phase) {
            BleDelegate.initialize();
            _phase = phase;
        }

        function compute(info as Info) as String {
            return _phase.compute(info);
        }

        function onCharacteristicWrite(ch as Characteristic, status as Status) as Void {
            _phase = _phase.on(new CharacteristicWrite(ch, status));
        }

        function onConnectedStateChanged(device as Device, state as ConnectionState) as Void {
            _phase = _phase.on(new ConnectedStateChanged(device, state));
        }

        function onProfileRegister(uuid as Uuid, status as Status) as Void {
            _phase = _phase.on(new ProfileRegister(uuid, status));
        }

        function onScanResults(scanResults as Iterator) as Void {
            _phase = _phase.on(new ScanResults(scanResults));
        }

        function onScanStateChange(scanState as ScanState, status as Status) as Void {
            _phase = _phase.on(new ScanStateChange(scanState, status));
        }
    }
}
