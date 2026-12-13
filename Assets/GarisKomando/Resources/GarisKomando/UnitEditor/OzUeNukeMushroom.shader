// (View/OzUeMushroom.cs; the levels' nuke keeps GarisKomando/Nuke and NukeFx as they are). Line for line the source's two shaders:
//  - vertex: each vertex pushed along its normal by a 3-octave simplex FBM of its own position x _NoiseScale (0.6 cap, 0.9 stem),
//    scrolling up with _NukeTime x 0.3; _Distortion 0.5, half of it on the stem. The noise reads the vertex in the source's
//    right-handed axes (z turned over), so the cloud is the same cloud, not its mirror image.
//  - fragment: lighting = view-space normal against a fixed (0.5, 1, 0.5) x 0.5 + 0.5; density = noise x 0.5 + 0.5;
//    decay = smoothstep(0.5, 1, _Progress); heat = density (1 - decay); lit smoke -> edge (crust, heat .3 .. .6) -> core (heat
//    .6 .. .9); emission (crust + 4 core)(1 - _Progress) added as colour x emission; alpha = the erosion smoothstep(1 - _Opacity,
//    1.2 - _Opacity, density), dropped under 0.01.
//  - blend: additive (SrcAlpha, One), both faces, no depth write, as the source drew it.
// Colours are LINEAR, set from C# with SetVector: the source's hex colours as its renderer handed them to the shader (sRGB to
// linear): core (1, 1, .604), edge (1, .246, 0), smoke .023. _Gain (C#: OzUeMushroom.DisplayMatch 1.63 x the night ease) makes our
// URP ACES show the colours the source's ACES showed (tools/colour_match.py) and keeps the hot parts over the bloom threshold
// (HDR: 2-10 x by day in the first 4 s). Queue Transparent+5: before the blast's smoke and sprites, as in the source (drawn first).
// No shadow, no fog, no motion vectors. In Resources so the player build carries it.
Shader "GarisKomando/UeNukeMushroom"
{
    Properties
    {
        _ColorCore ("Core (linear)", Vector) = (1, 1, 0.6038, 1)
        _ColorEdge ("Edge (linear)", Vector) = (1, 0.2462, 0, 1)
        _ColorSmoke ("Smoke (linear)", Vector) = (0.02315, 0.02315, 0.02315, 1)
        _NoiseScale ("Noise scale", Float) = 0.6
        _Distortion ("Distortion", Float) = 0.5
        _Opacity ("Opacity", Float) = 0.85
        _Progress ("Progress", Float) = 0
        _ShapeId ("Shape (0 cap, 1 stem)", Float) = 0
        _NukeTime ("Time", Float) = 0
        _Gain ("HDR gain (display match, night ease)", Float) = 1.63
        _Fade ("Fade (1.4: the stem goes first; the cap keeps 1)", Float) = 1
    }
    SubShader
    {
        Tags { "RenderType"="Transparent" "Queue"="Transparent+5" "RenderPipeline"="UniversalPipeline" "IgnoreProjector"="True" "ForceNoShadowCasting"="True" "PreviewType"="Sphere" }
        Pass
        {
            Name "UeNukeMushroom"
            Tags { "LightMode"="UniversalForward" }
            Blend SrcAlpha One
            ZWrite Off
            ZTest LEqual
            Cull Off
            HLSLPROGRAM
            #pragma target 3.5
            #pragma vertex vert
            #pragma fragment frag
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            CBUFFER_START(UnityPerMaterial)
            float4 _ColorCore, _ColorEdge, _ColorSmoke;
            float _NoiseScale, _Distortion, _Opacity, _Progress, _ShapeId, _NukeTime, _Gain, _Fade;
            CBUFFER_END

            float3 mod289(float3 x) { return x - floor(x * (1.0 / 289.0)) * 289.0; }
            float4 mod289(float4 x) { return x - floor(x * (1.0 / 289.0)) * 289.0; }
            float4 permute(float4 x) { return mod289(((x * 34.0) + 1.0) * x); }
            float4 taylorInvSqrt(float4 r) { return 1.79284291400159 - 0.85373472095314 * r; }
            float snoise(float3 v)
            {
                const float2 C = float2(1.0 / 6.0, 1.0 / 3.0);
                const float4 D = float4(0.0, 0.5, 1.0, 2.0);
                float3 i = floor(v + dot(v, C.yyy));
                float3 x0 = v - i + dot(i, C.xxx);
                float3 g = step(x0.yzx, x0.xyz);
                float3 l = 1.0 - g;
                float3 i1 = min(g.xyz, l.zxy);
                float3 i2 = max(g.xyz, l.zxy);
                float3 x1 = x0 - i1 + C.xxx;
                float3 x2 = x0 - i2 + C.yyy;
                float3 x3 = x0 - D.yyy;
                i = mod289(i);
                float4 p = permute(permute(permute(i.z + float4(0.0, i1.z, i2.z, 1.0)) + i.y + float4(0.0, i1.y, i2.y, 1.0)) + i.x + float4(0.0, i1.x, i2.x, 1.0));
                float n_ = 0.142857142857;
                float3 ns = n_ * D.wyz - D.xzx;
                float4 j = p - 49.0 * floor(p * ns.z * ns.z);
                float4 x_ = floor(j * ns.z);
                float4 y_ = floor(j - 7.0 * x_);
                float4 x = x_ * ns.x + ns.yyyy;
                float4 y = y_ * ns.x + ns.yyyy;
                float4 h = 1.0 - abs(x) - abs(y);
                float4 b0 = float4(x.xy, y.xy);
                float4 b1 = float4(x.zw, y.zw);
                float4 s0 = floor(b0) * 2.0 + 1.0;
                float4 s1 = floor(b1) * 2.0 + 1.0;
                float4 sh = -step(h, float4(0.0, 0.0, 0.0, 0.0));
                float4 a0 = b0.xzyw + s0.xzyw * sh.xxyy;
                float4 a1 = b1.xzyw + s1.xzyw * sh.zzww;
                float3 p0 = float3(a0.xy, h.x);
                float3 p1 = float3(a0.zw, h.y);
                float3 p2 = float3(a1.xy, h.z);
                float3 p3 = float3(a1.zw, h.w);
                float4 norm = taylorInvSqrt(float4(dot(p0, p0), dot(p1, p1), dot(p2, p2), dot(p3, p3)));
                p0 *= norm.x; p1 *= norm.y; p2 *= norm.z; p3 *= norm.w;
                float4 m = max(0.6 - float4(dot(x0, x0), dot(x1, x1), dot(x2, x2), dot(x3, x3)), 0.0);
                m = m * m;
                return 42.0 * dot(m * m, float4(dot(p0, x0), dot(p1, x1), dot(p2, x2), dot(p3, x3)));
            }
            float fbm(float3 x)
            {
                float v = 0.0, a = 0.5; float3 shift = float3(100.0, 100.0, 100.0);
                [unroll] for (int i = 0; i < 3; ++i) { v += a * snoise(x); x = x * 2.0 + shift; a *= 0.5; }
                return v;
            }
            float fbm5(float3 x)
            {
                float v = 0.0, a = 0.5; float3 shift = float3(100.0, 100.0, 100.0);
                [unroll] for (int i = 0; i < 5; ++i) { v += a * snoise(x); x = x * 2.0 + shift; a *= 0.5; }
                return v;
            }

            struct A { float4 pos : POSITION; float3 n : NORMAL; };
            struct V { float4 pos : SV_POSITION; float3 vn : TEXCOORD0; float noise : TEXCOORD1; float3 nc : TEXCOORD2; };

            V vert(A i)
            {
                V o;
                float3 nc = float3(i.pos.x, i.pos.y, -i.pos.z) * _NoiseScale;          // the source's axes (right-handed: z turned over)
                nc.y -= _NukeTime * 0.3;
                float n = fbm(nc);
                float disp = n * _Distortion;
                if (_ShapeId > 0.5) disp *= 0.5;
                float3 p = i.pos.xyz + i.n * disp;
                o.pos = TransformWorldToHClip(TransformObjectToWorld(p));
                o.vn = normalize(mul((float3x3)UNITY_MATRIX_V, TransformObjectToWorldNormal(i.n)));   // view space: x right, y up, z to the eye (as three's)
                o.noise = n;
                o.nc = nc;
                return o;
            }

            half4 frag(V i) : SV_Target
            {
                float3 vn = normalize(i.vn);
                float3 lightDir = normalize(float3(0.5, 1.0, 0.5));
                float lighting = dot(vn, lightDir) * 0.5 + 0.5;
                float fine = fbm5(i.nc * 3.0 + float3(0.0, -_NukeTime * 0.45, 0.0));
                float density = saturate((i.noise * 0.65 + fine * 0.45) * 0.5 + 0.5);
                float decay = smoothstep(0.5, 1.0, _Progress);
                float heat = density * (1.0 - decay);
                float3 color = _ColorSmoke.rgb * lighting;
                float crustFactor = smoothstep(0.3, 0.6, heat);
                color = lerp(color, _ColorEdge.rgb, crustFactor);
                float coreFactor = smoothstep(0.6, 0.9, heat);
                color = lerp(color, _ColorCore.rgb, coreFactor);
                float emission = (crustFactor * 1.6 + coreFactor * 8.0) * (1.0 - _Progress);
                color += color * emission;
                float alpha = smoothstep(1.0 - _Opacity, 1.0 - _Opacity + 0.2, density);
                alpha *= smoothstep(0.0, 0.4, abs(vn.z));
                alpha *= _Fade;
                clip(alpha - 0.01);
                return half4(color * _Gain, alpha);
            }
            ENDHLSL
        }
    }
    FallBack Off
}
