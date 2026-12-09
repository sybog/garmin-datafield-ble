import Toybox.Activity;
import Toybox.BluetoothLowEnergy;
import Toybox.Lang;

module Arc {
    typedef Pair as (Method(r as ScanResult) as Device?);
    typedef GetName as (Method(it as ScanResult or Device) as String);
    typedef Write as (Method(b as ByteArray) as Void);
    typedef GetWrite as (Method(d as Device) as Write);
    typedef ToWrite as (Method(name as String, w as Write) as Phase);

    class Pairing extends Phase {
        (:initialized)
        private var _scanResult as ScanResult;
        (:initialized)
        private var _pair as Pair;
        (:initialized)
        private var _getName as GetName;
        (:initialized)
        private var _getWrite as GetWrite;
        (:initialized)
        private var _toWrite as ToWrite;

        (:initialized)
        private var _act as Compute;

        function initialize(
            r as ScanResult,
            p as Pair,
            gn as GetName,
            gw as GetWrite,
            w as ToWrite
        ) {
            Phase.initialize();
            _scanResult = r;
            _pair = p;
            _getName = gn;
            _getWrite = gw;
            _toWrite = w;
            _act = method(:start);
        }

        function compute(info as Info) as String {
            return _act.invoke(info);
        }

        function on(e as Event) as Phase {
            if (e instanceof ScanResults || e instanceof ProfileRegister) {
                return self;
            }

            if (
                e instanceof ConnectedStateChanged &&
                e.state == BluetoothLowEnergy.CONNECTION_STATE_CONNECTED
            ) {
                var name = _getName.invoke(_scanResult);
                var write = _getWrite.invoke(e.device);
                return _toWrite.invoke(name, write);
            }

            Log.warn("unhandled event: " + e.toString());
            return new Halt();
        }

        function start(info as Info) as String {
            _pair.invoke(_scanResult);
            _act = method(:pairing);
            return pairing(info);
        }

        function pairing(info as Info) as String {
            return "Pairing";
        }
    }
}
