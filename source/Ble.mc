import Toybox.BluetoothLowEnergy;
import Toybox.Lang;
import Toybox.Application.Storage;

module Able {
    typedef CreateScanning as (Method(f as OnTimeout) as Compute);
    typedef CreateWriting as (Method(ch as Characteristic, name as String) as [Compute, OnWrite]);

    typedef OnTimeout as (Method() as Void);
    typedef OnWrite as (Method() as Void);

    const LATEST_PAIRED_RESULT = "latest_paired_result";

    class Delegate extends BluetoothLowEnergy.BleDelegate {
        (:initialized)
        private var _set as Set;
        (:initialized)
        private var _cs as CreateScanning;
        (:initialized)
        private var _cw as CreateWriting;

        private var _onWriteRef as OnWrite? = null;
        private var _pairingResult as ScanResult? = null;

        function initialize(set as Set, cs as CreateScanning, cw as CreateWriting) {
            BleDelegate.initialize();
            _set = set;
            _cs = cs;
            _cw = cw;
        }

        function onStart() as Void {
            BluetoothLowEnergy.registerProfile(profile());

            _pairingResult = Storage.getValue(LATEST_PAIRED_RESULT) as ScanResult?;

            if (_pairingResult != null && pairDevice(_pairingResult as ScanResult) != null) {
                Log.info("to pair latest  " + fallback([nameOf(_pairingResult as ScanResult)]));
                return;
            }

            Log.info("to scan fresh result");
            setScanState(SCAN_STATE_SCANNING);
        }

        function onStop() as Void {
            setScanState(SCAN_STATE_OFF);
        }

        function onProfileRegister(uuid as Uuid, status as Status) as Void {
            Log.debug("onProfileRegister " + status);

            if (status != STATUS_SUCCESS) {
                _set.invoke(complain(status));
                return;
            }
        }

        function onScanStateChange(scanState as ScanState, status as Status) as Void {
            Log.debug("onScanStateChange " + scanState + ", " + status);

            if (status != STATUS_SUCCESS) {
                _set.invoke(complain(status));
                return;
            }

            if (scanState == SCAN_STATE_SCANNING) {
                // Log.info("register profile");
                // BluetoothLowEnergy.registerProfile(profile());
                _set.invoke(_cs.invoke(method(:onStop)));
            }
        }

        function onScanResults(scanResults as Iterator) as Void {
            Log.debug("onScanResults");

            if (_pairingResult != null) {
                Log.debug("abort by pairing");
                return;
            }

            var sr = findByServiceUUID(scanResults);

            if (sr == null) {
                Log.debug("no match result");
                return;
            }

            if (pairDevice(sr) == null) {
                Log.warn("failed to pair " + fallback([nameOf(sr)]));
                return;
            }

            _pairingResult = sr;
            setScanState(SCAN_STATE_OFF);
            _set.invoke("Pairing");
            Storage.setValue(LATEST_PAIRED_RESULT, sr);
        }

        function onConnectedStateChanged(device as Device, state as ConnectionState) as Void {
            Log.debug("onConnectedStateChanged " + state);

            switch (state) {
                case CONNECTION_STATE_CONNECTED:
                    var name = fallback([nameOf(_pairingResult as ScanResult), nameOf(device)]);
                    setWriting(device.getService(SVC), name);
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

        private function nameOf(src as Device or ScanResult) as Null or String {
            switch (src) {
                case instanceof Device:
                    return (src as Device).getName();
                case instanceof ScanResult:
                    return (src as ScanResult).getDeviceName();
                default:
                    return null;
            }
        }

        private function setWriting(s as Service?, name as String) as Void {
            if (s == null) {
                _set.invoke("ERR:no srv");
                return;
            }

            var ch = s.getCharacteristic(CHR);
            if (ch == null) {
                _set.invoke("ERR:no ch");
                return;
            }

            var w = _cw.invoke(ch, name);
            _set.invoke(w[0]);
            _onWriteRef = w[1];
        }

        private function fallback(a as Array<Null or String>) as String {
            for (var i = 0; i < a.size(); i++) {
                if (a[i] != null) {
                    return a[i] as String;
                }
            }
            return "UNKNOWN";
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
