// GarisKomando/UeGhost: the Unit editor's drop preview models (1.2 item 6; View/OzUeGhost.cs, View/OzUePlace.cs): every part of a unit being
// placed drawn as ONE even see-through ghost in its team's colour (_GhostColor: the team's ring colour as drawn, set per material by
// the script), _GhostAlpha opaque (45 % for a unit, 50 % for an empty vehicle or gun). Shaded only by its own form: a fixed soft key
// light from the upper left (no scene light, no shadow, no probe, no ambient occlusion: the same on every graphics preset and by day
// and night) and a lighter rim at the silhouette, so the body reads as clearly as the head and the weapon.
//   pass 0 GhostDepth  (SRPDefaultUnlit): the nearest surface of the part into the depth buffer, no colour;
//   pass 1 GhostColour (UniversalForward): that surface's colour, blended once per pixel (a stencil bit: where two parts or two
//          models overlap the pixel is coloured once, never twice as dark).
// Queue AlphaTest+40 (2490): after the opaque world (the floor, the units) and before the transparent marks; drawn front to back.
// No MotionVectors pass: the motion blur never smears it. No shadow caster: it casts none.
Shader "GarisKomando/UeGhost"
{
    Properties
    {
        _GhostColor ("Ghost colour (the team's ring colour)", Color) = (1, 0.478, 0.369, 1)
        _GhostAlpha ("Opacity", Range(0, 1)) = 0.45
        _GhostShade ("Shade on the side away from the key light (x the colour)", Range(0, 1)) = 0.58
        _GhostRim ("Rim: lighter toward white at the silhouette", Range(0, 1)) = 0.35
    }
    SubShader
    {
        Tags { "RenderType"="Transparent" "Queue"="AlphaTest+40" "RenderPipeline"="UniversalPipeline" "IgnoreProjector"="True" "ForceNoShadowCasting"="True" }

        HLSLINCLUDE
        #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"

        CBUFFER_START(UnityPerMaterial)
            half4 _GhostColor;
            half _GhostAlpha;
            half _GhostShade;
            half _GhostRim;
        CBUFFER_END

        struct A { float4 positionOS : POSITION; float3 normalOS : NORMAL; };
        struct V { float4 positionCS : SV_POSITION; float3 normalWS : TEXCOORD0; float3 positionWS : TEXCOORD1; };

        V vert(A i)
        {
            V o = (V)0;
            o.positionWS = TransformObjectToWorld(i.positionOS.xyz);
            o.positionCS = TransformWorldToHClip(o.positionWS);
            o.normalWS = TransformObjectToWorldNormal(i.normalOS);
            return o;
        }
        ENDHLSL

        // Both faces of every triangle are drawn (Cull Off) and shaded on the side that faces the camera. Some parts carry mirrored
        // faces whose winding and vertex normals disagree (the gatling's crew seat and ammo box: 32 % of its turret part; a part of the
        // howitzer and of the missile cannon): with the back faces culled the ghost showed their far inside, lit and rimmed from behind,
        // as a paler patch. Now the depth pass keeps the true nearest surface and the colour pass turns the normal to the camera.
        Pass
        {
            Name "GhostDepth"
            Tags { "LightMode"="SRPDefaultUnlit" }
            ZWrite On
            ZTest LEqual
            ColorMask 0
            Cull Off
            HLSLPROGRAM
            #pragma target 3.5
            #pragma vertex vert
            #pragma fragment frag
            half4 frag(V i) : SV_Target { return 0; }
            ENDHLSL
        }

        Pass
        {
            Name "GhostColour"
            Tags { "LightMode"="UniversalForward" }
            ZWrite Off
            ZTest LEqual
            Cull Off
            Blend SrcAlpha OneMinusSrcAlpha
            Stencil { Ref 128 ReadMask 128 WriteMask 128 Comp NotEqual Pass Replace }
            HLSLPROGRAM
            #pragma target 3.5
            #pragma vertex vert
            #pragma fragment frag

            half4 frag(V i) : SV_Target
            {
                float3 v = GetWorldSpaceNormalizeViewDir(i.positionWS);
                float3 fn = normalize(cross(ddy(i.positionWS), ddx(i.positionWS)));           // the triangle's own normal, turned toward the camera
                if (dot(fn, v) < 0.0) fn = -fn;
                float3 n = normalize(i.normalWS);
                if (dot(n, fn) < 0.0) n = -n;                                                  // the vertex normal on the side that faces the camera
                const float3 key = normalize(float3(-0.35, 0.85, -0.30));                     // a fixed key light from the upper left
                half lit = (half)saturate(dot(n, key) * 0.5 + 0.5);                          // wrapped: the far side keeps _GhostShade, never black
                half facing = (half)saturate(dot(n, v));
                half3 c = _GhostColor.rgb * lerp(_GhostShade, 1.0h, lit);
                half rim = pow(1.0h - facing, 3.0h) * _GhostRim;                              // the silhouette a little lighter: the outline reads on the dark floor
                c = lerp(c, half3(1.0h, 1.0h, 1.0h), rim);
                return half4(c, _GhostAlpha);
            }
            ENDHLSL
        }
    }
    FallBack Off
}
