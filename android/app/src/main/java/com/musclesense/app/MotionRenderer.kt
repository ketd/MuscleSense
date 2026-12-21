package com.musclesense.app

import android.content.res.AssetManager
import android.opengl.GLES30.*
import android.view.Surface
import java.io.Closeable
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin

/** Upload once. At each frame, only two offsets, the interpolation weight and camera change. */
internal class MotionRenderer : Closeable {
    private val window = GraphicsWindow()
    private lateinit var clip: MotionClip
    private var stage = 0
    private var lighting = 0
    private var ground = 0
    private var orbit = 0
    private var projection = 0
    private var blend = 0
    private var boundKey = -1

    fun prepare(surface: Surface, assets: AssetManager, file: String): MotionClip {
        val (metadata, data) = decodeMotion(assets.mapScene(file))
        clip = metadata
        window.open(surface, antialias = true)

        stage = window.program(STAGE_VERTEX, STAGE_FRAGMENT)
        ground = glGetUniformLocation(stage, "ground")
        lighting = window.program(MOTION_VERTEX, MOTION_FRAGMENT)
        orbit = glGetUniformLocation(lighting, "orbit")
        projection = glGetUniformLocation(lighting, "projection")
        blend = glGetUniformLocation(lighting, "blend")

        val buffers = IntArray(1)
        glGenBuffers(1, buffers, 0)
        glBindBuffer(GL_ARRAY_BUFFER, buffers[0])
        glBufferData(GL_ARRAY_BUFFER, data.remaining(), data, GL_STATIC_DRAW)
        glBindBuffer(GL_ELEMENT_ARRAY_BUFFER, buffers[0])
        glVertexAttribPointer(0, 4, GL_UNSIGNED_BYTE, true, 4, clip.colorOffset)
        for (location in 0..4) glEnableVertexAttribArray(location)
        glDisable(GL_DITHER)
        check(glGetError() == GL_NO_ERROR)
        return clip
    }

    private fun bindKey(location: Int, key: Int) {
        val offset = clip.poseOffset + key * clip.poseStride
        glVertexAttribPointer(location, 3, GL_SHORT, false, 8, offset)
        glVertexAttribPointer(location + 1, 2, GL_BYTE, true, 8, offset + 6)
    }

    fun draw(width: Int, height: Int, view: MotionCamera, fraction: Float) {
        val yaw = Math.toRadians((clip.yaw + view.yaw).toDouble())
        val elevation = Math.toRadians((clip.elevation + view.tilt).coerceIn(-80f, 80f).toDouble())
        val c = cos(yaw).toFloat()
        val s = sin(yaw).toFloat()
        val ce = cos(elevation).toFloat()
        val se = sin(elevation).toFloat()
        val pixels = min(width, height) * view.zoom / clip.span
        val shiftX = view.shiftX * 2f
        val shiftY = -view.shiftY * 2f
        glViewport(0, 0, width, height)
        glClear(GL_DEPTH_BUFFER_BIT)
        glDisable(GL_DEPTH_TEST)
        glUseProgram(stage)
        // Project a soft contact shadow from the authored ground point, fading out below the floor.
        val x = clip.groundX * c - clip.groundZ * s
        val y = clip.floorY * ce - (clip.groundX * s + clip.groundZ * c) * se
        glUniform4f(
            ground, (1f + shiftX) * width * .5f + x * pixels, (1f + shiftY) * height * .5f + y * pixels,
            max(1f, pixels * clip.shadowRadius), se,
        )
        glDrawArrays(GL_TRIANGLES, 0, 3)

        glEnable(GL_DEPTH_TEST)
        glUseProgram(lighting)
        glUniform4f(orbit, c, s, ce, se)
        glUniform4f(projection, 2f * pixels / width, 2f * pixels / height, shiftX, shiftY)
        val key = clip.keyAt(fraction)
        val start = key.toInt()
        if (boundKey != start) {
            bindKey(1, start)
            bindKey(3, min(start + 1, clip.frames - 1))
            boundKey = start
        }
        glUniform1f(blend, key - start)
        glDrawElements(GL_TRIANGLES, clip.indices, GL_UNSIGNED_INT, clip.indexOffset)
        window.present()
    }

    override fun close() = window.close()
}

private const val STAGE_VERTEX = """#version 300 es
void main() {
    vec2 p = vec2(gl_VertexID == 1 ? 3.0 : -1.0, gl_VertexID == 2 ? 3.0 : -1.0);
    gl_Position = vec4(p, 0.0, 1.0);
}
"""

private const val STAGE_FRAGMENT = """#version 300 es
precision highp float;
uniform vec4 ground;
out vec4 color;
void main() {
    vec2 delta = (gl_FragCoord.xy - ground.xy) / ground.z;
    delta.y /= max(ground.w, 0.12);
    float d = dot(delta, delta);
    float shadow = (0.115 * exp(-3.4 * d) + 0.045 * exp(-1.4 * d)) * smoothstep(-0.03, 0.12, ground.w);
    color = vec4(vec3(244.0, 245.0, 247.0) / 255.0 - shadow, 1.0);
}
"""

private const val MOTION_VERTEX = """#version 300 es
layout(location=0) in vec4 material;
layout(location=1) in vec3 position0;
layout(location=2) in vec2 oct0;
layout(location=3) in vec3 position1;
layout(location=4) in vec2 oct1;
uniform vec4 orbit;
uniform vec4 projection;
uniform float blend;
out vec3 normal;
out vec4 albedo;

vec3 decode(vec2 e) {
    vec3 n = vec3(e, 1.0 - abs(e.x) - abs(e.y));
    if (n.z < 0.0) n.xy = (1.0 - abs(n.yx)) * (2.0 * step(vec2(0.0), n.xy) - 1.0);
    return normalize(n);
}
vec3 camera(vec3 v) {
    float depth = v.x * orbit.y + v.z * orbit.x;
    return vec3(v.x * orbit.x - v.z * orbit.y,
                v.y * orbit.z - depth * orbit.w,
                v.y * orbit.w + depth * orbit.z);
}
void main() {
    vec3 p = camera(mix(position0, position1, blend) / 16384.0);
    gl_Position = vec4(p.xy * projection.xy + projection.zw, -p.z * 0.25, 1.0);
    normal = camera(mix(decode(oct0), decode(oct1), blend));
    albedo = material;
}
"""

private const val MOTION_FRAGMENT = """#version 300 es
precision highp float;
in vec3 normal;
in vec4 albedo;
out vec4 color;
void main() {
    vec3 n = normalize(normal);
    float key = max(dot(n, normalize(vec3(-0.48, 0.73, 0.83))), 0.0);
    float fill = max(dot(n, normalize(vec3(0.85, 0.12, 0.43))), 0.0);
    float rim = pow(1.0 - clamp(n.z, 0.0, 1.0), 3.0);
    float gloss = pow(max(dot(n, normalize(vec3(-0.29, 0.42, 1.0))), 0.0), 29.0);
    float brightness = 0.42 + 0.53 * key + 0.17 * fill + 0.04 * max(n.z, 0.0);
    vec3 spec = vec3(0.90, 0.95, 1.0) * ((0.055 + 0.39 * albedo.a) * gloss + (0.09 + 0.18 * albedo.a) * rim);
    color = vec4(albedo.rgb * brightness + spec, 1.0);
}
"""
