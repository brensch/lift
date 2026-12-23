package com.brensch.schlift.video

import android.media.Image
import android.media.MediaCodec
import android.media.MediaCodecInfo.CodecCapabilities
import android.media.MediaFormat
import android.media.MediaMuxer
import java.io.File

// / A square, silent H.264 video written a picture at a time: the
// / "schlift/video" channel (`lib/services/video_writer.dart`). Every call is
// / made on the one background queue.
class VideoWriter(
    private val file: File,
    private val side: Int,
    private val fps: Int,
) {
    private val muxer = MediaMuxer(file.path, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
    private val codec = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_VIDEO_AVC)
    private val info = MediaCodec.BufferInfo()
    private var track = -1
    private var frames = 0L

    init {
        val format =
            MediaFormat.createVideoFormat(MediaFormat.MIMETYPE_VIDEO_AVC, side, side).apply {
                setInteger(MediaFormat.KEY_COLOR_FORMAT, CodecCapabilities.COLOR_FormatYUV420Flexible)
                setInteger(MediaFormat.KEY_BIT_RATE, BIT_RATE)
                setInteger(MediaFormat.KEY_FRAME_RATE, fps)
                setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 1)
                // Nobody is watching yet: as fast as it can, not as it plays.
                setInteger(MediaFormat.KEY_PRIORITY, 1)
                setInteger(MediaFormat.KEY_OPERATING_RATE, FASTEST)
                setInteger(MediaFormat.KEY_COLOR_STANDARD, MediaFormat.COLOR_STANDARD_BT709)
                setInteger(MediaFormat.KEY_COLOR_RANGE, MediaFormat.COLOR_RANGE_LIMITED)
                setInteger(MediaFormat.KEY_COLOR_TRANSFER, MediaFormat.COLOR_TRANSFER_SDR_VIDEO)
            }
        codec.configure(format, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
        codec.start()
    }

    // / The next picture, in NV12: how bright each pixel is, a byte each,
    // / then the blue and red of each two by two.
    fun add(picture: ByteArray) {
        require(picture.size == side * side * 3 / 2) { "a picture of another size" }
        val input = nextInput()
        fill(requireNotNull(codec.getInputImage(input)) { "no picture to fill" }, picture)
        codec.queueInputBuffer(input, 0, picture.size, micros(frames++), 0)
        drain(wait = false)
    }

    fun finish() {
        codec.queueInputBuffer(nextInput(), 0, 0, micros(frames), MediaCodec.BUFFER_FLAG_END_OF_STREAM)
        drain(wait = true)
        muxer.stop()
        release()
    }

    fun cancel() {
        release()
        file.delete()
    }

    private fun release() {
        codec.release()
        muxer.release()
    }

    private fun micros(frame: Long) = frame * 1_000_000 / fps

    // / A buffer for the next picture: the encoder frees them as what it has
    // / made is taken from it.
    private fun nextInput(): Int {
        while (true) {
            val input = codec.dequeueInputBuffer(WAIT_US)
            if (input >= 0) return input
            drain(wait = false)
        }
    }

    // / What the encoder has made, into the file: all there is now or, to
    // / [wait], up to the end.
    private fun drain(wait: Boolean) {
        while (true) {
            val output = codec.dequeueOutputBuffer(info, if (wait) WAIT_US else 0)
            when {
                output == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                    track = muxer.addTrack(codec.outputFormat)
                    muxer.start()
                }

                output >= 0 -> {
                    // The stream's own header is in the track's format.
                    val header = info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG != 0
                    if (info.size > 0 && !header) {
                        muxer.writeSampleData(track, requireNotNull(codec.getOutputBuffer(output)), info)
                    }
                    codec.releaseOutputBuffer(output, false)
                    if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) return
                }

                output == MediaCodec.INFO_TRY_AGAIN_LATER && !wait -> {
                    return
                }
            }
        }
    }

    // / [picture] in the encoder's own buffer, whose rows may be longer, and
    // / whose blue and red may be apart or the other way round.
    private fun fill(
        image: Image,
        picture: ByteArray,
    ) {
        val (bright, blue, red) = image.planes
        for (y in 0 until side) {
            bright.buffer.position(y * bright.rowStride)
            bright.buffer.put(picture, y * side, side)
        }
        val paired = paired(blue, red)
        for (y in 0 until side / 2) {
            val from = (side + y) * side
            if (paired) {
                // The last red is past the end of the blue's buffer.
                blue.buffer.position(y * blue.rowStride)
                blue.buffer.put(picture, from, side - 1)
                red.buffer.put(y * red.rowStride + side - 2, picture[from + side - 1])
            } else {
                for (x in 0 until side / 2) {
                    blue.buffer.put(y * blue.rowStride + x * blue.pixelStride, picture[from + 2 * x])
                    red.buffer.put(y * red.rowStride + x * red.pixelStride, picture[from + 2 * x + 1])
                }
            }
        }
    }

    // / Whether each red is the byte after its blue, as in the picture: a
    // / byte put in one is then read in the other.
    private fun paired(
        blue: Image.Plane,
        red: Image.Plane,
    ): Boolean {
        if (blue.pixelStride != 2 || red.pixelStride != 2 || blue.rowStride != red.rowStride) return false
        return listOf<Byte>(1, 2).all {
            red.buffer.put(0, it)
            blue.buffer.get(1) == it
        }
    }

    private companion object {
        const val BIT_RATE = 12_000_000

        // / Pictures a second to ask the encoder to be ready for.
        const val FASTEST = 240
        const val WAIT_US = 10_000L
    }
}
