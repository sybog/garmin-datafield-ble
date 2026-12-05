import Toybox.Lang;
import Toybox.Activity;

module Able {
    const ON = true;
    const OFF = false;

    typedef TurnScan as Method(on as Boolean) as Void;    

    class Scanning {
        private var _countdown as Number;
        private var _turnScan as TurnScan;

        function initialize(countdown as Number, tf as TurnScan) {
            _countdown = countdown;
            _turnScan = tf;
        }

        function compute(info as Info) as String {
            if (_countdown == 0) {
                _turnScan.invoke(OFF);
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
