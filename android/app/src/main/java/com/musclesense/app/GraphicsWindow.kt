package com.musclesense.app

import android.content.res.AssetManager
import android.opengl.EGL14.*
import android.opengl.EGLExt.EGL_OPENGL_ES3_BIT_KHR
import android.opengl.GLES30.*
import android.view.Surface
import java.io.Closeable
import java.io.FileInputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.channels.FileChannel

/** A private EGL context, created, drawn and released on the same worker thread. */
internal class GraphicsWindow : Closeable {
    private val display = eglGetDisplay(EGL_DEFAULT_DISPLAY)
    private var context = EGL_NO_CONTEXT
    private var window = EGL_NO_SURFACE

    fun open(surface: Surface, antialias: Boolean = false) {
        val version = IntArray(2)
        check(eglInitialize(display, version, 0, version, 1))

        // Prefer MSAA for motion. Atlas color picking requires exact pixel values.
        val choices = if (antialias) intArrayOf(4, 2, 0) else intArrayOf(0)
        for (samples in choices) {
            val attributes = intArrayOf(
                EGL_SURFACE_TYPE, EGL_WINDOW_BIT, EGL_RENDERABLE_TYPE, EGL_OPENGL_ES3_BIT_KHR,
                EGL_RED_SIZE, 8, EGL_GREEN_SIZE, 8, EGL_BLUE_SIZE, 8, EGL_DEPTH_SIZE, 16,
                EGL_SAMPLE_BUFFERS, if (samples == 0) 0 else 1, EGL_SAMPLES, samples, EGL_NONE,
            )
            val configs = arrayOfNulls<android.opengl.EGLConfig>(1)
            if (!eglChooseConfig(display, attributes, 0, configs, 0, 1, IntArray(1), 0)) continue
            val config = configs[0] ?: continue
            context = eglCreateContext(
                display, config, EGL_NO_CONTEXT, intArrayOf(EGL_CONTEXT_CLIENT_VERSION, 3, EGL_NONE), 0,
            )
            if (context == EGL_NO_CONTEXT) continue
            window = eglCreateWindowSurface(display, config, surface, intArrayOf(EGL_NONE), 0)
            if (window != EGL_NO_SURFACE && eglMakeCurrent(display, window, window, context)) return
            releaseWindow()
        }
        error("No OpenGL ES 3.0 window available")
    }

    fun program(vertex: String, fragment: String): Int {
        val program = glCreateProgram()
        attachShader(program, GL_VERTEX_SHADER, vertex)
        attachShader(program, GL_FRAGMENT_SHADER, fragment)
        glLinkProgram(program)
        val status = IntArray(1)
        glGetProgramiv(program, GL_LINK_STATUS, status, 0)
        check(status[0] == GL_TRUE) { glGetProgramInfoLog(program) }
        glUseProgram(program)
        return program
    }

    private fun attachShader(program: Int, type: Int, source: String) {
        val shader = glCreateShader(type)
        glShaderSource(shader, source)
        glCompileShader(shader)
        val status = IntArray(1)
        glGetShaderiv(shader, GL_COMPILE_STATUS, status, 0)
        check(status[0] == GL_TRUE) { glGetShaderInfoLog(shader) }
        glAttachShader(program, shader)
        glDeleteShader(shader)
    }

    fun present() {
        check(glGetError() == GL_NO_ERROR && eglSwapBuffers(display, window))
    }

    private fun releaseWindow() {
        if (window != EGL_NO_SURFACE) eglDestroySurface(display, window)
        if (context != EGL_NO_CONTEXT) eglDestroyContext(display, context)
        window = EGL_NO_SURFACE
        context = EGL_NO_CONTEXT
    }

    override fun close() {
        if (display == EGL_NO_DISPLAY) return
        // Destroying the private context also releases its GPU buffers and programs.
        eglMakeCurrent(display, EGL_NO_SURFACE, EGL_NO_SURFACE, EGL_NO_CONTEXT)
        releaseWindow()
        eglTerminate(display)
        eglReleaseThread()
    }
}

// Map uncompressed assets in place. Offsets in the APK are absolute.
internal fun AssetManager.mapScene(file: String): ByteBuffer = openFd(file).use { asset ->
    FileInputStream(asset.fileDescriptor).use { stream ->
        stream.channel.map(FileChannel.MapMode.READ_ONLY, asset.startOffset, asset.length)
    }
}.order(ByteOrder.LITTLE_ENDIAN)
