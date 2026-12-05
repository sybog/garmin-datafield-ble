import Toybox.Activity;
import Toybox.Lang;
import Toybox.Test;

(:test)
function testScanCountdownGtZero(logger as Test.Logger) as Boolean {
    var scan = new $.Able.Scanning(1, (new Mock()).method(:turnTo));
    var r = scan.compute(Activity.getActivityInfo());
    return r == "1";
}

(:test)
function testScanCountsDownEqZero(logger as Test.Logger) as Boolean {
    var scan = new $.Able.Scanning(0, (new Mock()).method(:turnTo));
    var r = scan.compute(Activity.getActivityInfo());
    return r == "Timeout";
}

(:test)
function testScanTurnsToTimeoutAfterZero(logger as Test.Logger) as Boolean {
    var scan = new $.Able.Scanning(-1, (new Mock()).method(:turnTo));
    var r = scan.compute(Activity.getActivityInfo());
    return r == "Timeout";
}

class Mock {
    function turnTo(on as Boolean) as Void {}
}