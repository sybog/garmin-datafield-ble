import Toybox.Lang;
import Toybox.Activity;

module Able {
    typedef TurnOff as Method() as Void;

    class ScanState {
        private var _countdown as Number;
        private var _turnOff as TurnOff;

        function initialize(countdown as Number, tf as TurnOff) {
            _countdown = countdown;
            _turnOff = tf;
        }

        function compute(info as Activity.Info) as String {
            if (_countdown == 0) {
                _turnOff.invoke();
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
