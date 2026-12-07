import Toybox.Activity;
import Toybox.Lang;
import Toybox.Test;

(:test)
function testScanCountdownGtZero(logger as Test.Logger) as Boolean {
    var scan = new $.Able.Scanning(1, (new Mock()).method(:onTimeout));
    var r = scan.compute(Activity.getActivityInfo());
    return (r as String).equals("1");
}

(:test)
function testScanCountsDownEqZero(logger as Test.Logger) as Boolean {
    var scan = new $.Able.Scanning(0, (new Mock()).method(:onTimeout));
    var r = scan.compute(Activity.getActivityInfo());
    return (r as String).equals("Timeout");
}

(:test)
function testScanTurnsToTimeoutAfterZero(logger as Test.Logger) as Boolean {
    var scan = new $.Able.Scanning(-1, (new Mock()).method(:onTimeout));
    var r = scan.compute(Activity.getActivityInfo());
    return (r as String).equals("Timeout");
}

class Mock {
    function onTimeout() as Void {}
}