package com.example.runnerblepeer

import android.app.Activity
import android.graphics.Typeface
import android.os.Bundle
import android.widget.LinearLayout
import android.widget.TextView
import com.bleforemulator.AdvertiseCharacteristic
import com.bleforemulator.BLEBridge
import com.bleforemulator.BridgeEvent
import com.bleforemulator.EmulatorDetector

// 手机侧对端：作为 BLE peripheral，广播 NUS service，被手表(central)连接并接收其每秒写来的遥测帧。
// 走 BLEForEmulator 桥：模拟器里的本 app -> TCP(10.0.2.2:7877) -> macOS 菜单栏 App -> Mac 真实无线电 -> 真手表。
class MainActivity : Activity() {

    private lateinit var statusView: TextView
    private lateinit var dataView: TextView
    private lateinit var rawView: TextView

    private val bridge = BLEBridge()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContentView(buildUi())

        if (!EmulatorDetector.isEmulator()) {
            statusView.text = "本 app 面向 Android 模拟器 + BLEForEmulator；真机请改用原生 BLE peripheral"
            return
        }

        // 桥接回调在后台线程，统一 post 回主线程更新 UI
        bridge.onEvent = { ev -> runOnUiThread { handle(ev) } }
        bridge.onDisconnect = { runOnUiThread { statusView.text = "✗ Mac 桥接断开 (10.0.2.2:7877)" } }
        statusView.text = "连接 Mac 桥接…"
        bridge.connect()
    }

    private fun handle(ev: BridgeEvent) {
        when (ev) {
            is BridgeEvent.BridgeReady -> {
                statusView.text = "桥接就绪 (bt=${ev.bluetoothState}) · 广播中…"
                advertise()
            }

            is BridgeEvent.ConnectionRequestReceived ->
                statusView.text = "手表已连接 ✓ 等待数据…"

            is BridgeEvent.CharacteristicWriteReceived -> {
                val t = Telemetry.decode(ev.value)
                if (t != null) {
                    statusView.text = "手表已连接 ✓ 实时"
                    dataView.text = t.render()
                }
                rawView.text = "RAW(${ev.value.size}): " +
                    ev.value.joinToString(" ") { "%02x".format(it) }
            }

            is BridgeEvent.Disconnected -> {
                statusView.text = "手表断开 · 重新广播…"
                dataView.text = "—"
                advertise()
            }

            is BridgeEvent.BluetoothStateChanged ->
                statusView.text = "蓝牙状态: ${ev.state}"

            else -> {}
        }
    }

    private fun advertise() {
        bridge.startAdvertising(
            serviceUuids = listOf(SVC_UUID),
            localName = ADV_NAME,
            characteristics = listOf(
                AdvertiseCharacteristic(
                    serviceUuid = SVC_UUID,
                    characteristicUuid = CHR_UUID,
                    // 手表用 WRITE_TYPE_DEFAULT（带响应写），故给 write + writeWithoutResponse
                    properties = listOf("write", "writeWithoutResponse"),
                    permissions = listOf("writeable"),
                ),
            ),
        )
    }

    private fun buildUi(): LinearLayout {
        statusView = TextView(this).apply { textSize = 18f }
        dataView = TextView(this).apply {
            textSize = 28f
            typeface = Typeface.MONOSPACE
            setTextColor(0xFF1B5E20.toInt())
            setPadding(0, 40, 0, 40)
        }
        rawView = TextView(this).apply {
            textSize = 12f
            typeface = Typeface.MONOSPACE
            setTextColor(0xFF888888.toInt())
        }
        return LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(48, 48, 48, 48)
            addView(statusView)
            addView(dataView)
            addView(rawView)
        }
    }

    companion object {
        // 与手表侧 source/runnerble_datafield.mc 一致：NUS Service + RX(central 写)
        const val SVC_UUID = "6e400001-b5a3-f393-e0a9-e50e24dcca9e"
        const val CHR_UUID = "6e400002-b5a3-f393-e0a9-e50e24dcca9e"
        const val ADV_NAME = "GARMIN-PEER"
    }
}
