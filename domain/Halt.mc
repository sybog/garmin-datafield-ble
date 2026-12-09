import Toybox.Activity;
import Toybox.Lang;

module Arc {
    class Halt extends Phase {
        function initialize() {
            Phase.initialize();
        }

        function compute(info as Info) as String {
            return "HALT";
        }

        function on(e as Event) as Phase {
            return self;
        }
    }
}
