import Toybox.Lang;
import Toybox.Test;

//! Unit tests for the RUN2 raw frame encoder. Build with `monkeyc -t` and run
//! the resulting prg through monkeydo.

(:test)
function testEncodeFrameIsEighteenBytes(logger as Test.Logger) as Boolean {
    var frame = BleProtocol.encodeFrame(120, 2.5, 170, 66000.0, 3661000);
    logger.debug("frame size = " + frame.size());
    // 18 bytes: fixed layout with 2 bytes of headroom under the 20-byte
    // requestWrite() hard cap.
    return frame.size() == 18;
}

(:test)
function testEncodeFrameStartsWithRun2Magic(logger as Test.Logger) as Boolean {
    var frame = BleProtocol.encodeFrame(null, null, null, null, null);
    logger.debug("magic = " + frame[0] + "," + frame[1] + "," + frame[2] + "," + frame[3]);
    return frame[0] == 0x52 && frame[1] == 0x55 && frame[2] == 0x4E && frame[3] == 0x32;
}

(:test)
function testEncodeFrameCarriesRawHrAndCadence(logger as Test.Logger) as Boolean {
    var frame = BleProtocol.encodeFrame(152, null, 88, null, null);
    logger.debug("hr = " + frame[4] + " cad = " + frame[5]);
    return frame[4] == 152 && frame[5] == 88;
}

(:test)
function testEncodeFrameSpeedIsBigEndianFloat32(logger as Test.Logger) as Boolean {
    // 2.5f is 0x40200000.
    var frame = BleProtocol.encodeFrame(null, 2.5, null, null, null);
    logger.debug(
        "speed = " + frame[6] + "," + frame[7] + "," + frame[8] + "," + frame[9]
    );
    return frame[6] == 0x40 && frame[7] == 0x20 && frame[8] == 0x00 && frame[9] == 0x00;
}

(:test)
function testEncodeFrameDistanceIsBigEndianFloat32(logger as Test.Logger) as Boolean {
    // 66000.5f = (1 + 59456/2^23) * 2^16, bits 0x4780E840.
    var frame = BleProtocol.encodeFrame(null, null, null, 66000.5, null);
    logger.debug(
        "dist = " + frame[10] + "," + frame[11] + "," + frame[12] + "," + frame[13]
    );
    return frame[10] == 0x47 && frame[11] == 0x80 && frame[12] == 0xE8 && frame[13] == 0x40;
}

(:test)
function testEncodeFrameTimerIsBigEndianMs(logger as Test.Logger) as Boolean {
    // 3661000 ms, 0x0037DCC8.
    var frame = BleProtocol.encodeFrame(null, null, null, null, 3661000);
    logger.debug(
        "timer = " + frame[14] + "," + frame[15] + "," + frame[16] + "," + frame[17]
    );
    return frame[14] == 0x00 && frame[15] == 0x37 && frame[16] == 0xDC && frame[17] == 0xC8;
}

(:test)
function testEncodeFrameNullsLandAsZero(logger as Test.Logger) as Boolean {
    // A missing sensor reads as 0 (and 0.0f as all-zero bits) in its slot.
    var frame = BleProtocol.encodeFrame(null, null, null, null, null);
    var i = 4;
    while (i < frame.size()) {
        if (frame[i] != 0) {
            logger.debug("slot " + i + " = " + frame[i]);
            return false;
        }
        i += 1;
    }
    return true;
}

(:test)
function testEncodeFrameTruncatesHrWiderThanItsSlot(logger as Test.Logger) as Boolean {
    // 0x1FF heart rate must land as 0xFF in its single byte.
    var frame = BleProtocol.encodeFrame(0x1FF, null, 0, null, 0);
    logger.debug("hr byte = " + frame[4]);
    return frame[4] == 0xFF;
}

(:test)
function testFloat32BitsKnownPatterns(logger as Test.Logger) as Boolean {
    // Spot-check against hand-derived IEEE754 patterns.
    var one = BleProtocol.float32Bits(1.0);
    var neg70 = BleProtocol.float32Bits(-70.0);
    var zero = BleProtocol.float32Bits(0.0);
    var dist = BleProtocol.float32Bits(66000.5);
    logger.debug(
        "one=" + one + " neg70=" + neg70 + " dist=" + dist
    );
    return one == 0x3F800000 && neg70 == -1031012352 && zero == 0 && dist == 0x4780E840;
}

(:test)
function testFloat32BitsRoundTripsThroughFormat(logger as Test.Logger) as Boolean {
    // The bit pattern of a power of two must carry exponent with zero
    // mantissa: 1024.0f = 0x44800000. Re-derive from the bits and compare.
    var bits = BleProtocol.float32Bits(1024.0);
    var biasedExp = (bits >> 23) & 0xFF;
    var mantissa = bits & 0x7FFFFF;
    logger.debug("exp = " + biasedExp + " mantissa = " + mantissa);
    return biasedExp == 127 + 10 && mantissa == 0;
}
