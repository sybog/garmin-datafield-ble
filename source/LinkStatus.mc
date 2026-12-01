import Toybox.Lang;

//! Link state reported by BleCentralDelegate.tick() to the UI layer.
module LinkStatus {

    const STATE_SCANNING = 0;
    const STATE_CONNECTED = 1;
    const STATE_TIMEOUT = 2;

    //! One state snapshot. The delegate caches a single instance per kind (the
    //! connected one is rebuilt only when a link comes up), so consumers can
    //! compare by object identity to spot a transition without re-decoding.
    class State {
        var kind as Number;
        var deviceName as String;

        function initialize(k as Number, name as String) {
            kind = k;
            deviceName = name;
        }
    }
}
