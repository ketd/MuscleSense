package com.musclesense.app

import android.content.res.AssetManager
import android.opengl.GLES30.*
import android.view.Surface
import java.io.Closeable
import java.nio.ByteBuffer
import kotlin.math.cos
import kotlin.math.sin

// All calls, including close(), must run on the same dedicated EGL thread.
internal class AtlasRenderer : Closeable {
    private val window = GraphicsWindow()
    private var indexCount = 0
    private var rotation = 0
    private var projection = 0

    private var centerY = 0
    private var primary = 0
    private var secondary = 0
    private var picking = 0
    private var xray = 0
    private val pixel = ByteBuffer.allocateDirect(4)

    fun prepare(surface: Surface, assets: AssetManager, model: BodyModel) {
        window.open(surface)
        val program = window.program(VERTEX, FRAGMENT)
        primary = glGetUniformLocation(program, "primaryIds")
        secondary = glGetUniformLocation(program, "secondaryIds")
        centerY = glGetUniformLocation(program, "centerY")
        picking = glGetUniformLocation(program, "picking")
        xray = glGetUniformLocation(program, "xray")
        rotation = glGetUniformLocation(program, "rotation")
        projection = glGetUniformLocation(program, "projection")

        uploadMesh(assets, model.atlasFile)
        glDisable(GL_DITHER)
        glEnable(GL_DEPTH_TEST)
        check(glGetError() == GL_NO_ERROR)
    }

    private fun uploadMesh(assets: AssetManager, file: String) {
        val data = assets.mapScene(file)
        val vertexCount = data.int
        indexCount = data.int
        check(vertexCount > 0 && indexCount > 0 && indexCount % 3 == 0)
        check(vertexCount * 16L + indexCount * 4L == data.remaining().toLong())

        val buffers = IntArray(2)
        glGenBuffers(2, buffers, 0)
        glBindBuffer(GL_ARRAY_BUFFER, buffers[0])
        glBufferData(GL_ARRAY_BUFFER, vertexCount * 16, data, GL_STATIC_DRAW)
        glVertexAttribPointer(0, 3, GL_FLOAT, false, 16, 0)
        glVertexAttribPointer(1, 3, GL_BYTE, true, 16, 12)
        glVertexAttribPointer(2, 1, GL_UNSIGNED_BYTE, false, 16, 15)
        for (location in 0..2) glEnableVertexAttribArray(location)

        data.position(8 + vertexCount * 16)
        glBindBuffer(GL_ELEMENT_ARRAY_BUFFER, buffers[1])
        glBufferData(GL_ELEMENT_ARRAY_BUFFER, indexCount * 4, data, GL_STATIC_DRAW)
    }

    private fun groups(location: Int, ids: List<Int>) {
        glUniform4i(location, ids.getOrElse(0) { 0 }, ids.getOrElse(1) { 0 },
            ids.getOrElse(2) { 0 }, ids.getOrElse(3) { 0 })
    }

    fun draw(
        width: Int,
        height: Int,
        view: AtlasView,
        primaryIds: List<Int>,
        secondaryIds: List<Int>,
        tap: AtlasTap?,
        reveal: Boolean,
    ): Int? {
        val angle = Math.toRadians(view.yaw.toDouble())
        val scale = 2f / view.height
        glViewport(0, 0, width, height)
        glUniform2f(rotation, cos(angle).toFloat(), sin(angle).toFloat())
        glUniform2f(projection, scale * height / width, scale)
        glUniform1f(centerY, view.centerY)
        groups(primary, primaryIds)
        groups(secondary, secondaryIds)

        // Draw a single ID pixel with the very same camera and depth test. This
        // back-buffer pass is never displayed. EGL's origin is bottom left.
        val picked = tap?.let {
            val x = (it.x * width).toInt().coerceIn(0, width - 1)
            val y = height - 1 - (it.y * height).toInt().coerceIn(0, height - 1)
            glEnable(GL_SCISSOR_TEST)
            glScissor(x, y, 1, 1)
            glClearColor(0f, 0f, 0f, 1f)
            glClear(GL_COLOR_BUFFER_BIT or GL_DEPTH_BUFFER_BIT)
            glUniform1i(xray, 0)
            glUniform1i(picking, 1)
            glDrawElements(GL_TRIANGLES, indexCount, GL_UNSIGNED_INT, 0)
            pixel.clear()
            glReadPixels(x, y, 1, 1, GL_RGBA, GL_UNSIGNED_BYTE, pixel)
            glDisable(GL_SCISSOR_TEST)
            pixel.get(0).toInt() and 255
        }

        glClearColor(244f / 255f, 245f / 255f, 247f / 255f, 1f)
        glClear(GL_COLOR_BUFFER_BIT or GL_DEPTH_BUFFER_BIT)
        glUniform1i(xray, if (reveal) 1 else 0)
        glUniform1i(picking, 0)
        glDrawElements(GL_TRIANGLES, indexCount, GL_UNSIGNED_INT, 0)
        window.present()
        return picked
    }

