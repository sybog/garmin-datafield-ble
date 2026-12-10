import Toybox.Activity;
import Toybox.BluetoothLowEnergy;
import Toybox.Lang;
import Toybox.Time;
import Toybox.WatchUi;

module Arc {
    typedef Compute as (Method(info as Info) as String);

    class DataField extends WatchUi.SimpleDataField {
        (:initialized)
        private var _compute as Compute;

        function initialize(label as String, compute as Compute) {
            SimpleDataField.initialize();
            me.label = label;
            _compute = compute;
        }

        function compute(info as Info) as Numeric or Duration or String or Null {
            return _compute.invoke(info);
        }
    }
}