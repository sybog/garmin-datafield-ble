import Toybox.BluetoothLowEnergy;
import Toybox.Lang;

module Able {
    class Delegate extends BluetoothLowEnergy.BleDelegate {
        (:initialized)
        private var _set as Set;
        (:initialized)
        private var _scanning as Compute;

        private var _pairing as Boolean = false;
        private var _onWriteRef as OnWrite? = null;

        function initialize(set as Set) {
            BleDelegate.initialize();
            _set = set;
            _scanning = (new Scanning(30, self.method(:turnScan))).method(:compute);
        }

        function onStart() as Void {
            turnScan(ON);
        }

        function onStop() as Void {
            turnScan(OFF);
        }

        function onProfileRegister(uuid as Uuid, status as Status) as Void {
            Log.debug("onProfileRegister " + status);

            if (status != STATUS_SUCCESS) {
                _set.invoke(complain(status));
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
                _set.invoke(_scanning);
            }
        }

        function onScanResults(scanResults as Iterator) as Void {
            Log.debug("onScanResults");

            var sr = findByServiceUUID(scanResults);

            if (sr == null || _pairing) {
                return;
            }

            var name = sr.getDeviceName();
            Log.debug("to pair " + (name == null ? "unknown" : name));

            if (null == pairDevice(sr)) {
                Log.debug("failed to pair");
                _pairing = false;
            } else {
                turnScan(OFF);
                _pairing = true;
                _set.invoke("Pairing");
                // TODO Store ScanResult for reusing
            }
        }

        function onConnectedStateChanged(device as Device, state as ConnectionState) as Void {
            Log.debug("onConnectedStateChanged " + state);

            switch (state) {
                case CONNECTION_STATE_CONNECTED:
                    var s = device.getService(SVC);

                    if (s != null) {
                        var ch = (s as Service).getCharacteristic(CHR);
                        if (ch != null) {
                            var w = new Writing(ch as Characteristic);
                            _onWriteRef = w.method(:onWrite);
                            _set.invoke(w.method(:compute));
                        } else {
                            _set.invoke("ERR:no ch");
                        }
                    } else {
                        _set.invoke("ERR:no srv");
                    }

                    break;
                case CONNECTION_STATE_DISCONNECTED:
                    _set.invoke("DISCONNECTED");
                    break;
                case CONNECTION_STATE_REJECTED:
                    _set.invoke("REJCTED");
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
