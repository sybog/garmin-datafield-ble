import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;
import Toybox.Activity;

module Able {
    class Main extends Application.AppBase {
        (:initialized)
        private var _view as Views;

        function initialize() {
            AppBase.initialize();

            var state = new State();
            _view = new DataField("ABLE", state.method(:compute));
            var delegate = new Delegate(state.method(:onChanged));

            BluetoothLowEnergy.setDelegate(delegate);
            BluetoothLowEnergy.registerProfile(profile());
            System.println("ABLE: register profile");
        }

        // onStart() is called on application start up
        function onStart(state as Dictionary?) as Void {
            var ss = state == null ? "" : state.toString();
            System.println("ABLE: start " + ss);
        }

        // onStop() is called when your application is exiting
        function onStop(state as Dictionary?) as Void {
            var ss = state == null ? "" : state.toString();
            System.println("ABLE: stop " + ss);
        }

        // Return the initial view of your application here
        function getInitialView() as [Views] or [Views, InputDelegates] {
            return [_view];
        }
    }
}
