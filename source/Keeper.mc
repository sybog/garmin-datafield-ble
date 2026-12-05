import Toybox.Activity;
import Toybox.Lang;

module Able {
    typedef Compute as (Method(info as Activity.Info) as String);

    typedef Set as (Method(state as String or Compute) as Void);

    class Keeper {
        private var _current as String or Compute = "Initialized";

        function compute(info as Activity.Info) as String {
            switch (_current) {
                case instanceof String:
                    return _current as String;
                default:
                    return (_current as Compute).invoke(info);
            }
        }

        function onChanged(state as String or Compute) as Void {
            _current = state;
        }
    }
}
