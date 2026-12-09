import Toybox.Lang;
import Toybox.Activity;
import Toybox.BluetoothLowEnergy;

module Arc {
    class Bus extends BluetoothLowEnergy.BleDelegate {
        private var _phase as Phase;

        private var _halt as Phase = new Halt();

        function initialize(phase as Phase) {
            BleDelegate.initialize();
            _phase = phase;
        }

        function compute(info as Info) as String {
            return _phase.compute(info);
        }

        function onCharacteristicWrite(ch as Characteristic, status as Status) as Void {
            on(new CharacteristicWrite(ch, status));
        }

        function onConnectedStateChanged(device as Device, state as ConnectionState) as Void {
            on(new ConnectedStateChanged(device, state));
        }

        function onProfileRegister(uuid as Uuid, status as Status) as Void {
            on(new ProfileRegister(uuid, status));
        }

        function onScanResults(scanResults as Iterator) as Void {
            on(new ScanResults(scanResults));
        }

        function onScanStateChange(scanState as ScanState, status as Status) as Void {
            on(new ScanStateChange(scanState, status));
        }

        private function on(event as Event) as Void {
            try {
                _phase = _phase.on(event);
            } catch (e instanceof Lang.InvalidValueException) {
                Log.warn(e.getErrorMessage() + ", on " + event);
                _phase = _halt;
            }
        }
    }

    class Halt extends Phase {
        function initialize() {
            Phase.initialize();
        }

        function compute(info as Info) as String {
            return "HALT";
        }

        function on(e as Event) as Phase {
            return self;
        }
    }
}
