import Toybox.System;
import Toybox.Lang;

module Able {
    module Log {
        (:debug)
        function debug(msg as String) as Void {
            System.println("DEBUG:" + msg);
        }

        (:release)
        function debug(msg as String) as Void {
        }

        function info(msg as String) as Void {
            System.println("INFO : " + msg);
        }

        function warn(msg as String) as Void {
            System.println("WARN : " + msg);
        }
    }
}
