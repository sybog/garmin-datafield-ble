import Toybox.Lang;
import Toybox.Test;

//! Unit tests for the RUN1 frame encoder. Build with `monkeyc -t` and run the
//! resulting prg through monkeydo.

(:test)
function testEncodeFrameIsFourteenBytes(logger as Test.Logger) as Boolean {
    var frame = BleProtocol.encodeFrame(120, 300, 170, 66000, 3661);
    logger.debug("frame size = " + frame.size());
    return frame.size() == 14;
}

(:test)
function testEncodeFrameStartsWithRunMagic(logger as Test.Logger) as Boolean {
    var frame = BleProtocol.encodeFrame(0, 0, 0, 0, 0);
    logger.debug("magic = " + frame[0] + "," + frame[1] + "," + frame[2] + "," + frame[3]);
    return frame[0] == 0x52 && frame[1] == 0x55 && frame[2] == 0x4E && frame[3] == 0x31;
}

(:test)
function testEncodeFramePaceIsBigEndian(logger as Test.Logger) as Boolean {
    // 300 s/km is 0x012C.
    var frame = BleProtocol.encodeFrame(0, 300, 0, 0, 0);
    logger.debug("pace = " + frame[5] + "," + frame[6]);
    return frame[5] == 0x01 && frame[6] == 0x2C;
}

(:test)
function testEncodeFrameDistanceAndTimeAreBigEndian(logger as Test.Logger) as Boolean {
    // 0x010203 m and 0x040506 s.
    var frame = BleProtocol.encodeFrame(0, 0, 0, 0x010203, 0x040506);
    logger.debug("dist = " + frame[8] + "," + frame[9] + "," + frame[10]);
    return frame[8] == 0x01 && frame[9] == 0x02 && frame[10] == 0x03
        && frame[11] == 0x04 && frame[12] == 0x05 && frame[13] == 0x06;
}

(:test)
function testEncodeFrameTruncatesFieldsWiderThanTheirSlot(logger as Test.Logger) as Boolean {
    // 0x1FF heart rate must land as 0xFF in its single byte.
    var frame = BleProtocol.encodeFrame(0x1FF, 0, 0, 0, 0);
    logger.debug("hr byte = " + frame[4]);
    return frame[4] == 0xFF;
}

(:test)
function testPaceSecondsConvertsSpeed(logger as Test.Logger) as Boolean {
    // 2.0 m/s is 500 s/km.
    var pace = BleProtocol.paceSeconds(2.0);
    logger.debug("pace = " + pace);
    return pace == 500;
}

(:test)
function testPaceSecondsRejectsGpsNoise(logger as Test.Logger) as Boolean {
    var slow = BleProtocol.paceSeconds(0.05);
    var missing = BleProtocol.paceSeconds(null);
    logger.debug("slow = " + slow + " missing = " + missing);
    return slow == 0 && missing == 0;
}
