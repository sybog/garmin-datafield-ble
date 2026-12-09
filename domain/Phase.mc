import Toybox.Lang;
import Toybox.Activity;
import Toybox.BluetoothLowEnergy;

module Arc {
    typedef Event as
        CharacteristicWrite or
            ConnectedStateChanged or
            ProfileRegister or
            ScanResults or
            ScanStateChange;

    class Phase {
        function compute(info as Info) as String {
            throw new Lang.OperationNotAllowedException("not implement");
        }

        function on(e as Event) as Phase {
            throw new Lang.OperationNotAllowedException("not implement");
        }
    }

    typedef Compute as (Method(info as Info) as String);

    class CharacteristicWrite {
        var characteristic as Characteristic;
        var status as Status;

        function initialize(c as Characteristic, s as Status) {
            characteristic = c;
            status = s;
        }

        function toString() as String {
            return "CharacteristicWrite(" + characteristic + "," + status + ")";
        }
    }

    class ConnectedStateChanged {
        var device as Device;
        var state as ConnectionState;

        function initialize(d as Device, s as ConnectionState) {
            device = d;
            state = s;
        }

        function toString() as String {
            return "ConnectedStateChanged(" + device + "," + state + ")";
        }
    }

    class ProfileRegister {
        var uuid as Uuid;
        var status as Status;

        function initialize(u as Uuid, s as Status) {
            uuid = u;
            status = s;
        }

        function toString() as String {
            return "ProfileRegister(" + uuid + "," + status + ")";
        }
    }

    class ScanResults {
        var iter as Iterator;

        function initialize(r as Iterator) {
            iter = r;
        }

        function toString() as String {
            return "ScanResults(" + iter + ")";
        }
    }

    class ScanStateChange {
        var scanState as ScanState;
        var status as Status;

        function initialize(s as ScanState, st as Status) {
            scanState = s;
            status = st;
        }

        function toString() as String {
            return "ScanStateChange(" + scanState + "," + status + ")";
        }
    }

}
