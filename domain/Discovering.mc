import Toybox.Lang;
import Toybox.Activity;
import Toybox.BluetoothLowEnergy;

module Arc {
    typedef Scan as (Method(on as Boolean) as Void);
    typedef Find as (Method(it as Iterator) as ScanResult?);
    typedef ToPair as (Method(r as ScanResult) as Phase);

    class Discovering extends Phase {
        (:initialized)
        private var _countdown as Number;
        (:initialized)
        private var _scan as Scan;
        (:initialized)
        private var _find as Find;
        (:initialized)
        private var _toPair as ToPair;
        (:initialized)
        private var _act as Compute;

        function initialize(countdown as Number, t as Scan, f as Find, p as ToPair) {
            Phase.initialize();
            _countdown = countdown;
            _scan = t;
            _find = f;
            _toPair = p;
            _act = method(:start);
        }

        function compute(info as Info) as String {
            return _act.invoke(info);
        }

        function on(e as Event) as Phase {
            if (e instanceof ScanStateChange || e instanceof ProfileRegister) {
                // TODO handle unsuccess status

                return self;
            }

            if (e instanceof ScanResults) {
                var r = _find.invoke(e.iter);

                if (r == null) {
                    return self;
                }

                return _toPair.invoke(r);
            }

            Log.warn("unhandled event: " + e.toString());
            return new Halt();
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
    }
}
