// GarisKomando/UI/UeFloorThumb: one picture of the background popover (1.2 item 6, UI/OzUeBackdropMenu.cs; spec E015, 8.7): the floor
// style drawn by the same function as the floor (OzUeFloorStyles.hlsl) into a RawImage of the HUD canvas, seen through the
// prototype's thumbnail camera (thumb(): a 128 x 72 canvas, pitch 52 degrees, vertical field of view 18 degrees,
// max(1.6, 128 / 58) px per metre on the field's centre, the light effect at 4.2 s). The HUD canvas is drawn after the post chain:
// the picture writes its display colour as it is. Kept in builds by its Resources folder.
Shader "GarisKomando/UI/UeFloorThumb"
{
    Properties
    {
        [PerRendererData] _MainTex ("Texture", 2D) = "white" {}
        [HideInInspector] _UeStyleIdx ("Style 0..11", Float) = 0
        [HideInInspector] _UeBase ("Floor (sRGB)", Vector) = (0.02, 0.035, 0.059, 1)
        [HideInInspector] _UeTint ("Middle light (sRGB)", Vector) = (0.5, 0.69, 0.92, 1)
        [HideInInspector] _UeHi ("Motion highlight (sRGB)", Vector) = (0.66, 0.83, 1, 1)
        [HideInInspector] _UeC1 ("Lines 1 (sRGB)", Vector) = (0.37, 0.56, 0.78, 1)
        [HideInInspector] _UeC2 ("Lines 2 (sRGB)", Vector) = (0.5, 0.69, 0.92, 1)
        [HideInInspector] _UeC3 ("Lines 3 (sRGB)", Vector) = (0.66, 0.83, 1, 1)
        [HideInInspector] _UeOpts ("Lines on, motion on", Vector) = (1, 1, 0, 0)
        [HideInInspector] _UeTime ("Motion time (s)", Float) = 4.2
        [HideInInspector] _UeMotionA ("Motion A", Vector) = (0, 0, 0, 0)
        [HideInInspector] _UeMotionB ("Motion B", Vector) = (0, 0, 0, 0)
        [HideInInspector] _UeContourStep ("Topographic contour step", Float) = 0.0158
        [HideInInspector] _UeThumbCam ("Thumbnail camera: px per metre, target x, target z", Vector) = (2.2, 0, 0, 0)
        [HideInInspector] _UeThumbSize ("Thumbnail canvas (px)", Vector) = (128, 72, 0, 0)
    }
    SubShader
    {
        Tags { "Queue"="Transparent" "IgnoreProjector"="True" "RenderType"="Transparent" "PreviewType"="Plane" "CanUseSpriteAtlas"="True" }
        Cull Off Lighting Off ZWrite Off ZTest [unity_GUIZTestMode]
        Blend SrcAlpha OneMinusSrcAlpha
        Pass
        {
            CGPROGRAM
            #pragma target 3.5
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"
            #include "OzUeFloorStyles.hlsl"

            struct appdata { float4 vertex : POSITION; float4 color : COLOR; float2 uv : TEXCOORD0; };
            struct v2f { float4 pos : SV_POSITION; float4 color : COLOR; float2 uv : TEXCOORD0; };
            float _UeStyleIdx, _UeTime, _UeContourStep;
            float4 _UeBase, _UeTint, _UeHi, _UeC1, _UeC2, _UeC3, _UeOpts, _UeMotionA, _UeMotionB, _UeThumbCam, _UeThumbSize;

            v2f vert(appdata v) { v2f o; o.pos = UnityObjectToClipPos(v.vertex); o.uv = v.uv; o.color = v.color; return o; }

            // the prototype's camera (Cam, not turned): a canvas point (px, y down) -> the floor point under it
            float2 ThumbFloor(float2 vp)
            {
                float W = _UeThumbSize.x, H = _UeThumbSize.y, sp = 0.7880108, cp = 0.6156615;   // sin, cos 52 degrees
                float F = (H * 0.5) / 0.1583844;                                                  // tan 9 degrees
                float dist = F / max(_UeThumbCam.x, 0.01), Hc = dist * sp, Cz = _UeThumbCam.z - dist * cp;
                float a = (vp.x - W * 0.5) / F, b = (vp.y - H * 0.5) / F;
                float t = Hc / max(1e-4, sp + b * cp);
                return float2(_UeThumbCam.y + t * a, Cz + t * (cp - b * sp));
            }

            float3 ToLinear(float3 c) { return lerp(pow((c + 0.055) / 1.055, 2.4), c / 12.92, step(c, 0.04045)); }

            float4 frag(v2f i) : SV_Target
            {
                float2 vp = float2(i.uv.x, 1.0 - i.uv.y) * _UeThumbSize.xy;
                float2 P = ThumbFloor(vp);
                UeIn f;
                f.P = P;
                f.gX = float2(ddx(P.x), ddy(P.x));
                f.gZ = float2(ddx(P.y), ddy(P.y));
                f.H = 0.0; f.gH = float2(1.0, 0.0);
                if ((_UeStyleIdx > 2.5 && _UeStyleIdx < 3.5) || _UeStyleIdx > 10.5) { f.H = UeTopoH(P); f.gH = float2(ddx(f.H), ddy(f.H)); }
                f.px = vp; f.rt = i.pos.xy; f.field = _UeThumbSize.xy; f.centre = _UeThumbSize.xy * 0.5;
                f.yf = saturate(vp.y / _UeThumbSize.y);

                UeStyle s;
                s.idx = _UeStyleIdx;
                s.base = _UeBase.rgb; s.tint = _UeTint.rgb; s.hi = _UeHi.rgb; s.c1 = _UeC1.rgb; s.c2 = _UeC2.rgb; s.c3 = _UeC3.rgb;
                s.lines = _UeOpts.x; s.motion = _UeOpts.y; s.t = _UeTime;
                s.mA = _UeMotionA; s.mB = _UeMotionB; s.mouse = float4(0, 0, 0, 0); s.haze = float4(0, 0, 0, 0);
                s.contourStep = _UeContourStep;

                float3 C = UeFloorScreen(UeFloorBody(f, s), f, s);
            #ifdef UNITY_COLORSPACE_GAMMA
                float3 o = saturate(C);
            #else
                float3 o = ToLinear(saturate(C));
            #endif
                return float4(o, i.color.a);
            }
            ENDCG
        }
    }
    FallBack Off
}
