package app.loom.messenger

import android.media.AudioFormat
import android.media.MediaCodec
import android.media.MediaDataSource
import android.media.MediaExtractor
import android.media.MediaFormat
import android.os.SystemClock
import java.io.ByteArrayOutputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder

/** Local AAC-LC fallback for WebViews without MP4 decoding. Never write plaintext. */
internal fun decodeVoiceAac(bytes: ByteArray, cancelled: () -> Boolean): ByteArray {
    val deadline = SystemClock.elapsedRealtime() + 10000
    val extractor = MediaExtractor()
    try {
        extractor.setDataSource(object : MediaDataSource() {
            override fun getSize() = bytes.size.toLong()
            override fun close() {}
            override fun readAt(position: Long, buffer: ByteArray, offset: Int, size: Int): Int {
                if (position !in 0L until getSize() || cancelled()) return -1
                val start = position.toInt()
                val n = minOf(size, bytes.size - start)
                bytes.copyInto(buffer, offset, start, start + n)
                return n
            }
        })
        val mime = MediaFormat.MIMETYPE_AUDIO_AAC
        val track = (0 until extractor.trackCount).first {
            extractor.getTrackFormat(it).getString(MediaFormat.KEY_MIME) == mime
        }
        extractor.selectTrack(track)
        val input = extractor.getTrackFormat(track)
        require(input.getInteger(MediaFormat.KEY_CHANNEL_COUNT) in 1..2)
        val codec = MediaCodec.createDecoderByType(mime)
        try {
            codec.configure(input, null, null, 0)
            codec.start()
            val info = MediaCodec.BufferInfo()
            val data = ByteArrayOutputStream()
            data.write(ByteArray(44))
            var eof = false
            var rate = 0
            var channels = 0
            while (!cancelled() && SystemClock.elapsedRealtime() < deadline) {
                val index = if (eof) -1 else codec.dequeueInputBuffer(5000)
                if (index >= 0) {
                    val size = extractor.readSampleData(checkNotNull(codec.getInputBuffer(index)), 0)
                    eof = size < 0
                    if (eof) codec.queueInputBuffer(index, 0, 0, 0L, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                    else {
                        codec.queueInputBuffer(index, 0, size, extractor.sampleTime, 0)
                        extractor.advance()
                    }
                }
                val out = codec.dequeueOutputBuffer(info, 5000)
                if (out < 0) continue
                if (info.size > 0) {
                    val format = codec.outputFormat
                    val hz = format.getInteger(MediaFormat.KEY_SAMPLE_RATE)
                    val count = format.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
                    require(hz in 8000..48000 && count in 1..2)
                    require(rate == 0 || (rate == hz && channels == count))
                    require(!format.containsKey(MediaFormat.KEY_PCM_ENCODING) ||
                        format.getInteger(MediaFormat.KEY_PCM_ENCODING) == AudioFormat.ENCODING_PCM_16BIT)
                    rate = hz
                    channels = count
                    require(info.size in 1..262144 && data.size() <= 12 * 1024 * 1024 - info.size)
                    val chunk = ByteArray(info.size)
                    checkNotNull(codec.getOutputBuffer(out)).get(chunk)
                    data.write(chunk)
                }
                codec.releaseOutputBuffer(out, false)
                if ((info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) {
                    require(data.size() > 44)
                    val wav = data.toByteArray()
                    val header = ByteBuffer.wrap(wav).order(ByteOrder.LITTLE_ENDIAN)
                    header.put("RIFF".toByteArray()).putInt(wav.size - 8).put("WAVEfmt ".toByteArray())
                    header.putInt(16).putShort(1).putShort(channels.toShort()).putInt(rate)
                    header.putInt(rate * channels * 2).putShort((channels * 2).toShort()).putShort(16)
                    header.put("data".toByteArray()).putInt(wav.size - 44)
                    return wav
                }
            }
            error("Decode timed out")
        } finally {
            codec.release()
        }
    } finally {
        extractor.release()
    }
}
