// GarisKomando/UeFloor: the Unit editor playground's code-drawn floor (1.2 item 6, View/OzUeFloor.cs; owner 6, 6b; spec section 8, E213):
// one large flat quad at y 0 under the 320 x 200 m field, drawn with one of the ten line styles of OzUeFloorStyles.hlsl in world
// metres (the lines pan, zoom and turn with the camera; one device pixel wide at any zoom), the style's slow light effect, the
// prototype's vignette and far-edge haze. It receives the sun's shadows (the floor x _UeShadowK in shadow, spec 8.6) so the units
// stand on it, writes depth, draws before the other opaque objects, has no fog. Its colour is worked out in display colour (as the
// prototype's canvas) and handed to the post chain through OzUeGradeInverse.hlsl, so the screen shows the design colours.
// Every _Ue* value is set by the script each frame. Kept in builds by its Resources folder (loaded with Resources.Load<Shader>).
Shader "GarisKomando/UeFloor"
{
    Properties
    {
        [HideInInspector] _UeStyleIdx ("Style 0..11", Float) = 0
        [HideInInspector] _UeBase ("Floor (sRGB)", Vector) = (0.02, 0.035, 0.059, 1)
        [HideInInspector] _UeTint ("Middle light (sRGB)", Vector) = (0.5, 0.69, 0.92, 1)
        [HideInInspector] _UeHi ("Motion highlight (sRGB)", Vector) = (0.66, 0.83, 1, 1)
        [HideInInspector] _UeC1 ("Lines 1 (sRGB)", Vector) = (0.37, 0.56, 0.78, 1)
        [HideInInspector] _UeC2 ("Lines 2 (sRGB)", Vector) = (0.5, 0.69, 0.92, 1)
        [HideInInspector] _UeC3 ("Lines 3 (sRGB)", Vector) = (0.66, 0.83, 1, 1)
        [HideInInspector] _UeOpts ("Lines on, motion on", Vector) = (1, 1, 0, 0)
        [HideInInspector] _UeTime ("Motion time (s)", Float) = 3
        [HideInInspector] _UeMotionA ("Motion A", Vector) = (0, 0, 0, 0)
        [HideInInspector] _UeMotionB ("Motion B", Vector) = (0, 0, 0, 0)
        [HideInInspector] _UeMouse ("Floor point under the mouse (X, Z, on)", Vector) = (0, 0, 0, 0)
        [HideInInspector] _UeHaze ("Far edge row, band, on (field fractions)", Vector) = (0, 0, 0, 0)
        [HideInInspector] _UeField ("Field on the screen (x, y from the top, w, h: screen fractions)", Vector) = (0, 0, 1, 1)
        [HideInInspector] _UeCentre ("Free field centre (field fractions)", Vector) = (0.5, 0.5, 0, 0)
        [HideInInspector] _UeContourStep ("Topographic contour step", Float) = 0.0158
        _UeShadowK ("Floor brightness in shadow", Range(0, 1)) = 0.65
        [HideInInspector] _UeGradeA ("Post: exposure, contrast, saturation, chain", Vector) = (1, 1, 1, 0)
        [HideInInspector] _UeGradeB ("Post: white balance LMS", Vector) = (1, 1, 1, 0)
        [HideInInspector] _UeGradeC ("Post: colour filter", Vector) = (1, 1, 1, 0)
        [HideInInspector] _UeVig1 ("Post vignette colour, roundness", Vector) = (0, 0, 0, 1)
        [HideInInspector] _UeVig2 ("Post vignette centre, intensity x 3, smoothness x 5", Vector) = (0.5, 0.5, 0, 1)
    }
    SubShader
    {
        Tags { "RenderType"="Opaque" "Queue"="Geometry-100" "RenderPipeline"="UniversalPipeline" "IgnoreProjector"="True" }

        HLSLINCLUDE
        #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
        CBUFFER_START(UnityPerMaterial)
            float  _UeStyleIdx;
            float4 _UeBase, _UeTint, _UeHi, _UeC1, _UeC2, _UeC3;
            float4 _UeOpts;
            float  _UeTime;
            float4 _UeMotionA, _UeMotionB, _UeMouse, _UeHaze, _UeField, _UeCentre;
            float  _UeContourStep;
            float  _UeShadowK;
            float4 _UeGradeA, _UeGradeB, _UeGradeC, _UeVig1, _UeVig2;
        CBUFFER_END
        ENDHLSL

        Pass
        {
            Name "UeFloor"
            Tags { "LightMode"="UniversalForward" }
            ZWrite On
            Cull Off
            HLSLPROGRAM
            #pragma target 3.5
            #pragma vertex vert
            #pragma fragment frag
            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE _MAIN_LIGHT_SHADOWS_SCREEN
            #pragma multi_compile_fragment _ _SHADOWS_SOFT _SHADOWS_SOFT_LOW _SHADOWS_SOFT_MEDIUM _SHADOWS_SOFT_HIGH
            #pragma multi_compile _ _ADDITIONAL_LIGHTS                              // 1.5 ue_dust_night: the lamps' lights on the floor (at night only)
            #pragma multi_compile _ _CLUSTER_LIGHT_LOOP
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"
            #include "OzUeFloorStyles.hlsl"
            #include "Assets/GarisKomando/Shaders/OzCloudShadow.hlsl"                     // cloud_shadows_visible (1.5): drifting cloud shadows on the light floors (globals; strength 0 = none: the dark floors, every other scene)
            #include "OzUeGradeInverse.hlsl"
            float4 _OZUeNight;                                                      // 1.5 ue_dust_night (View/OzUeNight.cs): rgb = the floor's night multiply (linear), a = NightGrade.NightK (0: the day floor as before)
            float4 _OZUeNightPool;                                                  // x = the lamps' real lights on the floor at night (x the floor colour, as the levels' ground)

            struct A { float4 positionOS : POSITION; };
            struct V { float4 positionCS : SV_POSITION; float3 positionWS : TEXCOORD0; };

            V vert(A i)
            {
                V o;
                o.positionWS = TransformObjectToWorld(i.positionOS.xyz);
                o.positionCS = TransformWorldToHClip(o.positionWS);
                return o;
            }

            half4 frag(V i) : SV_Target
            {
                float2 P = float2(i.positionWS.x - 160.0, i.positionWS.z + 100.0);   // the field's centre is world (160, -100)
                UeIn f;
                f.P = P;
                f.gX = float2(ddx(P.x), ddy(P.x));
                f.gZ = float2(ddx(P.y), ddy(P.y));
                f.H = 0.0; f.gH = float2(1.0, 0.0);
                if ((_UeStyleIdx > 2.5 && _UeStyleIdx < 3.5) || _UeStyleIdx > 10.5) { f.H = UeTopoH(P); f.gH = float2(ddx(f.H), ddy(f.H)); }
                float2 uv = GetNormalizedScreenSpaceUV(i.positionCS);
                float2 scr = _ScaledScreenParams.xy;
                float2 fo = _UeField.xy * scr, fs = max(_UeField.zw * scr, float2(1.0, 1.0));
                f.px = float2(uv.x, 1.0 - uv.y) * scr - fo;
                f.rt = i.positionCS.xy;
                f.field = fs;
                f.centre = _UeCentre.xy * fs;
                f.yf = saturate(f.px.y / fs.y);

                UeStyle s;
                s.idx = _UeStyleIdx;
                s.base = _UeBase.rgb; s.tint = _UeTint.rgb; s.hi = _UeHi.rgb; s.c1 = _UeC1.rgb; s.c2 = _UeC2.rgb; s.c3 = _UeC3.rgb;
                s.lines = _UeOpts.x; s.motion = _UeOpts.y; s.t = _UeTime;
                s.mA = _UeMotionA; s.mB = _UeMotionB; s.mouse = _UeMouse; s.haze = _UeHaze;
                s.contourStep = _UeContourStep;

                float3 C = UeFloorBody(f, s);
                float4 sc = TransformWorldToShadowCoord(i.positionWS);
                Light ml = GetMainLight(sc, i.positionWS, half4(1, 1, 1, 1));
                C *= lerp(_UeShadowK, 1.0, ml.shadowAttenuation);                   // spec 8.6: the units' shadows on the floor
                C *= 1.0 - OZCloudShade(i.positionWS, (half)1);                       // cloud_shadows_visible (1.5): the floor has no sun term: a cloud takes its strength of the colour (OzCloudShadows row "UE", light floors only)
                if (_OZUeNight.a > 0.0005)
                {   // 1.5 ue_dust_night: the moonlit floor and the pools of the lamps, searchlights, beacons and fires (the levels' ground takes them as lights)
                    float3 lb = SRGBToLinear(saturate(C)), lit = float3(0.0, 0.0, 0.0);
                #if defined(_ADDITIONAL_LIGHTS) || defined(_CLUSTER_LIGHT_LOOP)
                    InputData inputData = (InputData)0;
                    inputData.positionWS = i.positionWS; inputData.normalWS = float3(0.0, 1.0, 0.0);
                    inputData.viewDirectionWS = GetWorldSpaceNormalizeViewDir(i.positionWS);
                    inputData.normalizedScreenSpaceUV = uv;
                    uint lightCount = GetAdditionalLightsCount();
                    LIGHT_LOOP_BEGIN(lightCount)
                        Light la = GetAdditionalLight(lightIndex, i.positionWS);
                        lit += la.color * (la.distanceAttenuation * saturate(la.direction.y));
                    LIGHT_LOOP_END
                #endif
                    float3 ln = lb * lerp(float3(1.0, 1.0, 1.0), _OZUeNight.rgb, _OZUeNight.a) + lb * lit * (_OZUeNightPool.x * _OZUeNight.a);
                    C = LinearToSRGB(ln);
                }
                C = UeFloorScreen(C, f, s);
                float3 lin = UeUndoPost(SRGBToLinear(saturate(C)), uv, _UeGradeA, _UeGradeB, _UeGradeC, _UeVig1, _UeVig2);
                return half4(lin, 1.0);
            }
            ENDHLSL
        }

        Pass
        {
            Name "DepthOnly"
            Tags { "LightMode"="DepthOnly" }
            ZWrite On ColorMask R
            Cull Off
            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            struct A { float4 positionOS : POSITION; };
            struct V { float4 positionCS : SV_POSITION; };
            V vert(A i) { V o; o.positionCS = TransformObjectToHClip(i.positionOS.xyz); return o; }
            half frag(V i) : SV_Target { return i.positionCS.z; }
            ENDHLSL
        }

        Pass
        {
            Name "DepthNormals"
            Tags { "LightMode"="DepthNormals" }
            ZWrite On
            Cull Off
            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            struct A { float4 positionOS : POSITION; };
            struct V { float4 positionCS : SV_POSITION; };
            V vert(A i) { V o; o.positionCS = TransformObjectToHClip(i.positionOS.xyz); return o; }
            half4 frag(V i) : SV_Target { return half4(0.0, 1.0, 0.0, 0.0); }
            ENDHLSL
        }
    }
    FallBack Off
}
