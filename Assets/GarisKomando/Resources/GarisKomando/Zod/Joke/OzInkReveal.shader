// alpha = ink.a * saturate((progress * 255 - order * 255 + 1) / 2)   (antics_props_v1 lettering.json "reveal"; order texture R,
// 0..1 = stroke-order position, 1 = never drawn). In Resources so the player build keeps it (Resources.Load<Shader>).
Shader "GarisKomando/UI/InkReveal"
{
    Properties
    {
        [PerRendererData] _MainTex ("Ink", 2D) = "white" {}
        [NoScaleOffset] _OrderTex ("Stroke order (R, linear)", 2D) = "white" {}
        _Progress ("Progress 0..1", Range(0, 1)) = 0
        _Color ("Tint", Color) = (1, 1, 1, 1)
        _StencilComp ("Stencil Comparison", Float) = 8
        _Stencil ("Stencil ID", Float) = 0
        _StencilOp ("Stencil Operation", Float) = 0
        _StencilWriteMask ("Stencil Write Mask", Float) = 255
        _StencilReadMask ("Stencil Read Mask", Float) = 255
        _ColorMask ("Color Mask", Float) = 15
    }
    SubShader
    {
        Tags { "Queue"="Transparent" "IgnoreProjector"="True" "RenderType"="Transparent" "PreviewType"="Plane" "CanUseSpriteAtlas"="True" }
        Stencil { Ref [_Stencil] Comp [_StencilComp] Pass [_StencilOp] ReadMask [_StencilReadMask] WriteMask [_StencilWriteMask] }
        Cull Off
        Lighting Off
        ZWrite Off
        ZTest [unity_GUIZTestMode]
        Blend SrcAlpha OneMinusSrcAlpha
        ColorMask [_ColorMask]

        Pass
        {
            Name "Default"
            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            TEXTURE2D(_MainTex); SAMPLER(sampler_MainTex);
            TEXTURE2D(_OrderTex); SAMPLER(sampler_OrderTex);
            CBUFFER_START(UnityPerMaterial)
                float4 _MainTex_ST; half4 _Color; half _Progress;
            CBUFFER_END
            struct A { float4 positionOS : POSITION; half4 color : COLOR; float2 uv : TEXCOORD0; };
            struct V { float4 positionCS : SV_POSITION; half4 color : COLOR; float2 uv : TEXCOORD0; };
            V vert(A i)
            {
                V o; o.positionCS = TransformObjectToHClip(i.positionOS.xyz); o.color = i.color * _Color; o.uv = i.uv; return o;
            }
            half4 frag(V i) : SV_Target
            {
                half4 ink = SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, i.uv) * i.color;
                half order = SAMPLE_TEXTURE2D(_OrderTex, sampler_OrderTex, i.uv).r;
                ink.a *= saturate((_Progress * 255.0h - order * 255.0h + 1.0h) * 0.5h);
                return ink;
            }
            ENDHLSL
        }
    }
}
