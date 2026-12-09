import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;
import Toybox.Activity;
import Toybox.BluetoothLowEnergy;

module Arc {
    const SVC = BluetoothLowEnergy.stringToUuid("8E7A0001-B3F4-4C2A-9D1E-0F5A6B7C8D90");
    const CHR = BluetoothLowEnergy.stringToUuid("8E7A0002-B3F4-4C2A-9D1E-0F5A6B7C8D90");

    const LATEST_WRITE_DEVICE = "LATEST_WRITE_DEVICE";

    class Main extends Application.AppBase {
        (:initialized)
        private var _bus as Bus;

        function initialize() {
            AppBase.initialize();
            _bus = new Bus(phase());
        }

        function onStart(state as Dictionary?) as Void {
            BluetoothLowEnergy.setDelegate(_bus);
            BluetoothLowEnergy.registerProfile({
                :uuid => SVC,
                :characteristics => [
                    {
                        :uuid => CHR,
                        :descriptors => [],
                    },
                ],
            });

            var ss = state == null ? "" : state.toString();
            Log.debug("start " + ss);
        }

        function onStop(state as Dictionary?) as Void {
            var ss = state == null ? "" : state.toString();
            Log.debug("stop " + ss);
        }

        function getInitialView() as [Views] or [Views, InputDelegates] {
            return [new DataField("ARC", _bus.method(:compute))];
        }

        function phase() as Phase {
            var latest = Storage.getValue(LATEST_WRITE_DEVICE) as ScanResult?;
            
            if (latest != null && pair(latest) != null) {
                Log.info("pair latest device " + name(latest));
                return pairing(latest);
            }

            Log.info("discover new device");
            return discovering(30);
        }

        function discovering(countdown as Number) as Discovering {
            return new Discovering(
                countdown,
                method(:scan),
                method(:find),
                method(:pair),
                method(:pairing)
            );
        }

        function scan(on as Boolean) as Void {
            BluetoothLowEnergy.setScanState(
                on ? BluetoothLowEnergy.SCAN_STATE_SCANNING : BluetoothLowEnergy.SCAN_STATE_OFF
            );
        }

        function pair(r as ScanResult) as Device? {
            return BluetoothLowEnergy.pairDevice(r);
        }

        function find(it as Iterator) as ScanResult? {
            for (var i = it.next(); i != null; i = it.next()) {
                var sr = i as ScanResult;
                var us = sr.getServiceUuids();

                for (var u = us.next(); u != null; u = us.next()) {
                    if (u.equals(SVC)) {
                        return sr;
                    }
                }
            }
            return null;
        }

        function pairing(r as ScanResult) as Phase {
            return new Pairing(r, method(:writing));
        }

        function name(r as ScanResult) as String {
            var n = r.getDeviceName();
            return n == null ? "UNKNOWN" : n;
        }

        function write(d as Device) as Write {
            var s = d.getService(SVC);

            if (s == null) {
                throw new Lang.InvalidValueException("no service");
            }
            var ch = s.getCharacteristic(CHR);

            if (ch == null) {
                throw new Lang.InvalidValueException("no characteristic");
            }

            return ch.method(:requestWrite);
        }

        function writing(r as ScanResult, d as Device) as Phase {
            Storage.setValue(LATEST_WRITE_DEVICE, r);
            return new Writing(name(r), write(d), method(:hello));
        }

        function hello(info as Info) as ByteArray {
            return [0x41, 0x42, 0x4c, 0x45]b;
        }
    }
}
