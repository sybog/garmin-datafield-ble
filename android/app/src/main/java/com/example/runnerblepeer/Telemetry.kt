package com.example.runnerblepeer

// 手表写来的 14 字节帧（magic "RUN1"），布局与 source/runnerble_datafield.mc 完全一致：
//   [0..3] magic "RUN1" (52 55 4E 31)
//   [4]    心率 hr            bpm
//   [5..6] 配速 pace（大端）   秒/公里
//   [7]    步频 cadence        步/分(rpm)
//   [8..10]距离 distance（大端）米
//   [11..13]活动时间 time（大端）秒
data class Telemetry(
    val hr: Int,
    val paceSec: Int,
    val cadence: Int,
    val distM: Int,
    val timeSec: Int,
) {
    fun render(): String {
        val pace = if (paceSec > 0) "${paceSec / 60}:${"%02d".format(paceSec % 60)}/km" else "--:--/km"
        val dist = "%.2fkm".format(distM / 1000.0)
        val h = timeSec / 3600
        val m = (timeSec % 3600) / 60
        val s = timeSec % 60
        val time = "%d:%02d:%02d".format(h, m, s)
        return "HR   %3d bpm\nPace %s\nCad  %3d spm\nDist %s\nTime %s".format(hr, pace, cadence, dist, time)
    }

    companion object {
        // magic 不匹配即整帧丢弃（Fail Fast，不静默错位解析）
        fun decode(b: ByteArray): Telemetry? {
            if (b.size < 14) return null
            if (b[0] != 0x52.toByte() || b[1] != 0x55.toByte() ||
                b[2] != 0x4E.toByte() || b[3] != 0x31.toByte()
            ) return null
            fun u(i: Int) = b[i].toInt() and 0xFF
            return Telemetry(
                hr = u(4),
                paceSec = (u(5) shl 8) or u(6),
                cadence = u(7),
                distM = (u(8) shl 16) or (u(9) shl 8) or u(10),
                timeSec = (u(11) shl 16) or (u(12) shl 8) or u(13),
            )
        }
    }
}
