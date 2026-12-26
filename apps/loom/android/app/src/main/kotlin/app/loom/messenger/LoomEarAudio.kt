package app.loom.messenger

import android.content.Context
import android.hardware.*
import android.media.*
import android.os.*

/** Only owns voice playback routes. WebRTC owns the call mode and loudspeaker. */
@Suppress("DEPRECATION")
internal class LoomEarAudio(context: Context) : SensorEventListener {
    private val audio = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
    private val sensors = context.getSystemService(Context.SENSOR_SERVICE) as SensorManager
    private val proximity = sensors.getDefaultSensor(Sensor.TYPE_PROXIMITY)
    private val power = context.getSystemService(Context.POWER_SERVICE) as PowerManager
    private val screen by lazy {
        val level = PowerManager.PROXIMITY_SCREEN_OFF_WAKE_LOCK
        if (proximity != null && power.isWakeLockLevelSupported(level))
            power.newWakeLock(level, "Loom:ear").apply { setReferenceCounted(false) }
        else null
    }
    private var voice = false
    private var call = false
    private var near = false
    private var watching = false
    private var routed = false
    private var previousMode = AudioManager.MODE_NORMAL
    private var previousSpeaker = false
    private val devices = object : AudioDeviceCallback() {
        override fun onAudioDevicesAdded(added: Array<out AudioDeviceInfo>) = refresh()
        override fun onAudioDevicesRemoved(removed: Array<out AudioDeviceInfo>) = refresh()
    }

    fun update(playing: Boolean, earpieceCall: Boolean) {
        if (voice != playing) {
            sensors.unregisterListener(this)
            near = false
            if (playing && proximity != null)
                sensors.registerListener(this, proximity, SensorManager.SENSOR_DELAY_NORMAL)
        }
        voice = playing
        call = earpieceCall
        if (watching != (voice || call)) {
            watching = !watching
            if (watching) audio.registerAudioDeviceCallback(devices, Handler(Looper.getMainLooper()))
            else audio.unregisterAudioDeviceCallback(devices)
        }
        refresh()
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
    override fun onSensorChanged(event: SensorEvent) {
        if (!voice) return
        near = event.values[0] < minOf(5f, event.sensor.maximumRange)
        refresh()
    }

    private fun refresh() {
        val outputs = audio.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
        val external = outputs.any { it.type in setOf(
            AudioDeviceInfo.TYPE_WIRED_HEADSET, AudioDeviceInfo.TYPE_WIRED_HEADPHONES,
            AudioDeviceInfo.TYPE_BLUETOOTH_A2DP, AudioDeviceInfo.TYPE_BLUETOOTH_SCO,
            AudioDeviceInfo.TYPE_USB_DEVICE, AudioDeviceInfo.TYPE_USB_HEADSET,
            AudioDeviceInfo.TYPE_BLE_HEADSET, AudioDeviceInfo.TYPE_HEARING_AID
        ) }
        val handset = !external && outputs.any { it.type == AudioDeviceInfo.TYPE_BUILTIN_EARPIECE }
        val want = handset && (call || (voice && near))
        if (want && !routed && audio.mode != AudioManager.MODE_IN_CALL) {
            previousMode = audio.mode
            previousSpeaker = audio.isSpeakerphoneOn
            routed = true
            voiceRoute = voice
            runCatching {
                if (voice) audio.mode = AudioManager.MODE_IN_COMMUNICATION
                if (Build.VERSION.SDK_INT >= 31) {
                    val ear = audio.availableCommunicationDevices.first { it.type == AudioDeviceInfo.TYPE_BUILTIN_EARPIECE }
                    check(audio.setCommunicationDevice(ear))
                } else audio.isSpeakerphoneOn = false
            }.onFailure { restore() }
        } else if (!want && routed) restore()
        runCatching {
            val lock = screen ?: return
            // Android blanks the display only while the sensor is covered.
            if (routed && !lock.isHeld) lock.acquire()
            if (!routed && lock.isHeld) lock.release()
        }
    }

    private var voiceRoute = false
    private fun restore() {
        routed = false
        if (Build.VERSION.SDK_INT >= 31) {
            runCatching {
                if (audio.communicationDevice?.type == AudioDeviceInfo.TYPE_BUILTIN_EARPIECE)
                    audio.clearCommunicationDevice()
            }
        } else if (voiceRoute) runCatching { audio.isSpeakerphoneOn = previousSpeaker }
        if (voiceRoute && audio.mode == AudioManager.MODE_IN_COMMUNICATION)
            runCatching { audio.mode = previousMode }
        voiceRoute = false
    }
}
