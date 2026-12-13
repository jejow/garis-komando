// GarisKomando Unit editor floor (1.2 item 6, View/OzUeFloor.cs): the colour the floor must write so that the camera's post chain
// (Settings/GarisKomando_PostFX: vignette, post exposure, white balance, contrast, saturation, ACES tonemapping) SHOWS the floor's design
// colour. Without it the ACES curve, whose toe is black under about 0.003, would show the prototype's floors (#05090F with lines a few
// grey levels above it) as plain black. This runs URP's own HDR grading steps backwards (Shaders/PostProcessing/LutBuilderHdr.shader
// ColorGrade + Tonemap, Common.hlsl ApplyVignette / ApplyColorGrading), in reverse order, with the volume stack's values the script
// reads every frame (View/OzUeFloor.cs Grade). The curves, lift / gamma / gain, split toning, channel mixer and hue shift are
// taken as their defaults (the game's profile leaves them there; the script logs it once if a profile does not).
// tools/p2_floor_reference.py checks it: the forward chain (a port of URP's) applied to this inverse gives the design colour back.
#ifndef OZ_UE_GRADE_INVERSE_INCLUDED
#define OZ_UE_GRADE_INVERSE_INCLUDED

#include "Packages/com.unity.render-pipelines.core/ShaderLibrary/Color.hlsl"

// _UeGradeA: x the post exposure (linear factor), y contrast (1 + c / 100), z saturation (1 + s / 100),
//            w the chain: 0 no post-processing, 1 HDR grading + ACES, 2 HDR grading + Neutral, 3 HDR grading without a tonemap
// _UeGradeB: xyz the white balance's LMS factors (ColorUtils.ColorBalanceToLMSCoeffs)
// _UeGradeC: xyz the colour filter (linear)
// _UeVig1:   xyz the vignette's colour, w its roundness factor (the aspect ratio when rounded, else 1)
// _UeVig2:   xy its centre, z intensity x 3 (0 = no vignette), w smoothness x 5

// the inverses of ACES.hlsl's XYZ_2_REC709_MAT and D60_2_D65_CAT
static const float3x3 UE_REC709_2_XYZ = {
    0.4123907993, 0.3575843394, 0.1804807884,
    0.2126390059, 0.7151686788, 0.0721923154,
    0.0193308187, 0.1191947798, 0.9505321523 };
static const float3x3 UE_D65_2_D60 = {
    1.0130349239, 0.0061053088, -0.0149709642,
    0.0076982301, 0.9981648309, -0.0050322002,
   -0.0028413125, 0.0046851556,  0.9245066521 };

// the fitted RRT + ODT curve of AcesTonemap, y = (x (x + a) - b) / (x (c x + d) + e), solved for x (its positive root)
float UeAcesCurveInv(float y)
{
    const float a = 0.0245786, b = 0.000090537, c = 0.983729, d = 0.4329510, e = 0.238081;
    y = clamp(y, 0.0, 0.99);
    float A = c * y - 1.0, B = d * y - a, Q = e * y + b;
    return (-B - sqrt(max(B * B - 4.0 * A * Q, 0.0))) / (2.0 * A);
}

// AcesTonemap's glow module and red modifier taken out again (a few fixed-point steps: both depend on the colour they change)
float3 UeAcesUndoGlowRed(float3 m)
{
    float3 x = m;
    [unroll] for (int i = 0; i < 3; i++)
    {
        float sat = rgb_2_saturation(x);
        float s = sigmoid_shaper((sat - 0.4) / 0.2);
        float glow = 1.0 + glow_fwd(rgb_2_yc(x), RRT_GLOW_GAIN * s, RRT_GLOW_MID);
        float3 g = x * glow;
        float ch = center_hue(rgb_2_hue(g), RRT_RED_HUE);
        float hw = smoothstep(0.0, 1.0, 1.0 - abs(2.0 * ch / RRT_RED_WIDTH)); hw *= hw;
        float kk = hw * sat * (1.0 - RRT_RED_SCALE);
        g.r = (m.r - kk * RRT_RED_PIVOT) / max(1.0 - kk, 1e-4);
        g.gb = m.gb;
        x = g / glow;
    }
    return x;
}

