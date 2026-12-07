import Toybox.Lang;
import Toybox.Activity;

module Able {

    class Scanning {
        private var _countdown as Number;
        private var _onTimeout as OnTimeout;

        function initialize(countdown as Number, callback as OnTimeout) {
            _countdown = countdown;
            _onTimeout = callback;
        }

        function compute(info as Info) as String {
            if (_countdown == 0) {
                _onTimeout.invoke();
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
