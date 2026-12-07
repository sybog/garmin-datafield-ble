import Toybox.BluetoothLowEnergy;
import Toybox.Lang;

module Able {
    const ON = true;
    const OFF = false;

    typedef CreateScanning as Method(f as OnTimeout) as Compute;
    typedef CreateWriting as Method(ch as Characteristic) as [Compute, OnWrite];

    typedef OnTimeout as Method() as Void;
    typedef OnWrite as (Method() as Void);

    class Delegate extends BluetoothLowEnergy.BleDelegate {
        (:initialized)
        private var _set as Set;
        (:initialized)
        private var _cs as CreateScanning;
        (:initialized)
        private var _cw as CreateWriting;

        private var _pairing as Boolean = false;
        private var _onWriteRef as OnWrite? = null;
        private var _pending as ScanResult? = null;

        function initialize(set as Set, cs as CreateScanning, cw as CreateWriting) {
            BleDelegate.initialize();
            _set = set;
            _cs = cs;
            _cw = cw;
        }

        function onStart() as Void {
            var sr = loadScanResult();

            if (sr == null) {
                turnScan(ON);
                return;
            }

            Log.info("pair from cache");
            _pending = sr;
            BluetoothLowEnergy.registerProfile(profile());
        }

        function onStop() as Void {
            turnScan(OFF);
        }

        function onProfileRegister(uuid as Uuid, status as Status) as Void {
            Log.debug("onProfileRegister " + status);

            if (status != STATUS_SUCCESS) {
                _set.invoke(complain(status));
                return;
            }

            if (_pending != null) {
                var sr = _pending as ScanResult;
                _pending = null;
                pair(sr);
            }
        }

        function onScanStateChange(scanState as ScanState, status as Status) as Void {
            Log.debug("onScanStateChange " + scanState + ", " + status);

            if (status != STATUS_SUCCESS) {
                _set.invoke(complain(status));
                return;
            } 
            
            if (scanState == SCAN_STATE_SCANNING) {
                Log.info("register profile");
                BluetoothLowEnergy.registerProfile(profile());
                _set.invoke(_cs.invoke(method(:onStop)));
            }
        }

        function onScanResults(scanResults as Iterator) as Void {
            Log.debug("onScanResults");

            if (_pairing) {
                return;
            }

            var sr = findByServiceUUID(scanResults);

            if (sr == null) {
                return;
            }

            pair(sr);
        }

        function onConnectedStateChanged(device as Device, state as ConnectionState) as Void {
            Log.debug("onConnectedStateChanged " + state);

            switch (state) {
                case CONNECTION_STATE_CONNECTED:
                    setWriting(device.getService(SVC));
                    break;
                case CONNECTION_STATE_DISCONNECTED:
                    _set.invoke("DISCONNECTED");
                    break;
                case CONNECTION_STATE_REJECTED:
                    _set.invoke("REJECTED");
                    break;
                default:
                    throw new Lang.InvalidOptionsException("Never be here");
            }
        }

        function onCharacteristicWrite(ch as Characteristic, status as Status) as Void {
            Log.debug("onCharacteristicWrite " + status);
            if (status != STATUS_SUCCESS) {
                _onWriteRef = null;
                _set.invoke(complain(status));
                return;
            }
            if (_onWriteRef != null) {
                (_onWriteRef as OnWrite).invoke();
            }
        }

        function turnScan(on as Boolean) as Void {
            setScanState(on ? SCAN_STATE_SCANNING : SCAN_STATE_OFF);
        }

        private function pair(sr as ScanResult) as Void {
            var name = sr.getDeviceName();
            Log.info("pair " + (name == null ? "unknown" : name));

            if (pairDevice(sr) == null) {
                Log.warn("failed to pair " + name);
                deleteScanResult();
                turnScan(ON);
                return;
            }

            turnScan(OFF);
            _pairing = true;
            _set.invoke("Pairing");
            storeScanResult(sr);
        }

        private function setWriting(s as Service or Null) as Void {
            if (s == null) {
                _set.invoke("ERR:no srv");
                return;
            }

            var ch = s.getCharacteristic(CHR);
            if (ch == null) {
                _set.invoke("ERR:no ch");
                return;
            }

            var w = _cw.invoke(ch);
            _set.invoke(w[0]);
            _onWriteRef = w[1];
        }

        private function complain(status as Status) as String {
            switch (status) {
                case STATUS_NOT_ENOUGH_RESOURCES:
                    return "ERR:no room";
                case STATUS_WRITE_FAIL:
                    return "ERR:write";
                default:
                    throw new InvalidValueException("unexpected ble status " + status);
            }
        }
    }
}
