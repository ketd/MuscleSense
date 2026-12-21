#include <metal_stdlib>
using namespace metal;

// tools/atlas/prepare_atlas.py packs one 16-byte record per vertex.
struct Vertex {
    packed_float3 position;
    packed_char3 normal;
    uchar group;
};

struct VertexOut {
    float4 position [[position]];
    float3 normal;
    float3 albedo;
    uint muscle [[flat]];
};

struct Pixel {
    float4 color [[color(0)]];
    uint muscle [[color(1)]];
};

vertex VertexOut atlasVertex(uint id [[vertex_id]], const device Vertex *vertices [[buffer(0)]],
                             constant float4 &view [[buffer(1)]], constant uchar *roles [[buffer(2)]]) {
    const Vertex v = vertices[id];
    float c = cos(view.x);
    float s = sin(view.x);
    float3x3 rotation = float3x3(float3(c,0,-s), float3(0,1,0), float3(s,0,c));
    float3 p = rotation * float3(v.position);
    float4 clip = float4(p.x * view.w, p.y - view.y, 0, 1);
    clip.xy *= 2.0 / view.z;
    clip.z = 0.5 - p.z;
    if (v.group >= 43 && v.group <= 45) {
        clip.z += 0.035 * (1.0 - smoothstep(0.074, 0.098, abs(v.position.x)));
    }
    uchar role = roles[v.group];
    if (v.group == 4 && role == 2) clip.z -= 0.036;
    float3 base = v.group == 240 ? float3(.89,.87,.83) : float3(.74,.78,.83);
    if (role == 1 || role == 3) base = float3(1.0,.325,.145);
    if (role == 2) base = float3(1.0,.675,.195);
    // A muscle chosen in the index can be behind a superficial muscle.
    if (role == 3) clip.z = clip.z * 0.13;
    return {clip, rotation * (float3(v.normal) / 127.0), base, uint(v.group)};
}

fragment Pixel atlasFragment(VertexOut in [[stage_in]]) {
    float3 n = normalize(in.normal);
    float key = saturate(dot(n, normalize(float3(-0.48, 0.74, 0.80))));
    float fill = saturate(dot(n, normalize(float3(0.92, 0.4, 0.28))));
    float rim = pow(saturate(1.0 - n.z), 3.0);
    float light = 0.40 + 0.57 * key + 0.21 * fill + 0.06 * saturate(n.z);
    return {float4(in.albedo * light + 0.10 * rim, 1), in.muscle};
}
