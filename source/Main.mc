import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;
import Toybox.Activity;
import Toybox.BluetoothLowEnergy;

module Able {
    class Main extends Application.AppBase {
        (:initialized)
        private var _state as State;
        (:initialized)
        private var _delegate as Delegate;

        function initialize() {
            AppBase.initialize();
        }

        // onStart() is called on application start up
        function onStart(state as Dictionary?) as Void {
            _state = new State();
            _delegate = new Delegate(
                _state.method(:onChanged),
                method(:scanning),
                method(:writing)
            );
            BluetoothLowEnergy.setDelegate(_delegate);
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

        function scanning(cb as OnTimeout) as Compute {
            return (new Scanning(30, cb)).method(:compute);
        }

        function writing(ch as Characteristic, name as String) as [Compute, OnWrite] {
            var w = new Writing(ch, name , method(:hello));
            return [w.method(:compute), w.method(:onWrite)];
        }

        function hello(info as Info) as ByteArray {
            return [0x41, 0x42, 0x4c, 0x45]b;
        }
    }
}
