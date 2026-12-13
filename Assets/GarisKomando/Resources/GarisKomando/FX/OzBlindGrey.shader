// GarisKomando/BlindGrey: a gun's blind sectors (AttackRangeRings.BlindSectors.cs / .BlindFromGun.cs / .BlindClearer.cs) drawn so that the blind
// ground reads GREY on every ground: sand, rock, green grass, dark jungle soil, by day and at night.
// The blind sectors' mesh holds two kinds of vertices:
//   * the fill (a dark vertex colour, every channel under _FillMax): the blind ground. The ground under it (the camera's opaque copy, the
//     lit scene before the transparent passes) is darkened exactly as the plain overlay darkens it (x (1 - a), plus a x the vertex colour)
//     AND pulled toward a neutral grey of its own brightness, so it loses most of its colour: _DesatWarm of it on warm ground (sand, rock,
//     soil: the darkening alone already reads grey there), _DesatCool on green and blue ground (grass, jungle, the night's blue cast: a
//     darkening alone only gives a darker green). The grey keeps the ground's brightness, so the darkening is the same on every ground.
//     The pull follows the fill's alpha (a / _FullA: the burst, the fade behind the blocker, the ring's fade in and out).
//   * the side lines' dashes and the marks (pale colours): drawn exactly as GarisKomando/Overlay draws them.
// Premultiplied alpha (One, OneMinusSrcAlpha): the pull toward the grey is a correction added to the ground, so whatever was drawn on the
// ground before (water) keeps showing through as with the plain overlay. Depth tested as the ring (no depth write, pulled toward the camera):
// a building, a rock or a tree standing on the blind ground covers the grey.
// Needs the camera's opaque copy (on in every graphics preset's pipeline asset); the script draws with GarisKomando/Overlay (the plain darkening)
// when the copy or this shader is missing. Kept in builds by its Resources folder.
Shader "GarisKomando/BlindGrey"
{
    Properties
    {
        _Color ("Color", Color) = (1,1,1,1)
        [Enum(UnityEngine.Rendering.CompareFunction)] _ZTest ("ZTest", Float) = 4
        _FillMax ("Vertex colours with every channel under this are the grey fill", Range(0.01, 1)) = 0.2
        _FullA ("The fill's alpha at full strength (set by the script)", Range(0.01, 1)) = 0.38
        _DesatWarm ("Colour taken out at full strength: warm ground (sand, rock, soil)", Range(0, 1)) = 0.25
        _DesatCool ("Colour taken out at full strength: green and blue ground (grass, jungle, night)", Range(0, 1)) = 0.85
        _CoolHue0 ("Hue where the warm ground ends (0..1)", Range(0, 0.5)) = 0.075
        _CoolHue1 ("Hue where the green ground is fully in (0..1)", Range(0, 0.5)) = 0.11
    }
    SubShader
    {
        Tags { "RenderType"="Transparent" "Queue"="Transparent+48" "RenderPipeline"="UniversalPipeline" "IgnoreProjector"="True" }
        Pass
        {
            Blend One OneMinusSrcAlpha
            ZWrite Off
            ZTest [_ZTest]
            Offset -2, -4
            Cull Off
            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/DeclareOpaqueTexture.hlsl"
            CBUFFER_START(UnityPerMaterial)
            half4 _Color;
            float _FillMax, _FullA, _DesatWarm, _DesatCool, _CoolHue0, _CoolHue1;
            CBUFFER_END
            struct A { float4 pos : POSITION; half4 col : COLOR; };
            struct V { float4 pos : SV_POSITION; half4 col : COLOR; };
            V vert(A i) { V o; o.pos = TransformObjectToHClip(i.pos.xyz); o.col = i.col * _Color; return o; }

            float GreyLum(float3 c) { return dot(c, float3(0.2126, 0.7152, 0.0722)); }

            // 0..1: how green / blue (cool) a linear ground colour is; warm ground (sand, rock, soil: hue under _CoolHue0) and grey ground 0
            float Coolness(float3 lin)
            {
                float3 s = pow(max(lin, 1e-5), 1.0 / 2.2);
                float mx = max(s.r, max(s.g, s.b)), mn = min(s.r, min(s.g, s.b)), d = mx - mn;
                if (d < 1e-4) return 0.0;
                float sat = d / max(mx, 1e-5);
                float h;
                if (mx == s.r) h = (s.g - s.b) / d;
                else if (mx == s.g) h = (s.b - s.r) / d + 2.0;
                else h = (s.r - s.g) / d + 4.0;
                h = frac(h / 6.0 + 1.0);
                return smoothstep(0.03, 0.10, sat) * smoothstep(_CoolHue0, _CoolHue1, h) * (1.0 - smoothstep(0.72, 0.80, h));
            }

            float4 frag(V i) : SV_Target
            {
                float4 c = i.col;
                if (max(c.r, max(c.g, c.b)) > _FillMax) return float4(c.rgb * c.a, c.a);               // a dash or a mark: as GarisKomando/Overlay
                float a = saturate(c.a);
                float3 o = SampleSceneColor(GetNormalizedScreenSpaceUV(i.pos));                          // the lit ground under the fill
                float L = GreyLum(o);
                float f = saturate(a / max(_FullA, 1e-3));
                float desat = f * lerp(_DesatWarm, _DesatCool, Coolness(o));
                // the plain overlay's darkening (c x a over the ground x (1 - a)) + the pull of the darkened ground toward its own grey
                float3 src = c.rgb * a + (1.0 - a) * desat * (float3(L, L, L) - o);
                return float4(src, a);
            }
            ENDHLSL
        }
    }
    FallBack Off
}
