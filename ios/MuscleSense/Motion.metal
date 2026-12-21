#include <metal_stdlib>
using namespace metal;

struct ViewParameters {
    float4 right, up, toward;  // right.w is the interpolation factor
    float4 framing;            // xy scale, zw translate
    float4 shadow;             // world-space centre and radius
};

inline float3 cameraSpace(float3 v, constant ViewParameters &view) {
    return float3(dot(v, view.right.xyz), dot(v, view.up.xyz), dot(v, view.toward.xyz));
}

struct StudioOut {
    float4 position [[position]];
    float2 uv;
    float2 floorDistance;
    float visibility;
};

// A soft pool of contact shading under the subject, fading out below the floor.
vertex StudioOut studioVertex(uint id [[vertex_id]], constant ViewParameters &view [[buffer(0)]]) {
    float2 uv = float2(id == 1 ? 3 : -1, id == 2 ? 3 : -1);
    float2 plane = (uv - view.framing.zw) / view.framing.xy;
    float2 floor = cameraSpace(view.shadow.xyz, view).xy;
    float r = max(view.shadow.w, .001);
    float pitch = view.toward.y;
    float2 distance = (plane - floor) / float2(r, r * max(pitch, .10));
    return {float4(uv, 1, 1), uv, distance, smoothstep(-.06, .04, pitch)};
}

fragment float4 studioFragment(StudioOut in [[stage_in]]) {
    float d = dot(in.floorDistance, in.floorDistance);
    float shadow = (.11 * exp(-2.6 * d) + .055 * exp(-.85 * d)) * in.visibility;
    float3 paper = float3(.958, .964, .973) + .012 * in.uv.y - .009 * dot(in.uv, in.uv);
    return float4(paper - shadow, 1);
}

struct MotionSample {
    packed_short3 position;
    packed_char2 normal;
};

inline float3 decodeNormal(char2 raw) {
    float2 p = float2(raw) / 127.f;
    float3 n = float3(p, 1 - abs(p.x) - abs(p.y));
    if (n.z < 0) n.xy = (1 - abs(n.yx)) * select(float2(-1), float2(1), p >= 0);
    return normalize(n);
}

struct MotionOut {
    float4 position [[position]];
    float3 normal;
    float4 surface;
};

vertex MotionOut motionVertex(uint i [[vertex_id]], constant ViewParameters &view [[buffer(0)]],
                              const device uchar4 *colors [[buffer(1)]],
                              const device MotionSample *a [[buffer(2)]],
                              const device MotionSample *b [[buffer(3)]]) {
    float t = view.right.w;
    float3 world = mix(float3(a[i].position), float3(b[i].position), t) * (1.f / 16384);
    float3 n = mix(decodeNormal(a[i].normal), decodeNormal(b[i].normal), t);
    float3 p = cameraSpace(world, view);
    return {float4(p.xy * view.framing.xy + view.framing.zw, .5 - p.z * .125, 1),
            cameraSpace(n, view), float4(colors[i]) / 255.f};
}

fragment float4 motionFragment(MotionOut in [[stage_in]]) {
    float3 n = normalize(in.normal);
    float3 light = normalize(float3(-.50, .73, .82));
    float key = saturate(dot(n, light));
    float fill = saturate(dot(n, normalize(float3(.88, .36, .33))));
    float rim = pow(saturate(1 - abs(n.z)), 3.f);
    float gloss = in.surface.w;
    float spec = pow(saturate(dot(n, normalize(light + float3(0,0,1)))), mix(19.f, 52.f, gloss));
    float diffuse = .43 + .53 * key + .20 * fill + .045 * saturate(n.z);
    float3 color = in.surface.rgb * diffuse + (.032 + .35 * gloss) * spec;
    color += float3(.84, .90, 1) * rim * (.085 + .10 * gloss);
    return float4(color, 1);
}
