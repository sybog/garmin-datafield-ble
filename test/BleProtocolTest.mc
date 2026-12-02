import Toybox.Lang;
import Toybox.Test;

// Unit tests for the RUN1 frame encoder. Build with `monkeyc -t` and run the
// resulting prg through monkeydo.

(:test)
function testEncodeFrameIsTenBytes(logger as Test.Logger) as Boolean {
    var frame = BleProtocol.encodeRun1Frame(120, 2.5, 170, 66000.0, 3661000);
    logger.debug("frame size = " + frame.size());
    return frame.size() == BleProtocol.RUN1_FRAME_BYTES;
}

(:test)
function testEncodeFrameStartsWithR1Tag(logger as Test.Logger) as Boolean {
    var frame = BleProtocol.encodeRun1Frame(null, null, null, null, null);
    logger.debug("tag = " + frame[0] + "," + frame[1]);
    return frame[0] == 0x52 && frame[1] == 0x31;
}

(:test)
function testEncodeFrameCarriesRawHrAndCadence(logger as Test.Logger) as Boolean {
    var frame = BleProtocol.encodeRun1Frame(152, null, 88, null, null);
    logger.debug("hr = " + frame[2] + " cad = " + frame[3]);
    return frame[2] == 152 && frame[3] == 88;
}

(:test)
function testEncodeFrameSpeedIsBigEndianHundredths(logger as Test.Logger) as Boolean {
    // 2.5 m/s -> 250 ticks of 0.01 m/s -> 0x00FA.
    var frame = BleProtocol.encodeRun1Frame(null, 2.5, null, null, null);
    logger.debug("speed = " + frame[4] + "," + frame[5]);
    return frame[4] == 0x00 && frame[5] == 0xFA;
}

(:test)
function testEncodeFrameSpeedRoundsToNearestTick(logger as Test.Logger) as Boolean {
    // 3.456 m/s -> 345.6 ticks -> rounds up to 346 -> 0x015A.
    var frame = BleProtocol.encodeRun1Frame(null, 3.456, null, null, null);
    logger.debug("speed = " + frame[4] + "," + frame[5]);
    return frame[4] == 0x01 && frame[5] == 0x5A;
}

(:test)
function testEncodeFrameDistanceIsBigEndianWholeMeters(logger as Test.Logger) as Boolean {
    // 6553.4 m rounds to 6553 -> 0x1999.
    var frame = BleProtocol.encodeRun1Frame(null, null, null, 6553.4, null);
    logger.debug("dist = " + frame[6] + "," + frame[7]);
    return frame[6] == 0x19 && frame[7] == 0x99;
}

(:test)
function testEncodeFrameDistanceSaturatesBelowTheSentinel(logger as Test.Logger) as Boolean {
    // 66000 m is past the u16 range and must land on 65534, never on 0xFFFF.
    var frame = BleProtocol.encodeRun1Frame(null, null, null, 66000.0, null);
    logger.debug("dist = " + frame[6] + "," + frame[7]);
    return frame[6] == 0xFF && frame[7] == 0xFE;
}

(:test)
function testEncodeFrameTimerIsBigEndianWholeSeconds(logger as Test.Logger) as Boolean {
    // 3661000 ms -> 3661 s -> 0x0E4D.
    var frame = BleProtocol.encodeRun1Frame(null, null, null, null, 3661000);
    logger.debug("timer = " + frame[8] + "," + frame[9]);
    return frame[8] == 0x0E && frame[9] == 0x4D;
}

(:test)
function testEncodeFrameTimerRoundsHalfSecondUp(logger as Test.Logger) as Boolean {
    // 1500 ms -> 1.5 s -> 2.
    var frame = BleProtocol.encodeRun1Frame(null, null, null, null, 1500);
    logger.debug("timer = " + frame[8] + "," + frame[9]);
    return frame[8] == 0x00 && frame[9] == 0x02;
}

(:test)
function testEncodeFrameTimerSaturatesBelowTheSentinel(logger as Test.Logger) as Boolean {
    // 70000 s (19 h 26 m) is past the u16 range and must land on 65534.
    var frame = BleProtocol.encodeRun1Frame(null, null, null, null, 70000000);
    logger.debug("timer = " + frame[8] + "," + frame[9]);
    return frame[8] == 0xFF && frame[9] == 0xFE;
}

(:test)
function testEncodeFrameNullsLandAsSentinels(logger as Test.Logger) as Boolean {
    var frame = BleProtocol.encodeRun1Frame(null, null, null, null, null);
    var i = 2;
    while (i < frame.size()) {
        if (frame[i] != 0xFF) {
            logger.debug("slot " + i + " = " + frame[i]);
            return false;
        }
        i += 1;
    }
    return true;
}

(:test)
function testEncodeFrameHrOf255AliasesToNoData(logger as Test.Logger) as Boolean {
    // Documented aliasing: 255 bpm and 255 spm are out of human range, so the
    // u8 sentinel costs no live value. Pinned so a change here stays deliberate.
    var frame = BleProtocol.encodeRun1Frame(255, null, null, null, null);
    logger.debug("hr = " + frame[2] + " null = " + BleProtocol.U8_NULL);
    return frame[2] == BleProtocol.U8_NULL;
}
