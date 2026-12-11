import Toybox.Lang;
import Toybox.Activity;
import Toybox.BluetoothLowEnergy;

module Arc {
    typedef Find as (Method(it as Iterator) as ScanResult?);
    typedef ToPairing as (Method(r as ScanResult) as Void);
    typedef OnTimeout as (Method() as Void);

    class Scanning extends Delegate {
        (:initialized)
        private var _countdown as Number;
        (:initialized)
        private var _find as Find;
        (:initialized)
        private var _toPairing as ToPairing;
        (:initialized)
        private var _onTimeout as OnTimeout;

        function initialize(countdown as Number, f as Find, t as ToPairing, ot as OnTimeout) {
            Delegate.initialize();
            _countdown = countdown;
            _find = f;
            _toPairing = t;
            _onTimeout = ot;
        }

        function toString() as String {
            return "Scanning<" + hashCode() + ">";
        }

        function compute(info as Info) as String {
            if (_countdown <= 0) {
                _onTimeout.invoke();
                return "0";
            }

            var r = _countdown.toString();
            _countdown -= 1;
            return r;
        }

        function onScanResults(results as Iterator) as Void {
            var r = _find.invoke(results);

            if (r != null) {
                _toPairing.invoke(r);
            }
        }
    }
}
