package com.forgelinelabs.videoforge

import android.graphics.Bitmap
import android.media.*
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result
import java.io.ByteArrayOutputStream
import java.nio.ByteBuffer

class VideoProcessorChannel : FlutterPlugin, MethodCallHandler {

    private lateinit var channel: MethodChannel

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel = MethodChannel(binding.binaryMessenger, "com.forgelinelabs.videoforge/processor")
        channel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
    }

    override fun onMethodCall(call: MethodCall, result: Result) {
        Thread {
            try {
                when (call.method) {
                    "thumbnail" -> {
                        val path = call.argument<String>("path")!!
                        val maxWidth = call.argument<Int>("maxWidth") ?: 320
                        result.success(thumbnail(path, maxWidth))
                    }
                    "trim" -> {
                        val src = call.argument<String>("src")!!
                        val dst = call.argument<String>("dst")!!
                        val start = call.argument<Double>("start") ?: 0.0
                        val end = call.argument<Double>("end") ?: 0.0
                        trim(src, dst, start, end)
                        result.success(dst)
                    }
                    "compress" -> {
                        val src = call.argument<String>("src")!!
                        val dst = call.argument<String>("dst")!!
                        val quality = call.argument<Int>("quality") ?: 65
                        val removeAudio = call.argument<Boolean>("removeAudio") ?: false
                        compress(src, dst, quality, removeAudio)
                        result.success(dst)
                    }
                    "extractAudio" -> {
                        val src = call.argument<String>("src")!!
                        val dst = call.argument<String>("dst")!!
                        extractAudio(src, dst)
                        result.success(dst)
                    }
                    "remux" -> {
                        val src = call.argument<String>("src")!!
                        val dst = call.argument<String>("dst")!!
                        val removeAudio = call.argument<Boolean>("removeAudio") ?: false
                        remux(src, dst, removeAudio)
                        result.success(dst)
                    }
                    "speed" -> {
                        val src = call.argument<String>("src")!!
                        val dst = call.argument<String>("dst")!!
                        val factor = call.argument<Double>("factor") ?: 1.0
                        speed(src, dst, factor)
                        result.success(dst)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("PROCESSING_FAILED", e.message ?: "Unknown error", null)
            }
        }.start()
    }

    // ── Thumbnail ────────────────────────────────────────────────────────────

    private fun thumbnail(path: String, maxWidth: Int): ByteArray {
        val r = MediaMetadataRetriever()
        r.setDataSource(path)
        val bmp = r.getFrameAtTime(1_000_000L, MediaMetadataRetriever.OPTION_CLOSEST_SYNC)
            ?: r.getFrameAtTime(0L)
            ?: throw Exception("No frame found in video")
        r.release()
        val scale = if (bmp.width > maxWidth) maxWidth.toFloat() / bmp.width else 1f
        val w = (bmp.width * scale).toInt().coerceAtLeast(1)
        val h = (bmp.height * scale).toInt().coerceAtLeast(1)
        val scaled = Bitmap.createScaledBitmap(bmp, w, h, true)
        val out = ByteArrayOutputStream()
        scaled.compress(Bitmap.CompressFormat.JPEG, 80, out)
        return out.toByteArray()
    }

    // ── Trim (no re-encode, seek-based) ──────────────────────────────────────

    private fun trim(src: String, dst: String, startSec: Double, endSec: Double) {
        val ex = MediaExtractor()
        ex.setDataSource(src)
        val muxer = MediaMuxer(dst, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        val trackMap = mutableMapOf<Int, Int>()

        for (i in 0 until ex.trackCount) {
            val fmt = ex.getTrackFormat(i)
            val mime = fmt.getString(MediaFormat.KEY_MIME) ?: continue
            if (mime.startsWith("video/") || mime.startsWith("audio/")) {
                trackMap[i] = muxer.addTrack(fmt)
            }
        }

        muxer.start()
        val startUs = (startSec * 1_000_000).toLong()
        val endUs = (endSec * 1_000_000).toLong()

        for ((srcIdx, dstIdx) in trackMap) {
            ex.selectTrack(srcIdx)
            ex.seekTo(startUs, MediaExtractor.SEEK_TO_CLOSEST_SYNC)
            val buf = ByteBuffer.allocate(2 * 1024 * 1024)
            val info = MediaCodec.BufferInfo()
            while (true) {
                val sz = ex.readSampleData(buf, 0)
                if (sz < 0 || ex.sampleTime > endUs) break
                info.set(0, sz, ex.sampleTime - startUs, ex.sampleFlags)
                muxer.writeSampleData(dstIdx, buf, info)
                ex.advance()
            }
            ex.unselectTrack(srcIdx)
        }

        muxer.stop(); muxer.release(); ex.release()
    }

    // ── Compress (re-encode at lower bitrate via MediaCodec) ─────────────────

    private fun compress(src: String, dst: String, quality: Int, removeAudio: Boolean) {
        val ex = MediaExtractor()
        ex.setDataSource(src)

        var videoTrack = -1; var videoFmt: MediaFormat? = null
        var audioTrack = -1; var audioFmt: MediaFormat? = null

        for (i in 0 until ex.trackCount) {
            val fmt = ex.getTrackFormat(i)
            val mime = fmt.getString(MediaFormat.KEY_MIME) ?: continue
            if (mime.startsWith("video/") && videoTrack < 0) { videoTrack = i; videoFmt = fmt }
            if (mime.startsWith("audio/") && audioTrack < 0) { audioTrack = i; audioFmt = fmt }
        }
        ex.release()

        val vf = videoFmt ?: throw Exception("No video track found")
        val width = vf.getInteger(MediaFormat.KEY_WIDTH)
        val height = vf.getInteger(MediaFormat.KEY_HEIGHT)
        val fps = try { vf.getInteger(MediaFormat.KEY_FRAME_RATE) } catch (e: Exception) { 30 }

        // Target bitrate: scale from 8 Mbps at 1080p by quality and resolution
        val pixels = width.toLong() * height
        val baseBps = 8_000_000L
        val targetBps = (baseBps * (quality / 100.0) * (pixels.toDouble() / (1920 * 1080)))
            .toLong().coerceAtLeast(300_000L).coerceAtMost(20_000_000L)

        transcodeVideo(src, dst, width, height, fps, targetBps, removeAudio)
    }

    private fun transcodeVideo(
        src: String, dst: String,
        width: Int, height: Int, fps: Int,
        targetBps: Long, removeAudio: Boolean
    ) {
        // ── Encoder setup ───────────────────────────────────────────────────
        val encFmt = MediaFormat.createVideoFormat(MediaFormat.MIMETYPE_VIDEO_AVC, width, height).apply {
            setInteger(MediaFormat.KEY_BIT_RATE, targetBps.toInt())
            setInteger(MediaFormat.KEY_FRAME_RATE, fps)
            setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 2)
            setInteger(MediaFormat.KEY_COLOR_FORMAT, MediaCodecInfo.CodecCapabilities.COLOR_FormatSurface)
        }
        val encoder = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_VIDEO_AVC)
        encoder.configure(encFmt, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
        val encSurface = encoder.createInputSurface()
        encoder.start()

        // ── Decoder setup ────────────────────────────────────────────────────
        val exVideo = MediaExtractor()
        exVideo.setDataSource(src)
        var videoTrack = -1
        var videoFmt: MediaFormat? = null
        for (i in 0 until exVideo.trackCount) {
            val fmt = exVideo.getTrackFormat(i)
            val mime = fmt.getString(MediaFormat.KEY_MIME) ?: continue
            if (mime.startsWith("video/") && videoTrack < 0) { videoTrack = i; videoFmt = fmt }
        }
        exVideo.selectTrack(videoTrack)

        val decoder = MediaCodec.createDecoderByType(videoFmt!!.getString(MediaFormat.KEY_MIME)!!)
        decoder.configure(videoFmt, encSurface, null, 0)
        decoder.start()

        // ── Muxer setup ──────────────────────────────────────────────────────
        val muxer = MediaMuxer(dst, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        var muxerStarted = false
        var videoMuxTrack = -1
        var audioMuxTrack = -1

        // ── Audio pass-through ───────────────────────────────────────────────
        val exAudio: MediaExtractor?
        if (!removeAudio) {
            exAudio = MediaExtractor()
            exAudio.setDataSource(src)
            var aTrack = -1; var aFmt: MediaFormat? = null
            for (i in 0 until exAudio.trackCount) {
                val fmt = exAudio.getTrackFormat(i)
                val mime = fmt.getString(MediaFormat.KEY_MIME) ?: continue
                if (mime.startsWith("audio/") && aTrack < 0) { aTrack = i; aFmt = fmt }
            }
            if (aTrack >= 0 && aFmt != null) {
                audioMuxTrack = muxer.addTrack(aFmt)
                exAudio.selectTrack(aTrack)
            }
        } else {
            exAudio = null
        }

        // ── Transcode loop ───────────────────────────────────────────────────
        val TIMEOUT_US = 10_000L
        val decInfo = MediaCodec.BufferInfo()
        val encInfo = MediaCodec.BufferInfo()
        var inputDone = false
        var outputDone = false

        while (!outputDone) {
            // Feed input to decoder
            if (!inputDone) {
                val inIdx = decoder.dequeueInputBuffer(TIMEOUT_US)
                if (inIdx >= 0) {
                    val buf = decoder.getInputBuffer(inIdx)!!
                    val sz = exVideo.readSampleData(buf, 0)
                    if (sz < 0) {
                        decoder.queueInputBuffer(inIdx, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                        inputDone = true
                    } else {
                        decoder.queueInputBuffer(inIdx, 0, sz, exVideo.sampleTime, exVideo.sampleFlags)
                        exVideo.advance()
                    }
                }
            }

            // Pull output from decoder (renders to encSurface automatically)
            val decOutIdx = decoder.dequeueOutputBuffer(decInfo, TIMEOUT_US)
            if (decOutIdx >= 0) {
                val endOfStream = (decInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0
                decoder.releaseOutputBuffer(decOutIdx, true) // render to surface
                if (endOfStream) {
                    encoder.signalEndOfInputStream()
                }
            }

            // Pull encoded output from encoder
            val encOutIdx = encoder.dequeueOutputBuffer(encInfo, TIMEOUT_US)
            when {
                encOutIdx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                    videoMuxTrack = muxer.addTrack(encoder.outputFormat)
                    muxer.start()
                    muxerStarted = true
                }
                encOutIdx >= 0 -> {
                    val encBuf = encoder.getOutputBuffer(encOutIdx)!!
                    if (muxerStarted && encInfo.size > 0 &&
                        (encInfo.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG) == 0) {
                        muxer.writeSampleData(videoMuxTrack, encBuf, encInfo)
                    }
                    encoder.releaseOutputBuffer(encOutIdx, false)
                    if ((encInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) {
                        outputDone = true
                    }
                }
            }
        }

        // Write audio pass-through
        if (exAudio != null && audioMuxTrack >= 0) {
            val buf = ByteBuffer.allocate(1024 * 1024)
            val info = MediaCodec.BufferInfo()
            while (true) {
                val sz = exAudio.readSampleData(buf, 0)
                if (sz < 0) break
                info.set(0, sz, exAudio.sampleTime, exAudio.sampleFlags)
                muxer.writeSampleData(audioMuxTrack, buf, info)
                exAudio.advance()
            }
            exAudio.release()
        }

        decoder.stop(); decoder.release()
        encoder.stop(); encoder.release()
        encSurface.release()
        exVideo.release()
        muxer.stop(); muxer.release()
    }

    // ── Audio extraction ─────────────────────────────────────────────────────

    private fun extractAudio(src: String, dst: String) {
        val ex = MediaExtractor()
        ex.setDataSource(src)
        var aTrack = -1; var aFmt: MediaFormat? = null
        for (i in 0 until ex.trackCount) {
            val fmt = ex.getTrackFormat(i)
            val mime = fmt.getString(MediaFormat.KEY_MIME) ?: continue
            if (mime.startsWith("audio/") && aTrack < 0) { aTrack = i; aFmt = fmt }
        }
        if (aTrack < 0) throw Exception("No audio track found")
        ex.selectTrack(aTrack)
        val muxer = MediaMuxer(dst, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        val dstT = muxer.addTrack(aFmt!!)
        muxer.start()
        val buf = ByteBuffer.allocate(1024 * 1024)
        val info = MediaCodec.BufferInfo()
        while (true) {
            val sz = ex.readSampleData(buf, 0)
            if (sz < 0) break
            info.set(0, sz, ex.sampleTime, ex.sampleFlags)
            muxer.writeSampleData(dstT, buf, info)
            ex.advance()
        }
        muxer.stop(); muxer.release(); ex.release()
    }

    // ── Speed (PTS scaling via remux — changes pitch on audio) ──────────────

    private fun speed(src: String, dst: String, factor: Double) {
        val ex = MediaExtractor()
        ex.setDataSource(src)
        val muxer = MediaMuxer(dst, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        val trackMap = mutableMapOf<Int, Int>()
        for (i in 0 until ex.trackCount) {
            val fmt = ex.getTrackFormat(i)
            val mime = fmt.getString(MediaFormat.KEY_MIME) ?: continue
            if (mime.startsWith("video/") || mime.startsWith("audio/")) {
                ex.selectTrack(i)
                trackMap[i] = muxer.addTrack(fmt)
            }
        }
        muxer.start()
        val buf = ByteBuffer.allocate(2 * 1024 * 1024)
        val info = MediaCodec.BufferInfo()
        while (true) {
            val sz = ex.readSampleData(buf, 0)
            if (sz < 0) break
            val t = ex.sampleTrackIndex
            val dstT = trackMap[t] ?: run { ex.advance(); continue }
            val adjustedPts = (ex.sampleTime / factor).toLong()
            info.set(0, sz, adjustedPts, ex.sampleFlags)
            muxer.writeSampleData(dstT, buf, info)
            ex.advance()
        }
        muxer.stop(); muxer.release(); ex.release()
    }

    // ── Remux (copy tracks, optionally drop audio) ───────────────────────────

    private fun remux(src: String, dst: String, removeAudio: Boolean) {
        val ex = MediaExtractor()
        ex.setDataSource(src)
        val muxer = MediaMuxer(dst, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        val trackMap = mutableMapOf<Int, Int>()
        for (i in 0 until ex.trackCount) {
            val fmt = ex.getTrackFormat(i)
            val mime = fmt.getString(MediaFormat.KEY_MIME) ?: continue
            if (mime.startsWith("video/") || (!removeAudio && mime.startsWith("audio/"))) {
                ex.selectTrack(i)
                trackMap[i] = muxer.addTrack(fmt)
            }
        }
        muxer.start()
        val buf = ByteBuffer.allocate(2 * 1024 * 1024)
        val info = MediaCodec.BufferInfo()
        while (true) {
            val sz = ex.readSampleData(buf, 0)
            if (sz < 0) break
            val t = ex.sampleTrackIndex
            val dstT = trackMap[t] ?: run { ex.advance(); continue }
            info.set(0, sz, ex.sampleTime, ex.sampleFlags)
            muxer.writeSampleData(dstT, buf, info)
            ex.advance()
        }
        muxer.stop(); muxer.release(); ex.release()
    }
}
