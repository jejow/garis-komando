// GarisKomando/FxBlast: the Unit editor's six test explosions (View/OzUeBlastFx.cs). Two particle shapes on the blend state of
// GarisKomando/FxAdditive (premultiplied: rgb = colour x coverage, alpha = coverage x opaqueness), same vertex streams
// (uv.z = normalised age, uv.w = a stable random, TEXCOORD1 = velocity + size, TEXCOORD2 = centre).
//
// _Shape 2, volume-lit smoke: every puff is one frame pair of a baked flipbook (8 variants x 8 time steps). The flipbook holds
//   no surface normal: it holds how much light reaches the eye from the puff when the light stands right / above / in front
//   (_BlastA rgb, a = coverage) and left / below / behind (_BlastB rgb), each marched through the puff's own smoke, so heads
//   shade each other and a pile of puffs reads as one lit mass. The sun and every blast light are mixed from the six pictures
//   by their direction in the puff's own frame. _BlastB.a = the fire seen through the gaps between the heads: a young puff is
//   all fire, then the fire draws back into the creases and goes out (_HeatTime), through the heat ramp (_FireCore .. _FireSoot).
// Motion (the MOTION BLUR option, global _OZFxSmear): a flame's quad is drawn out along its velocity and thinned by the same share;
//   smoke with _SmearPath is blurred along its own path instead: the quad is widened to cover the way the puff travels while the
//   shutter is open (_SmearCap of its size at most) and the puff is read five times along that way. A puff at rest is untouched.
// _Shape 3, flame: a tongue of fire made from two scrolling reads of the billow detail texture: the heat falls from the
//   heart outward and upward, the cool edge is eaten away into licks, the hot heart is additive (_FireOpacity).
Shader "GarisKomando/FxBlast"
{
    Properties
    {
        [HDR] _Color ("Tint (linear)", Color) = (1, 1, 1, 1)
        _Intensity ("Fire gain (HDR)", Float) = 1
        _Shape ("Shape (2 volume-lit smoke, 3 flame)", Float) = 2
        _Opaqueness ("Alpha-over amount", Range(0, 1)) = 1
        _UseVertexColor ("Use vertex colour", Range(0, 1)) = 1
        _SoftFade ("Soft particle fade distance (m, 0 = off)", Float) = 0
        _EdgeSoft ("Silhouette softness", Range(0.001, 1)) = 0.25
        _BlastA ("Flipbook A (light right, above, front; coverage)", 2D) = "black" {}
        _BlastB ("Flipbook B (light left, below, behind; fire)", 2D) = "black" {}
        _SmokeDetail ("Detail (tileable billow noise; linear)", 2D) = "grey" {}
        _DetailAmt ("Detail erosion", Range(0, 1)) = 0.3
        _DetailScale ("Detail repeats across a puff", Float) = 3
        _Dissolve ("Extra erosion at end of life", Range(0, 1)) = 0.35
        _FlipRate ("Flipbook frames per life (1 = all 8)", Float) = 1
        _Spin ("Turn over life (rad)", Float) = 0.4
        _Turn ("Random turn of a puff (1 = any angle, 0 = upright)", Range(0, 1)) = 1
        _Along ("Stretched billboard: the picture's up runs along the flight (1) or the quad's own (0)", Range(0, 1)) = 0
        _Boil ("Boil (detail units per life)", Float) = 0.8
        _Warp ("Flipbook warp by the detail", Float) = 0.012
        _SunGain ("Sun gain", Float) = 1
        _AmbGain ("Sky gain", Float) = 1
        _PointGain ("Blast light gain", Float) = 1
        _Contrast ("Shadow depth (power on the baked light)", Float) = 1.3
        _Flat ("Light from the front counts this much", Range(0, 1)) = 0.3
        _KeyUp ("Key light: lifted toward the top of the picture (the sun stands behind the camera: a light from above gives the heads their form)", Float) = 0.7
        _KeySide ("Key light: pushed to the side (+ right)", Float) = -0.25
        _HotShare ("Fire: share of the puffs born as all fire (the others start at _HeatStart)", Range(0, 1)) = 0
        _AgeColor ("Albedo multiplier at end of life (linear)", Vector) = (1, 1, 1, 1)
        _ShadeColor ("Albedo multiplier in the shadow (linear)", Vector) = (1, 1, 1, 1)
        _HeatTime ("Fire: share of life until it is out", Float) = 0.25
        _HeatStart ("Fire: heat at birth (1 = all fire, 0.5 = fire in the creases only)", Range(0, 1)) = 1
        _CrackGain ("Fire: crease gain", Float) = 1.6
        _HeatFull ("Fire: how long a puff stays all fire (2.3 = short, 3.5 = long)", Float) = 2.3
        _FireCore ("Fire ramp: core (linear HDR)", Vector) = (3.2, 1.6, 0.32, 1)
        _FireHot ("Fire ramp: hot (linear HDR)", Vector) = (2.2, 0.86, 0.1, 1)
        _FireMid ("Fire ramp: body (linear HDR)", Vector) = (1.45, 0.42, 0.03, 1)
        _FireRim ("Fire ramp: rim (linear)", Vector) = (0.55, 0.075, 0.012, 1)
        _FireSoot ("Fire ramp: soot (linear)", Vector) = (0.09, 0.075, 0.06, 1)
        _Cooling ("Flame: heat lost per life", Float) = 1
        _HeatBias ("Flame: heat added (fades over life)", Float) = 0
        _NoiseAmt ("Flame: erosion", Range(0, 1)) = 0.4
        _NoiseScale ("Flame: detail repeats", Float) = 2.2
        _Teardrop ("Flame: 0 round, 1 tongue (narrow top)", Range(0, 1)) = 1
        _HeatGain ("Flame: heat of the heart (1 = a white heart, lower = an orange one)", Float) = 1
        _FireOpacity ("Flame: opacity at heat 0 (x) / heat 1 (y)", Vector) = (0.9, 0.1, 0, 0)
        _Smear ("Motion smoothing: stretch along the velocity (x the global shutter)", Float) = 0
        _SmearPath ("Motion smoothing, smoke: 0 = the quad is drawn out along the velocity, 1 = the puff is blurred along its own path (five reads)", Float) = 0
        _SmearCap ("Motion smoothing, smoke blurred along its path: the longest path (share of the puff's size)", Float) = 1.4
    }

    SubShader
    {
        Tags { "RenderType"="Transparent" "Queue"="Transparent" "RenderPipeline"="UniversalPipeline" "IgnoreProjector"="True" "PreviewType"="Plane" }

        // 1.5 kit smoke_fog_r3: the program below is shared (HLSLINCLUDE) by the forward pass (render states and pragmas as before, after it)
        // and the OzFxDist pass (this material's cover and eye depth for the fog pass: Shaders/OzFxDist.hlsl, View/OzSmokeFog.cs)
        HLSLINCLUDE

            #define _SURFACE_TYPE_TRANSPARENT 1

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/DeclareDepthTexture.hlsl"

            CBUFFER_START(UnityPerMaterial)
                half4 _Color;
                float _Intensity;
                float _Shape;
                half _Opaqueness;
                half _UseVertexColor;
                float _SoftFade;
                half _EdgeSoft;
                half _DetailAmt;
                float _DetailScale;
                half _Dissolve;
                float _FlipRate;
                float _Spin;
                half _Turn;
                half _Along;
                float _Boil;
                float _Warp;
                half _SunGain;
                half _AmbGain;
                half _PointGain;
                half _Contrast;
                half _Flat;
                half _KeyUp;
                half _KeySide;
                half _HotShare;
                half4 _AgeColor;
                half4 _ShadeColor;
                float _HeatTime;
                half _HeatStart;
                half _CrackGain;
                half _HeatFull;
                half4 _FireCore;
                half4 _FireHot;
                half4 _FireMid;
                half4 _FireRim;
                half4 _FireSoot;
                float _Cooling;
                float _HeatBias;
                float _NoiseAmt;
                float _NoiseScale;
                half _Teardrop;
                half _HeatGain;
                float4 _FireOpacity;
                float _Smear;
                float _SmearPath;
                float _SmearCap;
            CBUFFER_END
            TEXTURE2D(_BlastA); SAMPLER(sampler_BlastA);
            TEXTURE2D(_BlastB); SAMPLER(sampler_BlastB);
            TEXTURE2D(_SmokeDetail); SAMPLER(sampler_SmokeDetail);
            float4 _OZFxSmearFast;
            float4 _OZFxSmear;                                // motion smoothing global: x shutter s (0 = off), y longest stretch (share of the size), z smoke fade-in (share of life)

            struct BlastAttributes
            {
                float4 positionOS : POSITION;
                float3 normalOS   : NORMAL;
                half4  color      : COLOR;
                float4 uv         : TEXCOORD0;
                float4 pvel       : TEXCOORD1;
                float4 pctr       : TEXCOORD2;
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };

            struct BlastVaryings
            {
                float4 positionCS : SV_POSITION;
                float3 positionWS : TEXCOORD0;
                half4  color      : COLOR;
                float4 uv         : TEXCOORD1;
                float3 smear      : TEXCOORD2;            // a puff blurred along its path: where the corner stood along the flight (half sizes), how far it was moved, the path (sizes)
                UNITY_VERTEX_INPUT_INSTANCE_ID
                UNITY_VERTEX_OUTPUT_STEREO
            };

            BlastVaryings BlastVert(BlastAttributes v)
            {
                BlastVaryings o = (BlastVaryings)0;
                UNITY_SETUP_INSTANCE_ID(v);
                UNITY_TRANSFER_INSTANCE_ID(v, o);
                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(o);
                o.positionWS = TransformObjectToWorld(v.positionOS.xyz);
                o.color = lerp(half4(1.0, 1.0, 1.0, 1.0), v.color, _UseVertexColor);
                if (_Smear > 0.0 && _OZFxSmear.x > 0.0)
                {   // the MOTION BLUR option, as the game's effect shader does it: the view-facing quad is drawn out along the velocity
                    float size = max(v.pvel.w, 1e-4);
                    float3 vf = -UNITY_MATRIX_V[2].xyz;
                    float3 dv = v.pvel.xyz * (_OZFxSmear.x * _Smear);
                    dv -= vf * dot(dv, vf);
                    float dl = length(dv);
                    if (dl > 1e-4)
                    {
                        float fast = saturate((length(v.pvel.xyz) - _OZFxSmearFast.x) / max(_OZFxSmearFast.y - _OZFxSmearFast.x, 1e-3));
                        bool onPath = _SmearPath > 0.5 && _Shape < 2.5;     // smoke blurred along its own path (BlastFrag): the quad only has to cover that path
                        float k = min(1.0, (onPath ? _SmearCap : lerp(_OZFxSmear.y, max(_OZFxSmear.y, _OZFxSmearFast.z), fast)) * size / dl);
                        dv *= k; dl *= k;
                        float along = dot(o.positionWS - v.pctr.xyz, dv) / (dl * size * 0.5);
                        float w = clamp(along, -1.0, 1.0);
                        o.positionWS += dv * (0.5 * w);
                        if (onPath) o.smear = float3(along, w * dl / size, dl / size);
                        else o.color.a *= (half)(size / (size + dl));
                    }
                }
                o.positionCS = TransformWorldToHClip(o.positionWS);
                o.uv = v.uv;
                return o;
            }

            half3 BlastFireRamp(half h)
            {
                half3 c = lerp(_FireSoot.rgb, _FireRim.rgb, smoothstep((half)0.0, (half)0.24, h));
                c = lerp(c, _FireMid.rgb, smoothstep((half)0.24, (half)0.56, h));
                c = lerp(c, _FireHot.rgb, smoothstep((half)0.56, (half)0.8, h));
                return lerp(c, _FireCore.rgb, smoothstep((half)0.8, (half)0.97, h));
            }

            half BlastSoft(float3 positionWS, float2 screenUV)
            {
                if (_SoftFade <= 0.0) return 1.0;
                float sceneEye = LinearEyeDepth(SampleSceneDepth(screenUV), _ZBufferParams);
                float fragEye = -TransformWorldToView(positionWS).z;
                return (half)saturate((sceneEye - fragEye) / _SoftFade);
            }

            // the six baked light pictures mixed for a light standing at l (the puff's own frame: x right, y up, z to the eye)
            half BlastSix(float3 l, half3 a, half3 b)
            {
                float3 w = l * l;
                return (half)(w.x * (l.x > 0.0 ? a.r : b.r) + w.y * (l.y > 0.0 ? a.g : b.g) + w.z * (l.z > 0.0 ? a.b : b.b));
            }

            half4 BlastFrag(BlastVaryings i) : SV_Target
            {
                UNITY_SETUP_INSTANCE_ID(i);
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(i);

                float3 positionWS = i.positionWS;
                float2 screenUV = GetNormalizedScreenSpaceUV(i.positionCS);
                half4 vc = i.color;
                half3 tint = _Color.rgb * vc.rgb;
                float2 q = i.uv.xy * 2.0 - 1.0;
                float age = i.uv.z, rnd = i.uv.w;
                half3 rgb = half3(0.0, 0.0, 0.0);
                half cover = 0.0;
                half opq = _Opaqueness;

                if (_Shape < 2.5)
                {
                    // the quad's own frame in the world (any roll, stretch or mirror of the quad), from the screen derivatives
                    float3 dp1 = ddx(positionWS), dp2 = ddy(positionWS);
                    float2 du1 = ddx(i.uv.xy), du2 = ddy(i.uv.xy);
                    float3 Nw = normalize(cross(dp1, dp2) + 1e-9);
                    float3 toCam = GetWorldSpaceNormalizeViewDir(positionWS);
                    Nw = dot(Nw, toCam) < 0.0 ? -Nw : Nw;
                    float3 dp2perp = cross(dp2, Nw), dp1perp = cross(Nw, dp1);
                    float3 Tw = normalize(dp2perp * du1.x + dp1perp * du2.x + 1e-9);
                    float3 Bw = normalize(dp2perp * du1.y + dp1perp * du2.y + 1e-9);
                    // MOTION BLUR option, smoke blurred along its own path (_SmearPath): BlastVert widened the quad along the flight. The
                    // flight's direction in the picture's own coordinates comes from the screen derivatives (any roll or mirror of the quad
                    // is right); the puff is then read five times along its way, so fast smoke smears and a puff at rest is drawn as without it
                    float2 pathDir = float2(0.0, 0.0);
                    float pathLen = 0.0;
                    if (_SmearPath > 0.5)
                    {
                        float2 dq1 = ddx(q), dq2 = ddy(q);
                        float da1 = ddx(i.smear.x), da2 = ddy(i.smear.x);
                        float jd = dq1.x * dq2.y - dq1.y * dq2.x;
                        float2 mm = float2(da1 * dq2.y - da2 * dq1.y, da2 * dq1.x - da1 * dq2.x) / (abs(jd) > 1e-12 ? jd : 1.0);
                        float ml = length(mm);
                        if (abs(jd) > 1e-12 && ml > 1e-3) { pathDir = mm / ml; pathLen = i.smear.z; q += pathDir * i.smear.y; }
                    }
                    if (_Along > 0.5)
                    {   // a stretched billboard: uv.x runs from the head (0) back along the flight; the picture's up = the flight
                        q = float2(q.y, -q.x);
                        float3 t0 = Tw; Tw = Bw; Bw = -t0;
                    }
                    float ang = rnd * 6.2831853 * _Turn + (frac(rnd * 3.7) - 0.5) * 0.5 * (1.0 - _Turn) + age * _Spin * (frac(rnd * 5.3) < 0.5 ? -1.0 : 1.0);
                    float2 cs = float2(cos(ang), sin(ang));
                    float2 qr = float2(cs.x * q.x - cs.y * q.y, cs.y * q.x + cs.x * q.y);
                    float flip = frac(rnd * 7.31) < 0.5 ? -1.0 : 1.0;
                    qr.x *= flip;
                    float row = floor(frac(rnd * 13.17) * 7.999);
                    float ft = saturate(age * _FlipRate) * 7.0;
                    float c0 = min(floor(ft), 6.0);
                    half fb = (half)saturate(ft - c0);
                    float2 duv = qr * (0.5 * _DetailScale) + float2(rnd * 17.3, rnd * 5.1) + float2(0.0, -age * _Boil * 0.12);
                    half2 d1 = SAMPLE_TEXTURE2D(_SmokeDetail, sampler_SmokeDetail, duv).rg;
                    half det = d1.r * 0.62 + SAMPLE_TEXTURE2D(_SmokeDetail, sampler_SmokeDetail, duv * 2.37 + 0.31).g * 0.38;
                    float2 fuv = clamp(qr * 0.5 + 0.5 + (d1 - 0.5) * _Warp, 0.004, 0.996);
                    float2 uv0 = (float2(c0, row) + fuv) * 0.125;
                    float2 uv1 = uv0 + float2(0.125, 0.0);
                    half4 A = lerp(SAMPLE_TEXTURE2D(_BlastA, sampler_BlastA, uv0), SAMPLE_TEXTURE2D(_BlastA, sampler_BlastA, uv1), fb);
                    half4 B = lerp(SAMPLE_TEXTURE2D(_BlastB, sampler_BlastB, uv0), SAMPLE_TEXTURE2D(_BlastB, sampler_BlastB, uv1), fb);
                    float2 gx0 = ddx(uv0), gy0 = ddy(uv0);
                    if (pathLen > 0.04)
                    {   // four more reads of the puff, standing further back and further on along its way (the nearer flipbook frame),
                        // weighed by their coverage: the mean is the puff as the open shutter saw it
                        float2 pr = float2(cs.x * pathDir.x - cs.y * pathDir.y, cs.y * pathDir.x + cs.x * pathDir.y);
                        pr.x *= flip;
                        float2 cell = float2(fb < 0.5 ? c0 : c0 + 1.0, row);
                        half4 accA = half4(A.rgb * A.a, A.a);
                        half4 accB = half4(B.rgb * A.a, B.a * A.a);
                        for (int tp = 0; tp < 4; tp++)
                        {
                            float at = (tp < 2 ? (float)tp - 2.0 : (float)tp - 1.0) * 0.4 * pathLen;      // -0.8, -0.4, 0.4, 0.8 of the path
                            float2 qj = qr - pr * at;
                            half inq = (half)step(max(abs(qj.x), abs(qj.y)), 1.0);
                            float2 uvj = (cell + clamp(qj * 0.5 + 0.5 + (d1 - 0.5) * _Warp, 0.004, 0.996)) * 0.125;
                            half4 Aj = SAMPLE_TEXTURE2D_GRAD(_BlastA, sampler_BlastA, uvj, gx0, gy0);
                            half4 Bj = SAMPLE_TEXTURE2D_GRAD(_BlastB, sampler_BlastB, uvj, gx0, gy0);
                            half wj = Aj.a * inq;
                            accA += half4(Aj.rgb * wj, wj);
                            accB += half4(Bj.rgb * wj, Bj.a * wj);
                        }
                        half inv = 1.0 / max(accA.a, (half)1e-4);
                        A = half4(accA.rgb * inv, accA.a * 0.2);
                        B = half4(accB.rgb * inv, accB.a * inv);
                    }

                    half erode = _DetailAmt * (1.0 + _Dissolve * 2.0 * (half)smoothstep(0.45, 1.0, age));
                    half dens = A.a - erode * (1.0 - det) * (1.0 - A.a * 0.6);
                    cover = vc.a * smoothstep((half)0.0, (half)max(0.05, _EdgeSoft), dens);

                    // lights in the picture's own frame (the picture was turned by ang and mirrored: so is the light)
                    Light mainLight = GetMainLight();
                    float3 lw = mainLight.direction;
                    float3 l = float3(dot(lw, Tw) + _KeySide, dot(lw, Bw) + _KeyUp, dot(lw, Nw) * _Flat);
                    l = normalize(l + 1e-6);
                    l.xy = float2(cs.x * l.x - cs.y * l.y, cs.y * l.x + cs.x * l.y);
                    l.x *= flip;
                    half sun = pow(saturate(BlastSix(l, A.rgb, B.rgb)), _Contrast);
                    half open = saturate(A.g * 0.5 + A.b * 0.5);                      // how open a place is to the sky and the eye
                    half3 light = mainLight.color * (sun * mainLight.distanceAttenuation * _SunGain)
                                + SampleSH(float3(0.0, 1.0, 0.0)) * (lerp((half)0.35, (half)1.0, open) * _AmbGain);
                #if defined(_ADDITIONAL_LIGHTS)
                    {
                        InputData inputData = (InputData)0;
                        inputData.positionWS = positionWS;
                        inputData.normalizedScreenSpaceUV = screenUV;
                        uint lightCount = GetAdditionalLightsCount();
                        LIGHT_LOOP_BEGIN(lightCount)
                            Light light2 = GetAdditionalLight(lightIndex, positionWS);
                            float3 la = float3(dot(light2.direction, Tw), dot(light2.direction, Bw), dot(light2.direction, Nw));
                            la = normalize(la + 1e-6);
                            la.xy = float2(cs.x * la.x - cs.y * la.y, cs.y * la.x + cs.x * la.y);
                            la.x *= flip;
                            light += light2.color * (light2.distanceAttenuation * _PointGain * (0.25 + 0.75 * BlastSix(la, A.rgb, B.rgb)));
                        LIGHT_LOOP_END
                    }
                #endif
                    half shade = saturate(sun * 1.25);
                    half3 albedo = tint * lerp(half3(1.0, 1.0, 1.0), _AgeColor.rgb, (half)smoothstep(0.08, 1.0, age)) * lerp(_ShadeColor.rgb, half3(1.0, 1.0, 1.0), shade) * (0.86 + 0.14 * det);
                    rgb = albedo * light;

                    // the fire: all of a young puff, then only the creases between the heads, then out
                    half hk = (half)saturate(1.0 - age / max(_HeatTime, 1e-3));
                    hk = hk * hk * (3.0 - 2.0 * hk) * (frac(rnd * 9.77) < _HotShare ? (half)1.0 : _HeatStart);
                    half E = B.a;
                    half m = saturate(E * _CrackGain * saturate(hk * 3.0) + hk * _HeatFull - 1.25);
                    half idx = saturate(m * (0.42 + 0.7 * E) * (0.55 + 0.45 * hk) + hk * 0.18 * (A.b - 0.3));
                    half3 fire = BlastFireRamp(idx) * _Intensity;
                    rgb = lerp(rgb, fire, m);
                    opq = lerp(_Opaqueness, (half)lerp(0.92, 0.55, idx), m);            // the hot heart adds light, the smoke covers
                }
                else
                {
                    float2 p = q;
                    p.x *= frac(rnd * 7.31) < 0.5 ? -1.0 : 1.0;
                    float2 nuv = p * (0.25 * _NoiseScale) + float2(rnd * 13.7, rnd * 7.9);
                    float flow = age * _Boil;
                    half n1 = SAMPLE_TEXTURE2D(_SmokeDetail, sampler_SmokeDetail, nuv + float2(0.0, -flow * 0.35)).r;
                    half n2 = SAMPLE_TEXTURE2D(_SmokeDetail, sampler_SmokeDetail, nuv * 2.3 + float2(0.37, -flow * 0.8) + (n1 - 0.5) * 0.15).g;
                    half n = n1 * 0.6 + n2 * 0.4;
                    float yy = p.y * 0.5 + 0.5;
                    float wid = lerp(1.0, lerp(0.95, 0.34, smoothstep(0.15, 1.0, yy)), _Teardrop);
                    float rx = (p.x + (n1 - 0.5) * 0.25 * yy * _Teardrop) / wid;
                    float ry = p.y + 0.12 * _Teardrop;
                    float body = saturate(1.0 - rx * rx - ry * ry);
                    float heat = body * (0.35 + 0.95 * n) * _HeatGain - (1.0 - n) * _NoiseAmt * (0.3 + 0.9 * age);
                    heat = saturate(heat * 1.3 * saturate(1.0 - _Cooling * age) + _HeatBias * (1.0 - age) * body);
                    rgb = BlastFireRamp((half)heat) * _Intensity * tint;
                    opq = (half)lerp(_FireOpacity.x, _FireOpacity.y, heat);
                    cover = vc.a * (half)smoothstep(0.02, 0.02 + _EdgeSoft, heat);
                }

                cover *= BlastSoft(positionWS, screenUV);
                cover = saturate(cover);
                half fogFactor = InitializeInputDataFog(float4(positionWS, 1.0), 0.0);
                half fogVis = MixFog(half3(1.0, 1.0, 1.0), fogFactor).r - MixFog(half3(0.0, 0.0, 0.0), fogFactor).r;
                half alpha = cover * opq;
                half3 outRgb = rgb * cover * fogVis + unity_FogColor.rgb * ((1.0 - fogVis) * alpha);
                return half4(outRgb, alpha);
            }
            ENDHLSL

        Pass
        {
            Name "FxBlastForward"
            Tags { "LightMode"="UniversalForward" }

            Blend One OneMinusSrcAlpha
            ZWrite Off
            ZTest LEqual
            Cull Off

            HLSLPROGRAM
            #pragma target 3.5
            #pragma vertex BlastVert
            #pragma fragment BlastFrag
            #pragma multi_compile _ _ADDITIONAL_LIGHTS
            #pragma multi_compile _ _CLUSTER_LIGHT_LOOP
            #include_with_pragmas "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Fog.hlsl"
            ENDHLSL
        }

        Pass
        {   // 1.5 kit smoke_fog_r3: cover + eye depth for the fog pass (no colour of the picture is written here)
            Name "OzFxDist"
            Tags { "LightMode"="OzFxDist" }
            Blend One OneMinusSrcAlpha
            ZWrite Off
            ZTest Always           // the scene depth test is in OzFxDistOut (the target has no depth buffer)
            Cull Off

            HLSLPROGRAM
            #pragma target 3.5
            #pragma vertex BlastVert
            #pragma fragment OzFxDistFrag
            #include "Assets/GarisKomando/Shaders/OzFxDist.hlsl"
            half4 OzFxDistFrag(BlastVaryings i) : SV_Target { return OzFxDistOut(BlastFrag(i), i.positionCS, 0.35); }
            ENDHLSL
        }
    }
}
