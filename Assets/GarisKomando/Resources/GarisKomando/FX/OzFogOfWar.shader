// GarisKomando/FogOfWar (version 1.4, premium clouds; 5 Nov round 4: layered cloud sheets). The optional FOG OF WAR over the player's RTS camera.
// View/OzFogOfWar.Render.cs draws it on that camera after the atmosphere and before the post effects, and never while the fog is off, in the
// Unit editor, the briefing, a flyover or the ending. The covered world lies under four stacked cloud sheets, like cloud decks seen from a
// plane window: each sheet is a flat plane at a fixed height over one level blanket floor (_OzFowY0, the map's median ground) showing a
// high-resolution tileable cloud picture (OzFowSheet: height, cavity and slope, baked once; the edge mist reads the wind streaks of
// OzFowStreak). Every full-resolution pixel finds where its view ray crosses each plane (no march, no half resolution, no upsample: no
// steps, blocks or crawl), so the sheets move against each other when the camera pans (parallax), and the cloud pattern depends on the
// view ray alone (no seam on a cliff or trench wall). Passes:
//  Sheets (full resolution, every frame, Blend One SrcAlpha: colour = cloud + scene x transmittance): per sheet, top to bottom:
//     - the cover c: a smootherstep of the signed distance past the hiding line (the sheet's own ramp, staggered: crowns from well inside
//       the covered ground, the deck and the edge mist from a few metres inside the explored ground), so the bank sinks layer by layer;
//       a slow wander (flow texture, only ever opening) keeps the border alive;
//     - the shape: the sheet's height over a threshold that falls with c (puffs shrink and thin by the same distance) and breathes (the
//       flow texture's slow field: puffs grow and dissolve), bent by a slow curl field (swirl). Every outline is an analytic soft skin:
//       its 0 -> 1 rise spans at least _OzFowSkin.x pixels and _OzFowSkin.y metres (from the baked slope, floored, and the threshold's
//       own slope), so no outline is ever a line or a stair step;
//     - the light: the scene's sun (a share of its hue) on the baked slope read 2.5 mips softer plus a fine cauliflower octave and wind
//       streaks, self shadow from three taps towards the sun, the shadows of the sheets above, the sky falling into the hollows (cavity),
//       a silver lining at thin edges; L07 lava glow from below, L17 storm flashes, a night scale, rain;
//     - an explored surface standing in front of a sheet (a mesa, a windmill near the border) is not covered by it (2 x 2 depth average).
//     Soft cloud shadows of the two upper sheets on the open ground beside the bank (by day). A blue-noise dither below one step of the
//     colour target. A pixel nothing draws on is discarded (no blend write).
//  FieldDown, FieldBlurH, FieldBlurV (only on frames where the reveal map changed): the reveal map (_OzFowMask, R8, a texel a metre,
//     255 = explored) averaged 2 x 2 onto a 2 m grid with a 32 m pad round the map (closed over 20 m outside it), then a Gaussian blur
//     (sigma 8 m) into _OzFowField (R16; it only ever rises during a match, as the reveal map does).
//  FieldDist (the same frames, right after the blur): the field read with a cubic B-spline (C2: no kink at texel borders) and turned into
//     the signed distance to the hiding contour (Shown = 128) by its logistic inverse, d = -K ln(s / (1 - s)) m (< 0 explored, > 0
//     covered), at 0.5 m a texel (R16 float). The sheets read it with one bilinear tap.
// _OzFowSee (1.4 see-through, testing panel and the owner's captures; 0 = today): the deep fog keeps (1 - _OzFowSee) of its cover, the
// border's eased ramp and the reveal scaled with it (their shape unchanged); units in covered ground stay held off by the game.
// _OzFowOn fades all of it (0 = the colour passes through unchanged). _OzFowDebug (editor checks only): 1 opacity (1 - T), 2 the edge map,
// 3 each sheet's alpha (R crowns, G billows, B deck + half the edge mist), 4 the cloud's own opacity (no explored surface in front).
Shader "GarisKomando/FogOfWar"
{
    SubShader
    {
        Tags { "RenderType"="Opaque" "RenderPipeline"="UniversalPipeline" }
        ZWrite Off Cull Off ZTest Always

        HLSLINCLUDE
        #pragma target 4.5
        #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
        #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"
        #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/DeclareDepthTexture.hlsl"
        #include "Packages/com.unity.render-pipelines.core/Runtime/Utilities/Blit.hlsl"

        TEXTURE2D(_OzFowMask);                                      // R8 reveal map (FieldDown)
        TEXTURE2D(_OzFowSrc);                                       // the blur's and FieldDist's source
        TEXTURE2D(_OzFowField);                                     // the soft edge field (R16, 2 m a texel)
        TEXTURE2D(_OzFowDist);                                      // the signed distance (R16 float, 0.5 m a texel, the field's rect)
        TEXTURE2D(_OzFowGlow);                                      // L07: lava under the cloud, blurred (the field's rect)
        TEXTURE2D(_OzFowSheet);  SAMPLER(sampler_OzFowSheet);       // 1024^2: R height, G cavity, B A its slope per tile (tileable)
        TEXTURE2D(_OzFowStreak); SAMPLER(sampler_OzFowStreak);      // 512^2: R fine fluff, G wind streaks, B A the streaks' slope
        TEXTURE2D(_OzFowFlow);   SAMPLER(sampler_OzFowFlow);        // 256^2: R G curl, B breathing, A edge wander
        TEXTURE2D(_OzFowBlue);                                      // blue noise (64^2), the output dither only
        TEXTURE2D(_OzFowSeen);                                      // 1.5 los_fog: the seen-now map (R8, a texel a metre, the reveal map's uv; View/OzFogOfWar.Los.cs)

        float4 _OzFowMap;        // 0, 0, 1 / map width (m), -1 / map height (m): the reveal map's uv (v grows to the south)
        float  _OzFowOutsideM;   // metres outside the map over which it closes
        float  _OzFowOn;         // 0 .. 1 the fade
        float  _OzFowDebug;      // 0 off, 1 opacity, 2 edge map, 3 each sheet's alpha (editor checks only)
        float4 _OzFowFieldRect;  // pad (m), pad (m), 1 / field width (m), 1 / field height (m): u = (x + pad) * z, v = (-z + pad) * w
        float4 _OzFowFieldTexel; // 1 / texels x, 1 / texels y, texels x, texels y (the field)
        float  _OzFowEdgeK;      // the field's logistic scale (m)
        float4 _OzFowSize;       // full resolution w, h, 1 / w, 1 / h
        float  _OzFowY0;         // the blanket floor (m)
        // each sheet k (0 crowns / veil, 1 billows / mist top, 2 deck / mist base, 3 edge mist), five vectors:
        //  [5k]     height over the floor (m), 1 / tile (m), 1 / stretch along its frame's u, alpha max
        //  [5k + 1] d0 (m past the hiding line where it starts), 1 / (d1 - d0), threshold at full cover, thin (cover over which it fades in)
        //  [5k + 2] relief (m), normal gain, self shadow, its shadow on the sheets below
        //  [5k + 3] tone (tone ^ planet depth), the lowest cloud's tone, fine relief, silver lining
        //  [5k + 4] fine tone detail, streak tone, curl bend (m), 1 = the edge mist
        float4 _OzFowLay[20];
        float4 _OzFowRot[4];     // each sheet's frame (cos, sin of the wind + its turn) and its fine octave's frame (+ 71 deg)
        float4 _OzFowRot2[4];    // each sheet's streak-tone frame (cos, sin of the wind + its turn - 64 deg)
        float4 _OzFowOfs[4];     // the drift: shape uv offset (xy), fine uv offset (zw)
        float4 _OzFowOfs2[4];    // the drift: streak-tone uv offset (xy)
        float4 _OzFowFlowP;      // 1 / flow tile (m), flow u, v offsets, edge wander (m)
        float4 _OzFowSkin;       // skin (pixels), skin (m), slope floor (share of the 99.5th percentile), quality (0 HIGH, 1 MEDIUM, 2 LOW)
        float4 _OzFowGPack;      // slope pack per tile: sheet, streak; their 99.5th percentiles
        float4 _OzFowTop;        // rgb sunlit albedo (linear)
        float4 _OzFowShade;      // rgb shade / sky albedo (linear)
        float4 _OzFowRim;        // rgb silver lining (linear)
        float4 _OzFowMistTint;   // rgb the edge mist's own tint (linear), a its share
        float4 _OzFowSunTint;    // rgb the planet's sun x gain, a the share of the scene sun's own hue kept
        float4 _OzFowSkyTint;    // rgb the planet's sky x gain, a rain dim (1 dry)
        float4 _OzFowAmbUp;      // the scene's ambient from above (rgb), a its luma
        float4 _OzFowNight;      // the night's scale on the sun, on the sky (1 by day)
        float4 _OzFowGlowCol;    // L07: rgb glow colour x strength (linear), a glow base
        float4 _OzFowGlowP;      // 1 / glow fall (m), on, flicker share, flicker phase 0..1
        float4 _OzFowFlash;      // L17: the mid / close flash's point xyz, w its light x gain
        float4 _OzFowGround;     // ground shadow strength, its reach into the explored ground (m), L07 smoky crowns, highlight cap
        float  _OzFowFmt;        // 1 = dither for an 11/10 bit float colour target
        float  _OzFowSee;        // 1.4 see-through: the share of the scene shown through the deep fog (0 = today: none)
        float4 _OzFowLos;        // 1.5 los_fog: x the scene's light kept where nothing of the player's side sees now, y the grey veil (x the sky's light), z 1 = on
        float4 _OzFowUnder;      // 1.4 fps_view: x 1 = the camera stands under the sheets (View/OzFpsView.cs sets it globally, 0 otherwise), y the wall's top over the floor (m), z the sky's distance (m)

        #define LAY(k, i) _OzFowLay[(k) * 5 + (i)]
        static const float3 FlashCol = float3(0.332, 0.527, 1.0);   // 9CC0FF (linear)
        static const float FineScale = 3.7;                          // the fine cauliflower: the same sheet 3.7 x smaller
        static const float StreakTile = 14.0;                        // the streak tone's tile (m)

        float Luma(float3 c) { return dot(c, float3(0.2126, 0.7152, 0.0722)); }
        float Sm5(float a, float b, float x) { float t = saturate((x - a) / (b - a)); return t * t * t * (t * (t * 6 - 15) + 10); }
        float Sm5u(float t) { t = saturate(t); return t * t * t * (t * (t * 6 - 15) + 10); }
        float HG4pi(float g, float c) { float g2 = g * g; return (1 - g2) / pow(max(1 + g2 - 2 * g * c, 1e-4), 1.5); }
        // world xz into a frame turned by (cos, sin): x along that direction
        float2 Rot(float2 v, float2 cs) { return float2(v.x * cs.x + v.y * cs.y, -v.x * cs.y + v.y * cs.x); }
        // a frame vector back to world xz
        float2 Unrot(float2 v, float2 cs) { return float2(v.x * cs.x - v.y * cs.y, v.x * cs.y + v.y * cs.x); }

        // the closing outside the map: 1 inside, down to 0 at _OzFowOutsideM m outside (mask uv)
        float FowInside(float2 uv)
        {
            float2 o = max(0, max(-uv, uv - 1)) / max(abs(_OzFowMap.zw), 1e-6);
            return 1 - saturate(length(o) / max(_OzFowOutsideM, 1e-3));
        }

        float2 FieldUv(float2 xz) { return float2(xz.x + _OzFowFieldRect.x, -xz.y + _OzFowFieldRect.y) * _OzFowFieldRect.zw; }

        // the signed distance (m) to the hiding contour: < 0 explored, > 0 covered (FieldDist's C2 field, one bilinear tap)
        float Dist(float2 xz) { return SAMPLE_TEXTURE2D_LOD(_OzFowDist, sampler_LinearClamp, FieldUv(xz), 0).r; }

        // the slow flow field at a world point: rg curl (world xz), b breathing, a edge wander (the texture's v runs against world z)
        float4 Flow(float2 xz)
        {
            float4 f = SAMPLE_TEXTURE2D_LOD(_OzFowFlow, sampler_OzFowFlow, xz * _OzFowFlowP.x + _OzFowFlowP.yz, 0);
            return float4(f.r * 2 - 1, 1 - f.g * 2, f.b, f.a);
        }

        // a slope stored in B, A (0.5 + 0.5 g / pack, per tile; the image's rows run against the texture's v) as d value / d uv
        float2 Slope(float4 s, float pack) { return float2(s.b - 0.5, 0.5 - s.a) * (2 * pack); }

        // sheet k's alpha at the world point X on its plane (its shadows on the sheets below and on the ground): the same cover, curl,
        // breathing and threshold as the drawn sheet, the shape `lod` mips, the skin `skinM` metres (wider: soft shadows). Sheets only (k < 3).
        float AlphaAt(int k, float2 X, float lod, float skinM)
        {
            float4 L0 = LAY(k, 0), L1 = LAY(k, 1), L4 = LAY(k, 4);
            float dr = Dist(X);
            float a = 0;
            [branch] if (dr > L1.x)
            {
                float4 f = Flow(X);
                float d = dr - _OzFowFlowP.w * f.a;
                float x = saturate((d - L1.x) * L1.y);
                float c = Sm5u(x);
                float2 Xw = X + f.rg * L4.z;
                float2 uv = Rot(Xw, _OzFowRot[k].xy) * float2(L0.z, 1) * L0.y + _OzFowOfs[k].xy;
                float4 s = SAMPLE_TEXTURE2D_LOD(_OzFowSheet, sampler_OzFowSheet, uv, lod);
                float gN = max(length(Slope(s, _OzFowGPack.x) * float2(L0.z, 1)), _OzFowSkin.z * _OzFowGPack.z) * L0.y;
                float span = 1.15 - L1.z;
                float thr = 1.15 - c * span + 0.10 * (f.b - 0.5);
                float gT = span * 30 * x * x * (1 - x) * (1 - x) * L1.y;
                float w = 0.02 + 0.5 * skinM * (gN + gT);
                a = L0.w * Sm5(thr - w, thr + w, s.r) * Sm5(0, L1.w, c);
            }
            return a;
        }

        // the field blur: Gaussian sigma 4 texels (8 m), radius 12, 13 bilinear taps (pairs of texels merged)
        static const float BW[7] = { 0.099908, 0.185003, 0.136012, 0.078177, 0.035128, 0.012338, 0.003387 };
        static const float BO[7] = { 0.0, 1.476581, 3.445529, 5.414902, 7.384911, 9.355777, 11.327670 };
        float Blur(float2 uv, float2 stepUv)
        {
            float v = BW[0] * SAMPLE_TEXTURE2D_LOD(_OzFowSrc, sampler_LinearClamp, uv, 0).r;
            [unroll] for (int i = 1; i < 7; i++)
                v += BW[i] * (SAMPLE_TEXTURE2D_LOD(_OzFowSrc, sampler_LinearClamp, uv + stepUv * BO[i], 0).r
                            + SAMPLE_TEXTURE2D_LOD(_OzFowSrc, sampler_LinearClamp, uv - stepUv * BO[i], 0).r);
            return v;
        }
        ENDHLSL

        // ------------------------------------------------------------------ 0: Sheets (full resolution, every frame)
        Pass
        {
            Name "Sheets"
            Blend One SrcAlpha
            HLSLPROGRAM
            #pragma vertex Vert
            #pragma fragment FragSheets

            float EyeDist(float raw, float cosA) { return LinearEyeDepth(raw, _ZBufferParams) / cosA; }

            float4 FragSheets(Varyings input) : SV_Target
            {
                int2 pix = (int2)input.positionCS.xy;
                float2 uv = (float2(pix) + 0.5) * _OzFowSize.zw;
                float3 cam = _WorldSpaceCameraPos;
                float3 dir = normalize(ComputeWorldSpacePosition(uv, 0.5, UNITY_MATRIX_I_VP) - cam);
                float rd = -dir.y;
                float rdc = max(rd, 0.02);
                // where the ray meets a plane h metres under the camera: cam.xz + q h. Its screen derivatives (outside every branch) give each
                // sheet's metres a pixel (the skin's width, the mips, the anisotropic filter)
                float2 q = dir.xz / rdc;
                float2 dqx = ddx(q), dqy = ddy(q);
                float qp = max(length(dqx), length(dqy));
                int quality = (int)(_OzFowSkin.w + 0.5);

                // the scene under this pixel and its three neighbours (depth along the ray)
                int2 mx = int2(_OzFowSize.xy) - 1;
                float raw0 = LOAD_TEXTURE2D_X(_CameraDepthTexture, pix).r;
                float raw1 = LOAD_TEXTURE2D_X(_CameraDepthTexture, min(pix + int2(1, 0), mx)).r;
                float raw2 = LOAD_TEXTURE2D_X(_CameraDepthTexture, min(pix + int2(0, 1), mx)).r;
                float raw3 = LOAD_TEXTURE2D_X(_CameraDepthTexture, min(pix + int2(1, 1), mx)).r;
                #if UNITY_REVERSED_Z
                    bool sky = raw0 <= 1e-6;
                #else
                    bool sky = raw0 >= 1 - 1e-6;
                #endif
                float3 fwdV = -UNITY_MATRIX_V[2].xyz;
                float cosA = max(dot(dir, fwdV), 1e-3);
                float4 dS = float4(EyeDist(raw0, cosA), EyeDist(raw1, cosA), EyeDist(raw2, cosA), EyeDist(raw3, cosA));
                float3 P = cam + dir * dS.x;
                float dP = sky ? 64.0 : Dist(P.xz);
                float coverP = Sm5(-2.0, 3.0, dP);                                       // covered surfaces keep the ray's own sheets (no seams)

                Light sun = GetMainLight();
                float3 L = sun.direction;
                float Ly = max(L.y, 0.35);                                               // shadow offsets: a low sun throws them at most ~2.7 x the height away
                float shadowK = saturate((L.y - 0.05) / 0.25);                           // ... and they fade out as the sun sinks to the horizon (dawn, dusk, night)
                float sunLuma = Luma(sun.color);
                float3 sunC = lerp(sunLuma.xxx, sun.color, _OzFowSunTint.a) * _OzFowSunTint.rgb * _OzFowNight.x;
                float3 skyC = _OzFowSkyTint.rgb * _OzFowAmbUp.a * _OzFowNight.y;
                float fwd = saturate(HG4pi(0.6, dot(dir, L)) / 3.0);
                float2 sdir = L.xz / max(length(L.xz), 1e-4);
                float tanE = max(L.y / max(length(L.xz), 0.05), 0.35);

                float3 S = 0; float T = 1, T0 = 1; float4 aOut = 0;                          // T0: the cloud's own transmittance (no explored surface in front; debug 4)
                [unroll] for (int k = 0; k < 4; k++)
                {
                    float4 L0 = LAY(k, 0), L1 = LAY(k, 1), L2 = LAY(k, 2), L3 = LAY(k, 3), L4 = LAY(k, 4);
                    float Hk = cam.y - (_OzFowY0 + L0.x);                                   // the camera's height over this sheet
                    float2 X = cam.xz + q * Hk;
                    float2 dXx = dqx * Hk, dXy = dqy * Hk;
                    float fp = qp * max(Hk, 0.1);                                           // metres a pixel on this sheet, the worst direction
                    float tk = Hk / rdc;
                    float2 cs = _OzFowRot[k].xy;
                    float2 gsc = float2(L0.z, 1) * L0.y;
                    float2 gx = Rot(dXx, cs) * gsc, gy = Rot(dXy, cs) * gsc;                // the shape's uv a pixel
                    float texN = k == 3 ? 512.0 : 1024.0;
                    float lodB = 0.5 * log2(max(max(dot(gx, gx), dot(gy, gy)) * texN * texN, 1e-8));
                    float dr = Dist(X);
                    bool live = Hk > 0.5 && rd > 0.02 && T > 0.003 && L0.w > 0 && dr > L1.x && (k < 3 || quality < 2);
                    [branch] if (live)
                    {
                        float4 f = Flow(X);
                        float d = dr - _OzFowFlowP.w * f.a;                                  // the edge wander: only ever opens
                        float x = saturate((d - L1.x) * L1.y);
                        float c = Sm5u(x);                                                   // this sheet's cover (its own eased ramp)
                        float2 Xw = X + f.rg * L4.z;                                         // bent by the slow curl field (swirl)
                        float2 uvk = Rot(Xw, cs) * gsc + _OzFowOfs[k].xy;
                        float4 s;
                        float gp, g9;
                        if (k == 3) { float4 m = SAMPLE_TEXTURE2D_GRAD(_OzFowStreak, sampler_OzFowStreak, uvk, gx, gy); s = float4(m.g, 0.5, m.b, m.a); gp = _OzFowGPack.y; g9 = _OzFowGPack.w; }
                        else { s = SAMPLE_TEXTURE2D_GRAD(_OzFowSheet, sampler_OzFowSheet, uvk, gx, gy); gp = _OzFowGPack.x; g9 = _OzFowGPack.z; }
                        // the soft skin: the rise of every outline spans at least SkinPx pixels and SkinM metres (the shape's own slope with a
                        // floor, plus the threshold's slope where it moves with the cover)
                        float gN = max(length(Slope(s, gp) * float2(L0.z, 1)), _OzFowSkin.z * g9) * L0.y;
                        float span = 1.15 - L1.z;
                        float thr = 1.15 - c * span + 0.10 * (f.b - 0.5);                    // puffs shrink by the cover and breathe
                        float gT = span * 30 * x * x * (1 - x) * (1 - x) * L1.y;
                        float skin = max(_OzFowSkin.x * fp, _OzFowSkin.y);
                        float graze = clamp(0.82 / rdc, 1.0, 3.0);                           // a sheet seen at a grazing angle is denser (below) ...
                        float w = (0.02 + 0.5 * skin * (gN + gT)) * graze;                   // ... so its skin widens by the same factor (the bound holds at a low tilt)
                        float a = L0.w * Sm5(thr - w, thr + w, s.r) * Sm5(0, L1.w, c);       // ... and thin by the same cover
                        if (k == 2) a = max(a, L0.w * Sm5(1.0 / L1.y + L1.x, 1.0 / L1.y + L1.x + 4.0, d));   // the deck closes the covered ground at any zoom
                        a = 1 - pow(saturate(1 - a), graze);
                        T0 *= 1 - a;
                        // an explored surface standing in front of the sheet (2 x 2 average): not covered by it
                        float4 vv = smoothstep(-2.0, 2.0, dS - tk);
                        a *= max(coverP, 0.25 * (vv.x + vv.y + vv.z + vv.w));
                        aOut[k] = a;
                        [branch] if (a > 1e-4)
                        {
                            float Hh, cav, thick, lam, fine = 0;
                            float2 gW = 0;
                            float4 sD = float4(0.5, 0.5, 0.5, 0.5);
                            if (k < 3)
                            {
                                // the light reads the height 1.5 mips softer (round billows, no hairline creases)
                                float4 s15 = SAMPLE_TEXTURE2D_LOD(_OzFowSheet, sampler_OzFowSheet, uvk, lodB + 1.5);
                                Hh = s15.r; cav = s.g;
                                thick = Sm5(0, 0.35, Hh - thr);
                                fine = thick * (0.45 + 0.55 * Hh);
                                float2 g1 = Slope(s15, gp) * float2(L0.z, 1) * (L0.y * L2.x * (0.4 + 0.6 * c));   // the relief flattens only partly near the border (no flat band)
                                gW = Unrot(g1, cs);
                                if (quality == 0)
                                {   // the fine cauliflower: the same sheet 3.7 x smaller, turned 71 deg, drifting 1.3 x faster
                                    float2 csF = _OzFowRot[k].zw;
                                    float2 uvF = Rot(Xw, csF) * gsc * FineScale + _OzFowOfs[k].zw;
                                    sD = SAMPLE_TEXTURE2D_GRAD(_OzFowSheet, sampler_OzFowSheet, uvF, Rot(dXx, csF) * gsc * FineScale, Rot(dXy, csF) * gsc * FineScale);
                                    gW += Unrot(Slope(sD, gp) * float2(L0.z, 1) * (L0.y * FineScale * L3.z * fine), csF);
                                }
                            }
                            else
                            {
                                Hh = s.r; cav = 0.5; thick = Sm5(0, 0.35, s.r - thr);
                            }
                            // the wind streaks (14 m tile): tone and a little relief
                            float2 csS = _OzFowRot2[k].xy;
                            float2 gss = float2(L0.z, 1) / StreakTile;
                            float2 uvS = Rot(Xw, csS) * gss + _OzFowOfs2[k].xy;
                            float lodS = 0.5 * log2(max(max(dot(Rot(dXx, csS) * gss, Rot(dXx, csS) * gss), dot(Rot(dXy, csS) * gss, Rot(dXy, csS) * gss)) * 262144.0, 1e-8)) + 0.5;
                            float4 st = SAMPLE_TEXTURE2D_LOD(_OzFowStreak, sampler_OzFowStreak, uvS, lodS);
                            gW += Unrot(Slope(st, _OzFowGPack.y) * gss * (0.05 * thick), csS);
                            float Hd = Hh + L4.x * (sD.r - 0.5) * 2 * fine + L4.y * (st.g - 0.5) * 2;
                            float3 N = normalize(float3(-gW.x * L2.y, 1, -gW.y * L2.y));
                            lam = saturate((dot(N, L) + 0.3) / 1.3);
                            // self shadow: the sheet's own height towards the sun (1.5, 4, 9 m; one and two taps on MEDIUM and LOW)
                            float vis = 1;
                            [branch] if (k < 3 && L2.z > 0)
                            {
                                float occ = 0, ws = 0;
                                [unroll] for (int i = 0; i < 3; i++)
                                {
                                    float dd = i == 0 ? 1.5 : i == 1 ? 4.0 : 9.0, wt = i == 0 ? 0.40 : i == 1 ? 0.35 : 0.25;
                                    [branch] if (i < 3 - quality)
                                    {
                                        float2 uvs = Rot(Xw + sdir * dd, cs) * gsc + _OzFowOfs[k].xy;
                                        float hs = SAMPLE_TEXTURE2D_LOD(_OzFowSheet, sampler_OzFowSheet, uvs, lodB + 1.0 + i).r;
                                        occ += wt * smoothstep(0.0, 1.0, (hs - Hh) * L2.x * (0.4 + 0.6 * c) - dd * tanE); ws += wt;
                                    }
                                }
                                vis = 1 - L2.z * occ / max(ws, 1e-3);
                            }
                            // the shadows of the sheets above (the two upper sheets cast; on MEDIUM and LOW only the top one)
                            [unroll] for (int j = 0; j < 2; j++)
                            {
                                [branch] if (j < k && LAY(j, 2).w > 0 && (quality == 0 || j == 0))
                                {
                                    float2 Xj = X + L.xz / Ly * (LAY(j, 0).x - L0.x);
                                    float lodJ = log2(max(fp * 1024.0 * LAY(j, 0).y, 1e-4)) + 2.0;
                                    vis *= 1 - LAY(j, 2).w * AlphaAt(j, Xj, lodJ, 4.0 * skin);
                                }
                            }
                            vis = lerp(1.0, vis, shadowK);
                            // the height tone darkens the low cloud between the crowns; thin cloud (a puff's skin, the thinning bank at the border)
                            // takes a mid tone, so the border is neither a dark moat nor a bright halo ring
                            float hT = lerp(0.7, L3.y + (1 - L3.y) * smoothstep(0.05, 0.95, Hd), thick);
                            float eT = (0.86 + 0.14 * thick) * L3.x;
                            float3 top = _OzFowTop.rgb, shade = _OzFowShade.rgb;
                            if (k == 3) { top = lerp(top, _OzFowMistTint.rgb, _OzFowMistTint.a); shade = lerp(shade, _OzFowMistTint.rgb, _OzFowMistTint.a); }
                            float3 col = (top * sunC * ((0.12 + 0.88 * lam) * vis * hT) + shade * skyC * ((0.4 + 0.6 * cav) * (0.55 + 0.45 * hT))) * eT
                                       + _OzFowRim.rgb * sunC * (L3.w * fwd * (1 - thick) * vis);
                            [branch] if (_OzFowGlowP.y > 0.5)
                            {   // L07: smoky crowns away from the lava, the lava's orange-red light from below in the gaps and undersides
                                float gm = SAMPLE_TEXTURE2D_LOD(_OzFowGlow, sampler_LinearClamp, FieldUv(X), 0).r;
                                if (k == 0) col *= 1 - _OzFowGround.z * (1 - saturate(gm * 3));
                                float flick = 1 - _OzFowGlowP.z + _OzFowGlowP.z * sin(6.2831853 * _OzFowGlowP.w + 0.21 * (X.x + X.y));
                                col += _OzFowGlowCol.rgb * (_OzFowGlowCol.a + gm) * exp(-L0.x * _OzFowGlowP.x) * (0.5 + 0.5 * (1 - thick)) * flick;
                            }
                            [branch] if (_OzFowFlash.w > 0.001)
                            {   // L17: a mid / close storm flash lights the cloud from inside round its point
                                float3 fd = float3(X.x, _OzFowY0 + L0.x, X.y) - _OzFowFlash.xyz;
                                col += FlashCol * _OzFowFlash.w * exp(-dot(fd, fd) / 625.0) * (k == 0 ? 0.6 : 1.0);
                            }
                            col = min(col * _OzFowSkyTint.a, _OzFowGround.w);
                            S += T * a * col; T *= 1 - a;
                        }
                    }
                }

                // soft cloud shadows of the two upper sheets on the open ground beside the bank (by day; faded in from the reach, no line)
                float sh = 1;
                [branch] if (!sky && _OzFowGround.x > 0 && dP > -_OzFowGround.y && dP < 6.0 && T > 0.003)
                {
                    float gate = saturate((L.y - 0.03) * 8) * saturate(sunLuma / 0.5) * saturate(_OzFowNight.x) * Sm5(-_OzFowGround.y, 8.0 - _OzFowGround.y, dP);
                    [branch] if (gate > 0.001)
                    {
                        float yP = P.y - _OzFowY0;
                        float fpG = qp * max(cam.y - P.y, 0.1);
                        float skinG = 4.0 * max(_OzFowSkin.x * fpG, _OzFowSkin.y);
                        [unroll] for (int j = 0; j < 2; j++)
                        {
                            float2 Xj = P.xz + L.xz / Ly * (LAY(j, 0).x - yP);
                            float lodJ = log2(max(fpG * 1024.0 * LAY(j, 0).y, 1e-4)) + 2.5;
                            sh *= 1 - _OzFowGround.x * gate * AlphaAt(j, Xj, lodJ, skinG);
                        }
                    }
                }

                // 1.4 fps_view (View/OzFpsView.cs): a camera standing under the sheets, the hidden first-person view (_OzFowUnder.x = 1; every other
                // camera has 0 and skips all of this). The sheets are drawn only for a camera above them (Hk > 0.5), so from the ground the covered
                // world would stand open. Here the ground not explored yet carries a wall of cloud from the blanket floor up to _OzFowUnder.y m: the
                // view ray is walked over the signed distance (sphere tracing on Dist: half the way to the deck's start, at least 1 m, inside its ramp 0.5 m,
                // + 2 % of the way on the ground; its end read too) to the surface it meets (the sky: _OzFowUnder.z m) or the wall's top; the deepest cover met on the way, the
                // surface's own included, closes the pixel on the deck's ramp (its d0 .. 4 m past where the deck closes the covered ground). So the
                // covered ground, everything standing on it and the sky low over it are cloud, as the RTS camera sees them; explored ground stays.
                [branch] if (_OzFowUnder.x > 0.5 && T > 0.003)
                {
                    float4 W0 = LAY(2, 0), W1 = LAY(2, 1), W3 = LAY(2, 3);
                    float u0 = W1.x, u1 = 1.0 / max(W1.y, 1e-4) + W1.x + 4.0;
                    float topY = _OzFowY0 + _OzFowUnder.y;
                    float tEnd = sky ? _OzFowUnder.z : dS.x;
                    if (dir.y > 1e-4) tEnd = min(tEnd, max(topY - cam.y, 0.0) / dir.y);
                    float tw = cam.y > topY ? (dir.y < -1e-4 ? (cam.y - topY) / -dir.y : tEnd + 1.0) : 0.0;
                    float hx = max(length(dir.xz), 1e-3);
                    float dm = sky ? -1e4 : dP, tm = sky ? tEnd : dS.x;
                    [loop] for (int n = 0; n < 128 && tw < tEnd && dm < u1; n++)
                    {
                        float dd = Dist(cam.xz + dir.xz * tw);
                        if (dd > dm) { dm = dd; tm = tw; }
                        tw += max(0.5 * (u0 - dd), (dd > u0 ? 0.5 : 1.0) + 0.02 * tw * hx) / hx;              // half steps inside the ramp (its peak)
                    }
                    [branch] if (dm < u1 && tEnd < 1e8) { float de = Dist(cam.xz + dir.xz * tEnd); if (de > dm) { dm = de; tm = tEnd; } }   // the way's end itself
                    float cw = Sm5(u0, u1, dm);
                    // fps_view_fix (a), 7 Nov 2026: the wall closes the covered ground where the RTS camera's deck closes it. The deck (sheet 2) seen
                    // from above is its own eased cover with its threshold falling by that cover over its picture: almost shut 1 m past the hiding
                    // line. The plain ramp above reaches 0.9 only about 5 m in, so a building or a rock 2 - 4 m inside the covered ground stood half
                    // open in the view. Here the deck's own cover at the deepest point the ray met (its flow, wander, threshold and picture, read
                    // 3 mips softer); the larger of the two. Explored ground (dm under the deck's start) is left exactly as before.
                    [branch] if (dm > u0 && cw < 0.999)
                    {
                        float2 Xd = cam.xz + dir.xz * min(tm, tEnd);
                        float4 fd = Flow(Xd);
                        float cd = Sm5u(saturate((dm - _OzFowFlowP.w * fd.a - W1.x) * W1.y));
                        float thd = 1.15 - cd * (1.15 - W1.z) + 0.10 * (fd.b - 0.5);
                        float2 uvd = Rot(Xd + fd.rg * LAY(2, 4).z, _OzFowRot[2].xy) * float2(W0.z, 1) * W0.y + _OzFowOfs[2].xy;
                        float hd = SAMPLE_TEXTURE2D_LOD(_OzFowSheet, sampler_OzFowSheet, uvd, 3.0).r;
                        cw = max(cw, W0.w * Sm5(thd - 0.08, thd + 0.08, hd) * Sm5(0, W1.w, cd));
                    }
                    [branch] if (cw > 1e-4)
                    {
                        float tc = min(tm, tEnd);
                        float yw = saturate((cam.y + dir.y * tc - _OzFowY0) / max(_OzFowUnder.y, 1.0));             // the height on the wall, 0 .. 1
                        float2 Xu = cam.xz + dir.xz * tc;
                        float2 uvw = Rot(Xu, _OzFowRot[2].xy) * float2(W0.z, 1) * W0.y + _OzFowOfs[2].xy + float2(0.0, 0.35 * yw);
                        float4 sw = SAMPLE_TEXTURE2D_LOD(_OzFowSheet, sampler_OzFowSheet, uvw, 5.0);                    // the deck's own picture, soft
                        float hw = lerp(W3.y, 1.0, saturate(0.35 + 0.45 * yw + 0.4 * (sw.r - 0.5)));
                        float lw = saturate((L.y + 0.3) / 1.3);
                        float3 cc = (_OzFowTop.rgb * sunC * ((0.12 + 0.88 * lw) * hw) + _OzFowShade.rgb * skyC * ((0.4 + 0.6 * sw.g) * (0.55 + 0.45 * hw))) * W3.x
                                  + _OzFowRim.rgb * sunC * (0.25 * fwd);
                        cc = min(cc * _OzFowSkyTint.a, _OzFowGround.w);
                        S += T * cw * cc; T *= 1 - cw;
                    }
                }

                // 1.4 see-through (0 = today, untouched): the cloud keeps (1 - _OzFowSee) of its cover everywhere, so the ground, the roads
                // and the buildings under the deep fog show faintly and the soft border keeps its shape (scaled)
                [branch] if (_OzFowSee > 1e-4) { float kc = 1 - _OzFowSee; S *= kc; T = 1 - kc * (1 - T); }

                // 1.5 los_fog (View/OzFogOfWar.Los.cs): explored ground nothing of the player's side sees now (no unit, building, flag or radar circle
                // of his) keeps _OzFowLos.x of the scene's light plus a faint grey veil (a touch of desaturation, scaled by the sky's light so the
                // night stays dark), eased by a smootherstep of the seen-now map read with four bilinear taps 0.6 m apart (soft edges; the map itself
                // eases in time). Under the cloud it only dims what the cloud lets through; the sky is left alone. z = 0: nothing of it runs.
                float kL = 1;
                [branch] if (_OzFowLos.z > 0.5 && !sky)
                {
                    float2 suv = P.xz * _OzFowMap.zw, so = 0.6 * abs(_OzFowMap.zw);
                    float sv = 0.25 * (SAMPLE_TEXTURE2D_LOD(_OzFowSeen, sampler_LinearClamp, suv + so, 0).r
                                     + SAMPLE_TEXTURE2D_LOD(_OzFowSeen, sampler_LinearClamp, suv - so, 0).r
                                     + SAMPLE_TEXTURE2D_LOD(_OzFowSeen, sampler_LinearClamp, suv + float2(so.x, -so.y), 0).r
                                     + SAMPLE_TEXTURE2D_LOD(_OzFowSeen, sampler_LinearClamp, suv + float2(-so.x, so.y), 0).r);
                    float lt = (1 - Sm5u(sv)) * (1 - _OzFowLos.x);                          // the share of the scene's light taken here
                    kL = 1 - lt;
                    [branch] if (_OzFowLos.w > 1e-4)
                    {                                                                                // only where the line-of-sight fog darkens (its eased value), about 3.5 px apart at 1080p, drifting down slowly
                        float per = max(3.0, 3.5 * _ScreenParams.y / 1080.0);
                        float ln = 0.5 + 0.5 * cos(6.2831853 * (input.positionCS.y / per - 0.25 * _Time.y));
                        kL *= 1 - _OzFowLos.w * (1 - Sm5u(sv)) * ln * ln;
                    }
                    S += T * sh * (lt * _OzFowLos.y * _OzFowAmbUp.a) * float3(0.95, 0.98, 1.0);
                }
                if (_OzFowDebug > 0.5)
                {
                    float3 e = _OzFowDebug < 1.5 ? (1 - T).xxx
                             : _OzFowDebug > 3.5 ? (1 - T0).xxx
                             : _OzFowDebug < 2.5 ? float3(1 - T, saturate(0.5 + dP / 64.0), Sm5(-5.0, 4.0, dP))
                             : float3(aOut.x, aOut.y, saturate(aOut.z + 0.5 * aOut.w));
                    return float4(e * _OzFowOn, 1 - _OzFowOn);
                }
                float alpha = T * sh * kL;                                                     // 1.5 los_fog: kL (1 = seen now, no change)
                if (alpha >= 0.99999 && T >= 0.99999) discard;                               // nothing drawn here: no blend write
                if (_OzFowFmt > 0.5)
                {   // below one step of an 11/11/10 bit float target: no banding, no visible grain
                    float bn = LOAD_TEXTURE2D(_OzFowBlue, pix & 63).r - 0.5;
                    S += bn * S * float3(1.0 / 64.0, 1.0 / 64.0, 1.0 / 32.0);
                }
                return float4(S * _OzFowOn, lerp(1, alpha, _OzFowOn));
            }
            ENDHLSL
        }

        // ------------------------------------------------------------------ 1: FieldDown (the reveal map onto the 2 m grid)
        Pass
        {
            Name "FieldDown"
            Blend Off
            HLSLPROGRAM
            #pragma vertex Vert
            #pragma fragment FragDown
            float4 FragDown(Varyings input) : SV_Target
            {
                float2 uv = input.texcoord;
                float x = uv.x / _OzFowFieldRect.z - _OzFowFieldRect.x;                 // world x (m)
                float nz = uv.y / _OzFowFieldRect.w - _OzFowFieldRect.y;                // -z (m)
                float2 muv = float2(x * _OzFowMap.z, -nz * _OzFowMap.w);                // the reveal map's uv (the corner of its 2 x 2 block)
                float m = SAMPLE_TEXTURE2D_LOD(_OzFowMask, sampler_LinearClamp, muv, 0).r;
                return m * FowInside(muv);
            }
            ENDHLSL
        }

        // ------------------------------------------------------------------ 2, 3: FieldBlurH / FieldBlurV (Blur in the include above)
        Pass
        {
            Name "FieldBlurH"
            Blend Off
            HLSLPROGRAM
            #pragma vertex Vert
            #pragma fragment FragH
            float4 FragH(Varyings input) : SV_Target { return Blur(input.texcoord, float2(_OzFowFieldTexel.x, 0)); }
            ENDHLSL
        }
        Pass
        {
            Name "FieldBlurV"
            Blend Off
            HLSLPROGRAM
            #pragma vertex Vert
            #pragma fragment FragV
            float4 FragV(Varyings input) : SV_Target { return Blur(input.texcoord, float2(0, _OzFowFieldTexel.y)); }
            ENDHLSL
        }

        // ------------------------------------------------------------------ 4: FieldDist (the field -> the signed distance, C2, 0.5 m)
        Pass
        {
            Name "FieldDist"
            Blend Off
            HLSLPROGRAM
            #pragma vertex Vert
            #pragma fragment FragDist
            float FieldAt(float2 uv) { return SAMPLE_TEXTURE2D_LOD(_OzFowSrc, sampler_LinearClamp, uv, 0).r; }
            float4 FragDist(Varyings input) : SV_Target
            {
                // a cubic B-spline of the 2 m field from four bilinear taps (C2: the distance has no kink at texel borders)
                float2 p = input.texcoord * _OzFowFieldTexel.zw - 0.5;
                float2 i = floor(p), f = p - i;
                float2 f2 = f * f, f3 = f2 * f;
                float2 w0 = (1.0 - 3.0 * f + 3.0 * f2 - f3) / 6.0;
                float2 w1 = (4.0 - 6.0 * f2 + 3.0 * f3) / 6.0;
                float2 w2 = (1.0 + 3.0 * f + 3.0 * f2 - 3.0 * f3) / 6.0;
                float2 w3 = f3 / 6.0;
                float2 g0 = w0 + w1, g1 = w2 + w3;
                float2 h0 = (i - 0.5 + w1 / max(g0, 1e-6)) * _OzFowFieldTexel.xy;
                float2 h1 = (i + 1.5 + w3 / max(g1, 1e-6)) * _OzFowFieldTexel.xy;
                float s = g0.y * (g0.x * FieldAt(float2(h0.x, h0.y)) + g1.x * FieldAt(float2(h1.x, h0.y)))
                        + g1.y * (g0.x * FieldAt(float2(h0.x, h1.y)) + g1.x * FieldAt(float2(h1.x, h1.y)));
                s = clamp(s, 1e-5, 1 - 1e-5);
                return clamp(-_OzFowEdgeK * log(s / (1 - s)), -60.0, 60.0);
            }
            ENDHLSL
        }
    }
    Fallback Off
}
