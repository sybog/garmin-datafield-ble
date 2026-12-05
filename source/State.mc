import Toybox.Activity;
import Toybox.Lang;

module Able {
    typedef Compute as (Method(info as Info) as String);

    typedef Set as (Method(v as String or Compute) as Void);

    class State {
        private var _value as String or Compute = "Initialized";

        function compute(info as Info) as String {
            switch (_value) {
                case instanceof String:
                    return _value as String;
                default:
                    return (_value as Compute).invoke(info);
            }
        }

        function onChanged(value as String or Compute) as Void {
            _value = value;
        }
    }
}
