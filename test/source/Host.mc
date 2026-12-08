import Toybox.Activity;
import Toybox.Application;
import Toybox.Time;
import Toybox.Lang;
import Toybox.WatchUi;

module Arc {
    class Host extends Application.AppBase {
        function initialize() {
            AppBase.initialize();
        }

        function onStart(state as Dictionary?) as Void {}

        function onStop(state as Dictionary?) as Void {}

        function getInitialView() as [Views] or [Views, InputDelegates] {
            return [new Blank()];
        }
    }

    class Blank extends WatchUi.SimpleDataField {
        function initialize() {
            SimpleDataField.initialize();
            me.label = "ARC";
        }

        function compute(info as Info) as Numeric or Duration or String or Null {
            return null;
        }
    }
}
