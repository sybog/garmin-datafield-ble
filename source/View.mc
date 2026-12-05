import Toybox.Activity;
import Toybox.BluetoothLowEnergy;
import Toybox.Lang;
import Toybox.Time;
import Toybox.WatchUi;

module Able {
    class DataField extends WatchUi.SimpleDataField {
        (:initialized)
        private var _compute as Compute;

        function initialize(label as String, compute as Compute) {
            SimpleDataField.initialize();
            me.label = label;
            _compute = compute;
        }

        function compute(info as Activity.Info) as Numeric or Duration or String or Null {
            return _compute.invoke(info);
        }
    }
}