// display linear (Rec.709) -> the ACEScg colour that AcesTonemap (fitted) turns into it
float3 UeUndoAces(float3 D)
{
    float3 XYZ = mul(UE_D65_2_D60, mul(UE_REC709_2_XYZ, D));
    float3 lin = mul(XYZ_2_AP1_MAT, XYZ);
    float Y = dot(lin, AP1_RGB2Y);
    lin = Y + (lin - Y) / ODT_SAT_FACTOR;
    XYZ = mul(AP1_2_XYZ_MAT, lin);
    float3 xyY = XYZ_2_xyY(XYZ);
    xyY.z = pow(max(xyY.z, 0.0), 1.0 / DIM_SURROUND_GAMMA);
    lin = mul(XYZ_2_AP1_MAT, xyY_2_XYZ(xyY));
    float3 x = float3(UeAcesCurveInv(lin.r), UeAcesCurveInv(lin.g), UeAcesCurveInv(lin.b));
    Y = dot(x, AP1_RGB2Y);
    x = Y + (x - Y) / RRT_SAT_FACTOR;
    return mul(AP0_2_AP1_MAT, UeAcesUndoGlowRed(mul(AP1_2_AP0_MAT, x)));
}

// display linear -> the colour the Neutral tonemap turns into it (bisection per channel; not used by the game's profile)
float UeNeutralOne(float x)
{
    const float a = 0.2, b = 0.29, c = 0.24, d = 0.272, e = 0.02, f = 0.3;
    float ws = 1.0 / NeutralCurve((5.3).xxx, a, b, c, d, e, f).x;
    return NeutralCurve((x * ws).xxx, a, b, c, d, e, f).x * ws;
}
float3 UeUndoNeutral(float3 D)
{
    float3 o;
    [unroll] for (int k = 0; k < 3; k++)
    {
        float lo = 0.0, hi = 8.0, y = D[k];
        for (int i = 0; i < 20; i++) { float m = 0.5 * (lo + hi); if (UeNeutralOne(m) < y) lo = m; else hi = m; }
        o[k] = 0.5 * (lo + hi);
    }
    return o;
}

// ColorGrade backwards (ACES workflow): ACEScg out -> the linear Rec.709 colour that went into the LUT
float3 UeUndoGradeAces(float3 g, float4 A, float4 B, float4 C)
{
    float luma = dot(g, AP1_RGB2Y);
    g = luma + (g - luma) / max(A.z, 1e-3);                            // global saturation
    g /= max(C.xyz, 1e-4);                                             // colour filter
    float3 lg = ACES_to_ACEScc(mul(AP1_2_AP0_MAT, g));
    lg = (lg - ACEScc_MIDGRAY) / max(A.y, 1e-3) + ACEScc_MIDGRAY;     // contrast (in ACEScc, round the middle grey)
    float3 c = mul(AP0_2_sRGB, ACEScc_to_ACES(lg));
    return LMSToLinear(LinearToLMS(c) / max(B.xyz, 1e-4));             // white balance
}
// ColorGrade backwards (the other workflows: contrast in LogC)
float3 UeUndoGradeLinear(float3 g, float4 A, float4 B, float4 C)
{
    float luma = Luminance(g);
    g = luma + (g - luma) / max(A.z, 1e-3);
    g /= max(C.xyz, 1e-4);
    float3 lg = LinearToLogC(max(g, 0.0));
    lg = (lg - ACEScc_MIDGRAY) / max(A.y, 1e-3) + ACEScc_MIDGRAY;
    g = LogCToLinear(lg);
    return LMSToLinear(LinearToLMS(g) / max(B.xyz, 1e-4));
}

// the scene colour (linear) the post chain shows as `display` (linear Rec.709) at the normalised screen point uv (0, 0 = bottom left)
float3 UeUndoPost(float3 display, float2 uv, float4 A, float4 B, float4 C, float4 V1, float4 V2)
{
    float3 c = max(display, 0.0);
    if (A.w < 0.5) return c;
    if (A.w < 1.5) c = UeUndoGradeAces(UeUndoAces(c), A, B, C);
    else if (A.w < 2.5) c = UeUndoGradeLinear(UeUndoNeutral(c), A, B, C);
    else c = UeUndoGradeLinear(c, A, B, C);
    c /= max(A.x, 1e-4);                                               // post exposure (applied before the LUT)
    if (V2.z > 0.0)
    {                                                                  // the vignette (applied before the exposure and the LUT)
        float2 dd = abs(uv - V2.xy) * V2.z;
        dd.x *= V1.w;
        float vf = pow(saturate(1.0 - dot(dd, dd)), V2.w);
        c /= max(lerp(V1.xyz, (1.0).xxx, vf), 1e-3);
    }
    return max(c, 0.0);
}

#endif
