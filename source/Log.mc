import Toybox.System;
import Toybox.Lang;

module Able {
    module Log {
        function debug(msg as String) as Void {
            System.println(msg);
        }
        function info(msg as String) as Void {
            System.println(msg);
        }
    }
}