    override fun close() = window.close()
}

private const val VERTEX = """#version 300 es
layout(location=0) in vec3 position;
layout(location=1) in vec3 normal;
layout(location=2) in float groupId;
uniform vec2 rotation;
uniform vec2 projection;
uniform float centerY;
uniform bool xray;
uniform highp ivec4 primaryIds;
uniform highp ivec4 secondaryIds;
out vec3 surfaceNormal;
flat out int muscleGroup;
void main() {
    mat2 yaw = mat2(rotation.x, -rotation.y, rotation.y, rotation.x);
    vec2 xz = yaw * position.xz;
    gl_Position = vec4(projection * vec2(xz.x, position.y - centerY), -xz.y, 1.0);
    // Move only the central aponeurosis behind the rectus in the depth buffer.
    // The outer flanks retain their silhouette as the model rotates.
    bool fullBody = all(equal(secondaryIds, ivec4(0)));
    if ((fullBody || primaryIds.x == 42) && groupId >= 43.0 && groupId <= 45.0) {
        gl_Position.z += 0.035 * (1.0 - smoothstep(0.074, 0.098, abs(position.x)));
    }
    // The supraspinatus sits beneath other shoulder tissue. Reveal it
    // locally when the shoulder exercise is selected.
    if ((primaryIds.x == 2 || primaryIds.x == 4) && groupId == 4.0) gl_Position.z -= 0.036;
    // A list selection can be entirely behind other tissue. The ID pass
    // still uses natural depth, so the next tap picks the visible surface.
    if (xray && primaryIds.x == int(groupId)) gl_Position.z -= 0.55;
    surfaceNormal = normal;
    surfaceNormal.xz = yaw * normal.xz;
    muscleGroup = int(groupId);
}
"""

private const val FRAGMENT = """#version 300 es
precision highp float;
precision highp int;
in vec3 surfaceNormal;
flat in int muscleGroup;
uniform highp ivec4 primaryIds;
uniform highp ivec4 secondaryIds;
uniform bool picking;
out vec4 color;
void main() {
    if (picking) {
        color = vec4(float(muscleGroup) / 255.0, 0.0, 0.0, 1.0);
        return;
    }
    vec3 n = normalize(surfaceNormal);
    vec3 base = muscleGroup == 240 ? vec3(0.95, 0.92, 0.86) : vec3(0.76, 0.79, 0.84);
    if (muscleGroup == 241) base = vec3(0.83, 0.85, 0.87);
    if (muscleGroup == 242) base = vec3(0.69, 0.73, 0.78);
    if (muscleGroup > 0 && any(equal(primaryIds, ivec4(muscleGroup))))
        base = vec3(1.0, 0.34, 0.15);
    else if (muscleGroup > 0 && any(equal(secondaryIds, ivec4(muscleGroup))))
        base = vec3(1.0, 0.69, 0.22);
    float key = max(dot(n, normalize(vec3(-0.55, 0.75, 0.85))), 0.0);
    float fill = max(dot(n, normalize(vec3(0.75, 0.15, 0.55))), 0.0);
    float gloss = pow(max(dot(n, normalize(vec3(-0.34, 0.40, 1.0))), 0.0), 24.0);
    color = vec4(base * (0.43 + 0.51 * key + 0.16 * fill) + 0.08 * gloss, 1.0);
}
"""
