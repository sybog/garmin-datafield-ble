import Toybox.Activity;
import Toybox.Lang;
import Toybox.Test;

(:test)
function testScanCountdownGtZero(logger as Test.Logger) as Boolean {
    var scan = new $.Able.ScanState(1, (new Mock()).method(:turnOff));
    var r = scan.compute(Activity.getActivityInfo());
    return r == "1";
}

(:test)
function testScanCountsDownEqZero(logger as Test.Logger) as Boolean {
    var scan = new $.Able.ScanState(0, (new Mock()).method(:turnOff));
    var r = scan.compute(Activity.getActivityInfo());
    return r == "Timeout";
}

(:test)
function testScanTurnsToTimeoutAfterZero(logger as Test.Logger) as Boolean {
    var scan = new $.Able.ScanState(-1, (new Mock()).method(:turnOff));
    var r = scan.compute(Activity.getActivityInfo());
    return r == "Timeout";
}

class Mock {
    function turnOff() as Void {}
}