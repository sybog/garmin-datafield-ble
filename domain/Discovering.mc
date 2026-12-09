import Toybox.Lang;
import Toybox.Activity;
import Toybox.BluetoothLowEnergy;

module Arc {
    typedef Scan as (Method(on as Boolean) as Void);
    typedef Find as (Method(it as Iterator) as ScanResult?);
    typedef Pair as (Method(r as ScanResult) as Device?);
    typedef ToPairing as (Method(r as ScanResult) as Phase);

    class Discovering extends Phase {
        (:initialized)
        private var _countdown as Number;
        (:initialized)
        private var _scan as Scan;
        (:initialized)
        private var _find as Find;
        (:initialized)
        private var _pair as Pair;
        (:initialized)
        private var _toPairing as ToPairing;
        (:initialized)
        private var _act as Compute;

        function initialize(
            countdown as Number,
            s as Scan,
            f as Find,
            p as Pair,
            t as ToPairing
        ) {
            Phase.initialize();
            _countdown = countdown;
            _scan = s;
            _find = f;
            _pair = p;
            _toPairing = t;
            _act = method(:start);
        }

        function compute(info as Info) as String {
            return _act.invoke(info);
        }

        function on(e as Event) as Phase {
            if (isScanStateSuccess(e) || isProfileRegisterSuccess(e)) {
                return self;
            }

            if (e instanceof ScanResults) {
                var r = _find.invoke(e.iter);

                if (r == null || _pair.invoke(r) == null) {
                    return self;
                }

                _scan.invoke(false);
                return _toPairing.invoke(r);
            }

            throw new Lang.InvalidValueException("unhandled");
        }

        function start(info as Info) as String {
            _scan.invoke(true);
            _act = method(:countdown);
            return "Scanning";
        }

        function countdown(info as Info) as String {
            if (_countdown == 0) {
                _scan.invoke(false);
            }

            if (_countdown <= 0) {
                return "Timeout";
            }

            var r = _countdown.toString();
            _countdown -= 1;
            return r;
        }

        function isScanStateSuccess(e as Event) as Boolean {
            return e instanceof ScanStateChange && e.status == BluetoothLowEnergy.STATUS_SUCCESS;
        }

        function isProfileRegisterSuccess(e as Event) as Boolean {
            return e instanceof ProfileRegister && e.status == BluetoothLowEnergy.STATUS_SUCCESS;
        }
    }
}
