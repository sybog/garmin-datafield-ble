import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;
import Toybox.Activity;

module Able {
    class Main extends Application.AppBase {
        (:initialized)
        private var _state as State;
        (:initialized)
        private var _delegate as Delegate;

        function initialize() {
            AppBase.initialize();
            _state = new State();
            _delegate = new Delegate(_state.method(:onChanged));
            BluetoothLowEnergy.setDelegate(_delegate);
        }

        // onStart() is called on application start up
        function onStart(state as Dictionary?) as Void {
            _delegate.onStart();

            var ss = state == null ? "" : state.toString();
            Log.debug("start " + ss);
        }

        // onStop() is called when your application is exiting
        function onStop(state as Dictionary?) as Void {
            _delegate.onStop();

            var ss = state == null ? "" : state.toString();
            Log.debug("stop " + ss);
        }

        // Return the initial view of your application here
        function getInitialView() as [Views] or [Views, InputDelegates] {
            return [new DataField("ABLE", _state.method(:compute))];
        }
    }
}
