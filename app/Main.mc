import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;
import Toybox.Activity;
import Toybox.BluetoothLowEnergy;

module Arc {
    const SVC = BluetoothLowEnergy.stringToUuid("8E7A0001-B3F4-4C2A-9D1E-0F5A6B7C8D90");
    const CHR = BluetoothLowEnergy.stringToUuid("8E7A0002-B3F4-4C2A-9D1E-0F5A6B7C8D90");

    const LATEST_WRITE_DEVICE = "LATEST_WRITE_DEVICE";

    const SCANNING_COUNTDOWN = 30;

    class Main extends Application.AppBase {
        (:initialized)
        private var _facade as Facade;

        function initialize() {
            AppBase.initialize();
            _facade = new Facade();
        }

        function onStart(state as Dictionary?) as Void {
            BluetoothLowEnergy.setDelegate(_facade);
            BluetoothLowEnergy.registerProfile({
                :uuid => SVC,
                :characteristics => [{ :uuid => CHR, :descriptors => [] }],
            });

            var latest = Storage.getValue(LATEST_WRITE_DEVICE) as ScanResult?;

            if (latest != null) {
                Log.info("pair latest");
                pair(latest);
            } else {
                Log.info("scan new");
                discover();
            }

            var ss = state == null ? "" : state.toString();
            Log.info("start " + ss);
        }

        function onStop(state as Dictionary?) as Void {
            var ss = state == null ? "" : state.toString();
            Log.info("stop " + ss);
        }

        function getInitialView() as [Views] or [Views, InputDelegates] {
            return [new DataField("ARC", _facade.method(:compute))];
        }

        function discover() as Void {
            scan(true);
            _facade.set(new Scanning(
                SCANNING_COUNTDOWN,
                method(:find),
                method(:pair),
                method(:onTimeout)
            ));
        }

        function onTimeout() as Void {
            scan(false);
            _facade.halt();
        }

        function pair(r as ScanResult) as Void {
            if (BluetoothLowEnergy.pairDevice(r) == null) {
                Log.warn("rescan by pair failure");
                discover();
            } else {
                scan(false);
                _facade.set(new Pairing(r, method(:write)));
            }
        }

        function write(r as ScanResult, d as Device) as Void {
            var w = getWriteMethod(d);

            if (w instanceof String) {
                Log.warn(w);
                _facade.halt();
            } else {
                Storage.setValue(LATEST_WRITE_DEVICE, r);
                _facade.set(new Writing(name(r), w as Write, method(:hello)));
            }
        }

        function scan(on as Boolean) as Void {
            BluetoothLowEnergy.setScanState(
                on ? BluetoothLowEnergy.SCAN_STATE_SCANNING : BluetoothLowEnergy.SCAN_STATE_OFF
            );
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

        function name(r as ScanResult) as String {
            var n = r.getDeviceName();
            return n == null ? "UNKNOWN" : n;
        }

        function getWriteMethod(d as Device) as Write or String {
            var s = d.getService(SVC);

            if (s == null) {
                return "no service";
            }
            var ch = s.getCharacteristic(CHR);

            if (ch == null) {
                return "no characteristic";
            }

            return ch.method(:requestWrite);
        }

        function hello(info as Info) as ByteArray {
            return [0x41, 0x42, 0x4c, 0x45]b;
        }
    }

}
