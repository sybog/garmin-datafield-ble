import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;
import Toybox.Activity;

module Able {
    class Main extends Application.AppBase {
        (:initialized)
        private var _state as State;

        function initialize() {
            AppBase.initialize();

            _state = new State();

        }

        // onStart() is called on application start up
        function onStart(state as Dictionary?) as Void {
            var delegate = new Delegate(_state.method(:onChanged));
            BluetoothLowEnergy.setDelegate(delegate);
            BluetoothLowEnergy.registerProfile(profile());
            delegate.turnScan(true);
            
            var ss = state == null ? "" : state.toString();
            Log.debug("start " + ss);
        }

        // onStop() is called when your application is exiting
        function onStop(state as Dictionary?) as Void {
            var ss = state == null ? "" : state.toString();
            Log.debug("stop " + ss);
        }

        // Return the initial view of your application here
        function getInitialView() as [Views] or [Views, InputDelegates] {
            return [new DataField("ABLE", _state.method(:compute))];
        }
    }
}
