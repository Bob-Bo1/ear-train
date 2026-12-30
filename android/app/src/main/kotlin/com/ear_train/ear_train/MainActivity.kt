package com.ear_train.ear_train

import android.Manifest
import android.content.pm.PackageManager
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var pending: MethodChannel.Result? = null
    @Volatile private var recorder: AudioRecord? = null
    private var samples = IntArray(240000)
    @Volatile private var size = 0

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        MethodChannel(engine.dartExecutor.binaryMessenger, "ear/voice").setMethodCallHandler { call, reply ->
            when(call.method) {
                "start" -> {
                    if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED) begin(reply)
                    else {
                        pending = reply
                        requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), 765)
                    }
                }
                "stop" -> {
                    pending?.error("cancel", "cancel", null)
                    pending = null
                    closeMic()
                    reply.success(samples.copyOf(size))
                    size = 0
                }
                else -> reply.notImplemented()
            }
        }
    }
    override fun onRequestPermissionsResult(code: Int, permissions: Array<out String>, results: IntArray) {
        super.onRequestPermissionsResult(code, permissions, results)
        if(code != 765) return
        val result = pending ?: return
        pending = null
        if(results.firstOrNull() == PackageManager.PERMISSION_GRANTED) begin(result)
        else result.error("permission","microphone",null)
    }
    @Suppress("MissingPermission")
    private fun begin(reply: MethodChannel.Result) {
        closeMic()
        try {
            val mono = AudioFormat.CHANNEL_IN_MONO
            val pcm = AudioFormat.ENCODING_PCM_16BIT
            val mic = AudioRecord(MediaRecorder.AudioSource.MIC,16000,mono,pcm,
                maxOf(8192, AudioRecord.getMinBufferSize(16000,mono,pcm)))
            recorder = mic
            size = 0
            val buffer = IntArray(240000)
            samples = buffer
            mic.startRecording()
            check(mic.recordingState == AudioRecord.RECORDSTATE_RECORDING)
            Thread {
                val chunk = ShortArray(1024)
                var i = 0
                while(recorder === mic && i < buffer.size) {
                    val count = runCatching { mic.read(chunk,0,chunk.size) }.getOrDefault(-1)
                    if(count <= 0 || recorder !== mic) break
                    for(j in 0 until minOf(count,buffer.size-i)) buffer[i++] = chunk[j].toInt()
                    if(recorder === mic) size = i
                }
            }.start()
            reply.success(null)
        } catch(e: Exception) {
            closeMic()
            reply.error("audio",e.message,null)
        }
    }
    private fun closeMic() {
        val mic = recorder ?: return
        recorder = null
        runCatching { mic.stop() }
        mic.release()
    }
    override fun onStop() {
        closeMic()
        super.onStop()
    }
}
