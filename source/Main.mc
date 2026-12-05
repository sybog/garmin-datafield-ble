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

            var keeper = new Keeper();
            _view = new DataField("ABLE", keeper.method(:compute));
            var delegate = new Delegate(keeper.method(:onChanged));

            BluetoothLowEnergy.setDelegate(delegate);
            BluetoothLowEnergy.registerProfile(profile());
        }

        // onStart() is called on application start up
        function onStart(state as Dictionary?) as Void {}

        // onStop() is called when your application is exiting
        function onStop(state as Dictionary?) as Void {}

        // Return the initial view of your application here
        function getInitialView() as [Views] or [Views, InputDelegates] {
            return [_view];
        }
    }
}
