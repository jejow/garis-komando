// GarisKomando Unit editor floor styles (1.2 item 6, View/OzUeFloor.cs; spec section 8; prototype C round 2d): the ten
// code-drawn line styles of the playground's floor, as ONE function of the floor point, shared by the floor shader (OzUeFloor.shader)
// and the background popover's thumbnails (OzUeFloorThumb.shader). Plain HLSL, no engine include.
// at the end, drawn with the lines of two of the ten in a dark ink: 11 Snow field = Micro-hex's lines and light effect, 12 Desert dunes =
// Topographic's (View/OzUeBackdrop.cs Looks, light = true), their line layer at UE_LIGHT_INK x the opacity, their vignette softer
// (UeFloorScreen). Styles 1..10 run exactly as before.
// The prototype drew on a 2D canvas: every path stroked in display (sRGB) colour, composited "source-over" in display colour, the
// floor lines on their own layer. This does the same per pixel, in the same order:
//   (1) base colour, (2) a faint tint light round the free field's centre, (3) the line layer (each family a 1 device-pixel line, a
//   3 pixel 5 % glow under the accent families; alpha x 0.5 at the top row .. x 1 at the bottom row; families with an alpha of
//   0.003 .. 0.1 x 1.6; families that get denser than a few pixels fade out (LOD); the layer fades out over the 20 m past the floor's
//   edges), (4) the style's slow light effect, (5) the vignette, (6) the far-edge haze. The result is a display colour (sRGB, 0..1).
// Coordinates: P = (X, Z) metres from the field's centre, X sideways (world x - 160), Z depth (world z + 100, + = north = far).
#ifndef OZ_UE_FLOOR_STYLES_INCLUDED
#define OZ_UE_FLOOR_STYLES_INCLUDED

#define UE_HX 160.0
#define UE_HZ 100.0
#define UE_FD 20.0
#define UE_HEXR 0.5773503
#define UE_PI 3.14159265
#define UE_FAR 10000.0
#define UE_LIGHT_INK 1.5   // 1.3 item 26: a light style's line layer at 1.5 x the opacity (its lines stand as far from the floor as the dark twin's)

// one pixel of the floor
struct UeIn
{
    float2 P;        // the floor point (metres)
    float2 gX, gZ;   // screen derivatives of X and of Z (metres per pixel: ddx, ddy)
    float  H;        // style 4: the contour height field at P
    float2 gH;       // style 4: its screen derivatives
    float2 px;       // the pixel in the field (pixels from the field's top-left, y down)
    float2 rt;       // the pixel in the render target's own frame (the frame of ddx / ddy)
    float2 field;    // the field's size (pixels)
    float2 centre;   // the free field's centre in the field (pixels): the tint light
    float  yf;       // 0 at the field's top row .. 1 at its bottom row
};

// the style and the frame's parameters (set by the script)
struct UeStyle
{
    float  idx;                  // 0..11 (10, 11: the light styles of 1.3 item 26)
    float3 base, tint, hi, c1, c2, c3;
    float  lines;                // 1 = floor lines on (E017)
    float  motion;               // 1 = the light effect on (E019; the script freezes its time while paused)
    float  t;                    // the effect's time (s)
    float4 mA, mB;               // the effect's parameters for this frame (View/OzUeFloor.cs Motion)
    float4 mouse;                // Blueprint: the floor point under the mouse (X, Z, on)
    float4 haze;                 // the far edge's screen row and band height (fractions of the field height), on
    float  contourStep;          // style 4: the height between two neighbour contours
};

struct UeL { float3 p; float a; };   // the line layer: premultiplied display colour over transparent

float UeLen(float2 g) { return max(length(g), 1e-7); }
float UeCov1(float d) { return saturate(1.0 - abs(d)); }                 // a line one pixel wide, d = pixels from its middle
float UeCovW(float d, float w) { return saturate(0.5 * w + 0.5 - abs(d)); }   // a line w pixels wide
float UeLod(float sp, float a, float b) { return saturate((sp - a) / (b - a)); }   // fade a family whose lines are sp pixels apart
float UeBoost(float a) { return (a > 0.003 && a < 0.1) ? a * 1.6 : a; }
bool  UeMul(float k, float m) { float q = max(abs(m), 1e-6); return m != 0.0 && abs(k - q * round(k / q)) < 0.5; }   // the line index k is a multiple of m (m 0: never; HLSL's && evaluates both sides)
void  UeComp(inout UeL L, float3 c, float a) { L.p = L.p * (1.0 - a) + c * a; L.a = L.a * (1.0 - a) + a; }
void  UeOver(inout float3 C, float3 c, float a) { C = C * (1.0 - a) + c * a; }

// one stroked path: alpha a (before the x 1.6 of faint families), d = pixels from the path, glow = the 3 px 5 % stroke under it
void UeStroke(inout UeL L, UeIn f, float3 c, float a, bool glow, float d)
{
    float gv = 0.5 + 0.5 * f.yf;
    a = UeBoost(a);
    if (a <= 0.003) return;
    if (glow) UeComp(L, c, 0.05 * gv * UeCovW(d, 3.0));
    UeComp(L, c, a * gv * UeCov1(d));
}

// pixels from the nearest line u = k * gap of a family (g = u's screen gradient); k = that line's index
float UeLine(float u, float gap, float2 g, out float k)
{
    k = round(u / gap);
    return (u - k * gap) / UeLen(g);
}

// the screen offset (pixels) of a floor offset (the inverse of the screen-to-floor Jacobian)
float2 UeToPx(UeIn f, float2 dW)
{
    float det = f.gX.x * f.gZ.y - f.gX.y * f.gZ.x;
    if (abs(det) < 1e-14) return float2(UE_FAR, UE_FAR);
    return float2(f.gZ.y * dW.x - f.gX.y * dW.y, -f.gZ.x * dW.x + f.gX.x * dW.y) / det;
}

// pixels from the floor segment a - b (along it: across through the gradient; past its ends: to the end point)
float UeSeg(UeIn f, float2 a, float2 b)
{
    float2 ab = b - a;
    float l2 = max(dot(ab, ab), 1e-12);
    float s = dot(f.P - a, ab) / l2;
    if (s < 0.0 || s > 1.0) return length(UeToPx(f, f.P - (s < 0.0 ? a : b)));
    float2 n = float2(-ab.y, ab.x) * rsqrt(l2);
    return abs(dot(f.P - a, n)) / UeLen(n.x * f.gX + n.y * f.gZ);
}

// a square grid family (Pen.grid): lines every gap m except multiples of skip; each axis fades by its own spacing
void UeGrid(inout UeL L, UeIn f, float gap, float skip, float3 c, float a, bool glow, float la, float lb)
{
    float ax = a * UeLod(gap / UeLen(f.gX), la, lb), az = a * UeLod(gap / UeLen(f.gZ), la, lb);
    float kx, kz;
    float dx = UeLine(f.P.x, gap, f.gX, kx), dz = UeLine(f.P.y, gap, f.gZ, kz);
    if (skip > 0.0) { float m = skip / gap; if (UeMul(kx, m)) dx = UE_FAR; if (UeMul(kz, m)) dz = UE_FAR; }
    if (abs(ax - az) < 0.004) { if (ax > 0.003) UeStroke(L, f, c, max(ax, az), glow, min(abs(dx), abs(dz))); }
    else
    {
        if (ax > 0.003) UeStroke(L, f, c, ax, glow, dx);
        if (az > 0.003) UeStroke(L, f, c, az, glow, dz);
    }
}

// pixels from the nearest line n . P = k * gap of a straight family (n unit), skipping indices that are multiples of skip (0 = none)
float UeFamily(UeIn f, float2 n, float gap, float skip)
{
    float k;
    float d = UeLine(dot(n, f.P), gap, n.x * f.gX + n.y * f.gZ, k);
    return (skip > 0.0 && UeMul(k, skip)) ? UE_FAR : d;
}

// a dot lattice (Pen.dots): a square of `size` device pixels on every point of the gap m lattice except where both indices are
// multiples of skip / gap; the coverage of this pixel
float UeDot(UeIn f, float gap, float skip, float size)
{
    float2 q = round(f.P / gap);
    if (skip > 0.0 && UeMul(q.x, skip / gap) && UeMul(q.y, skip / gap)) return 0.0;
    float2 s = UeToPx(f, f.P - q * gap);
    float h = 0.5 * size + 0.5;
    return saturate(h - abs(s.x)) * saturate(h - abs(s.y));
}
void UeDots(inout UeL L, UeIn f, float gap, float skip, float size, float3 c, float a)
{
    if (a <= 0.003) return;                                   // a filled path: no x 1.6
    UeComp(L, c, a * (0.5 + 0.5 * f.yf) * UeDot(f, gap, skip, size));
}

// ---------------------------------------------------------------------------------------------------- hexagons (flat top)
// the hex metric: a flat-topped hexagon of apothem m round the origin is m = max(|z|, 0.866 |x| + 0.5 |z|); n = the active edge's normal
float UeHexM(float2 d, out float2 n)
{
    float sx = d.x < 0.0 ? -1.0 : 1.0, sz = d.y < 0.0 ? -1.0 : 1.0;
    float m1 = abs(d.y), m2 = 0.8660254 * abs(d.x) + 0.5 * abs(d.y);
    if (m1 >= m2) { n = float2(0.0, sz); return m1; }
    n = float2(0.8660254 * sx, 0.5 * sz);
    return m2;
}
// the centre of the 1 m hex cell the point is in (columns 0.866 m apart, every odd column half a metre further)
float2 UeHexCell(float2 P)
{
    float cs = 1.5 * UE_HEXR, i0 = floor(P.x / cs), bd = 1e9;
    float2 best = float2(0.0, 0.0);
    for (int k = 0; k < 2; k++)
    {
        float i = i0 + (float)k;
        float off = abs(i - 2.0 * floor(i * 0.5)) > 0.5 ? 0.5 : 0.0;
        float2 c = float2(i * cs, round(P.y - off) + off);
        float dd = dot(P - c, P - c);
        if (dd < bd) { bd = dd; best = c; }
    }
    return best;
}

// ---------------------------------------------------------------------------------------------------- the contour field (style 4)
float UeHash(int i, int j, int s)
{
    uint h = asuint(i) * 374761393u + asuint(j) * 668265263u + asuint(s) * 1442695041u;
    h = (h ^ (h >> 13)) * 1274126177u;
    return (float)(h ^ (h >> 16)) * (1.0 / 4294967296.0);
}
float UeNoise(float x, float y, int s)
{
    float xi = floor(x), yi = floor(y), xf = x - xi, yf = y - yi;
    float u = xf * xf * (3.0 - 2.0 * xf), v = yf * yf * (3.0 - 2.0 * yf);
    int ix = (int)xi, iy = (int)yi;
    float a = UeHash(ix, iy, s), b = UeHash(ix + 1, iy, s), c = UeHash(ix, iy + 1, s), d = UeHash(ix + 1, iy + 1, s);
    return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v;
}
float UeFbm(float x, float y, int s)
{
    return UeNoise(x, y, s) * 0.58 + UeNoise(x * 2.03, y * 2.03, s + 7) * 0.28 + UeNoise(x * 4.1, y * 4.1, s + 13) * 0.14;
}
// the fixed height field of the Topographic style (contours(), seed fixed)
float UeTopoH(float2 P)
{
    return UeFbm(P.x / 95.0 + 11.3, P.y / 95.0 + 3.7, 5) + 0.22 * UeNoise(P.x / 31.0 + 2.0, P.y / 31.0 + 9.0, 9);
}

// ---------------------------------------------------------------------------------------------------- the line layer
// Tactical map: the four corner brackets round the nearest 100 m crossing (5 m arms, 1.5 m off the corner); pixels from them
float UeBrackets(UeIn f)
{
    float2 q = round(f.P / 100.0) * 100.0, d = f.P - q;
    float2 s = float2(d.x < 0.0 ? -1.0 : 1.0, d.y < 0.0 ? -1.0 : 1.0);
    float2 o = q + s * 1.5;
    return min(UeSeg(f, o, o + float2(s.x * 5.0, 0.0)), UeSeg(f, o, o + float2(0.0, s.y * 5.0)));
}

UeL UeLines(UeIn f, UeStyle s)
{
    UeL L; L.p = float3(0.0, 0.0, 0.0); L.a = 0.0;
    float2 P = f.P;
    int k = (int)(s.idx + 0.5);
    if (k == 0)
    {   // Survey grid: 1 / 10 / 50 m, the 1.2 m + signs at every 10 m crossing (not the 50 m ones) once a metre is 10.8 px or more
        UeGrid(L, f, 1.0, 10.0, s.c1, 0.08, false, 7.0, 14.0);
        UeGrid(L, f, 10.0, 50.0, s.c2, 0.13, false, 7.0, 14.0);
        UeGrid(L, f, 50.0, 0.0, s.c3, 0.18, true, 7.0, 14.0);
        if (0.6 / UeLen(f.gX) >= 6.5)
        {
            float2 q = round(P / 10.0);
            if (!(UeMul(q.x, 5.0) && UeMul(q.y, 5.0)))
            {
                float2 c = q * 10.0;
                UeStroke(L, f, s.c3, 0.11, false, min(UeSeg(f, c - float2(0.6, 0.0), c + float2(0.6, 0.0)), UeSeg(f, c - float2(0.0, 0.6), c + float2(0.0, 0.6))));
            }
        }
    }
    else if (k == 1)
    {   // Dot lattice: 1 m dots, 10 m dots (2 px), 2 m crosses at every 50 m crossing
        UeDots(L, f, 1.0, 10.0, 1.0, s.c1, 0.36 * UeLod(1.0 / UeLen(f.gZ), 6.0, 12.0));
        UeDots(L, f, 10.0, 50.0, 2.0, s.c1, 0.34);
        float2 c = round(P / 50.0) * 50.0;
        UeStroke(L, f, s.c1, 0.27, true, min(UeSeg(f, c - float2(1.0, 0.0), c + float2(1.0, 0.0)), UeSeg(f, c - float2(0.0, 1.0), c + float2(0.0, 1.0))));
    }
    else if (k == 2 || k == 10)
    {   // Micro-hex (and 11. Snow field): 1 m cells, then concentric hexagons round the field centre every 10 m (apothem), every 50 m the accent
        float a = 0.08 * UeLod(1.0 / UeLen(f.gZ), 7.0, 14.0);
        if (a > 0.004)
        {
            float2 n; float m = UeHexM(P - UeHexCell(P), n);
            UeStroke(L, f, s.c1, a, false, (0.5 - m) / UeLen(n.x * f.gX + n.y * f.gZ));
        }
        float2 n2; float hm = UeHexM(P, n2), g = UeLen(n2.x * f.gX + n2.y * f.gZ), r;
        float d10 = UeLine(hm, 10.0, float2(g, 0.0), r);
        if (r < 1.0 || UeMul(r, 5.0)) d10 = UE_FAR;
        UeStroke(L, f, s.c2, 0.15, false, d10);
        float d50 = UeLine(hm, 50.0, float2(g, 0.0), r);
        if (r < 1.0) d50 = UE_FAR;
        UeStroke(L, f, s.c2, 0.24, true, d50);
    }
    else if (k == 3 || k == 11)
    {   // Topographic (and 12. Desert dunes): contours of a fixed height field, every 5th an index line
        float gap = max(s.contourStep, 1e-5), lv = round(f.H / gap);
        float d = (f.H - lv * gap) / UeLen(f.gH);
        if (UeMul(lv, 5.0)) UeStroke(L, f, s.c2, 0.22, true, d);
        else UeStroke(L, f, s.c1, 0.12 * UeLod(2.6 / UeLen(f.gZ), 4.0, 9.0), false, d);
    }
    else if (k == 4)
    {   // Range rings round the field centre: 1 m, spokes every 10 degrees from 5 m out, 5 m, 25 m, 100 m, a 6 m cross in the middle
        float rho = length(P);
        float2 n = rho > 1e-4 ? P / rho : float2(1.0, 0.0);
        float2 gr = n.x * f.gX + n.y * f.gZ;
        float r, a0 = 0.05 * UeLod(1.0 / UeLen(f.gZ), 7.0, 14.0), a1 = 0.09 * UeLod(5.0 / UeLen(f.gZ), 5.0, 10.0);
        float d1 = UeLine(rho, 1.0, gr, r); if (r < 1.0 || UeMul(r, 5.0)) d1 = UE_FAR;
        if (a0 > 0.003) UeStroke(L, f, s.c1, a0, false, d1);
        float ph = atan2(P.y, P.x), pk = round(ph / (UE_PI / 18.0)) * (UE_PI / 18.0);
        float2 dir = float2(cos(pk), sin(pk));
        UeStroke(L, f, s.c1, 0.05, false, UeSeg(f, dir * 5.0, dir * 260.0));
        float d5 = UeLine(rho, 5.0, gr, r); if (r < 1.0 || UeMul(r, 5.0)) d5 = UE_FAR;
        if (a1 > 0.003) UeStroke(L, f, s.c1, a1, false, d5);
        float d25 = UeLine(rho, 25.0, gr, r); if (r < 1.0 || UeMul(r, 4.0)) d25 = UE_FAR;
        UeStroke(L, f, s.c2, 0.17, false, d25);
        float d100 = UeLine(rho, 100.0, gr, r); if (r < 1.0) d100 = UE_FAR;
        UeStroke(L, f, s.c2, 0.24, true, d100);
        UeStroke(L, f, s.c2, 0.26, false, min(UeSeg(f, float2(-3.0, 0.0), float2(3.0, 0.0)), UeSeg(f, float2(0.0, -3.0), float2(0.0, 3.0))));
    }
    else if (k == 5)
    {   // Scan lines: cross lines every 0.5 m, 10 m, 50 m; lengthwise every 10 m, 50 m
        float r;
        float d = UeLine(P.y, 0.5, f.gZ, r); if (UeMul(r, 20.0)) d = UE_FAR;
        float a = 0.085 * UeLod(0.5 / UeLen(f.gZ), 4.0, 8.0);
        if (a > 0.003) UeStroke(L, f, s.c1, a, false, d);
        d = UeLine(P.y, 10.0, f.gZ, r); if (UeMul(r, 5.0)) d = UE_FAR;
        UeStroke(L, f, s.c2, 0.15, false, d);
        UeStroke(L, f, s.c2, 0.24, true, UeLine(P.y, 50.0, f.gZ, r));
        d = UeLine(P.x, 10.0, f.gX, r); if (UeMul(r, 5.0)) d = UE_FAR;
        UeStroke(L, f, s.c1, 0.07, false, d);
        UeStroke(L, f, s.c2, 0.14, false, UeLine(P.x, 50.0, f.gX, r));
    }
    else if (k == 6)
    {   // Triangle mesh: three families at 0 / 60 / 120 degrees, sqrt(3) m apart (a 2 m mesh), every 10th and every 50th brighter
        float h = 1.7320508;
        float2 n0 = float2(0.0, 1.0), n1 = float2(-0.8660254, 0.5), n2 = float2(-0.8660254, -0.5);
        float a = 0.07 * UeLod(h / UeLen(f.gZ), 7.0, 14.0);
        if (a > 0.003) UeStroke(L, f, s.c1, a, false, min(min(abs(UeFamily(f, n0, h, 10.0)), abs(UeFamily(f, n1, h, 10.0))), abs(UeFamily(f, n2, h, 10.0))));
        UeStroke(L, f, s.c2, 0.14, false, min(min(abs(UeFamily(f, n0, h * 10.0, 5.0)), abs(UeFamily(f, n1, h * 10.0, 5.0))), abs(UeFamily(f, n2, h * 10.0, 5.0))));
        UeStroke(L, f, s.c2, 0.22, true, min(min(abs(UeFamily(f, n0, h * 50.0, 0.0)), abs(UeFamily(f, n1, h * 50.0, 0.0))), abs(UeFamily(f, n2, h * 50.0, 0.0))));
    }
    else if (k == 7)
    {   // Blueprint: 1 / 5 / 25 m lines, the floor's border, edge ticks every 5 m (2.5 m long every 25 m, else 1 m)
        UeGrid(L, f, 1.0, 5.0, s.c1, 0.05, false, 7.0, 14.0);
        UeGrid(L, f, 5.0, 25.0, s.c1, 0.10, false, 4.0, 8.0);
        UeGrid(L, f, 25.0, 0.0, s.c1, 0.18, true, 7.0, 14.0);
        float b = min(min(UeSeg(f, float2(-UE_HX, -UE_HZ), float2(UE_HX, -UE_HZ)), UeSeg(f, float2(-UE_HX, UE_HZ), float2(UE_HX, UE_HZ))),
                      min(UeSeg(f, float2(-UE_HX, -UE_HZ), float2(-UE_HX, UE_HZ)), UeSeg(f, float2(UE_HX, -UE_HZ), float2(UE_HX, UE_HZ))));
        UeStroke(L, f, s.c1, 0.22, false, b);
        float tx = clamp(round(P.x / 5.0) * 5.0, -UE_HX, UE_HX), tz = clamp(round(P.y / 5.0) * 5.0, -UE_HZ, UE_HZ);
        float lx = UeMul(tx, 25.0) ? 2.5 : 1.0, lz = UeMul(tz, 25.0) ? 2.5 : 1.0;
        float t = min(min(UeSeg(f, float2(tx, -UE_HZ), float2(tx, -UE_HZ + lx)), UeSeg(f, float2(tx, UE_HZ), float2(tx, UE_HZ - lx))),
                      min(UeSeg(f, float2(-UE_HX, tz), float2(-UE_HX + lz, tz)), UeSeg(f, float2(UE_HX, tz), float2(UE_HX - lz, tz))));
        UeStroke(L, f, s.c1, 0.2, false, t);
    }
    else if (k == 8)
    {   // Tactical map: two 30 m hatched bands, 1 m dots, 10 m squares, 100 m blocks with corner brackets
        float ha = 0.09 * UeLod(0.5 / UeLen(f.gX) * 0.7, 4.0, 8.0);
        if (ha > 0.003)
        {
            float dh = UeFamily(f, float2(0.7071068, -0.7071068), 0.5, 0.0);
            if (abs(P.x) <= 15.0 && abs(P.y) <= UE_HZ) UeStroke(L, f, s.c1, ha, false, dh);
            if (P.y >= 45.0 && P.y <= 75.0 && abs(P.x) <= UE_HX) UeStroke(L, f, s.c1, ha, false, dh);
        }
        UeDots(L, f, 1.0, 10.0, 1.0, s.c1, 0.36 * UeLod(1.0 / UeLen(f.gZ), 6.0, 12.0));
        UeGrid(L, f, 10.0, 100.0, s.c1, 0.14, false, 7.0, 14.0);
        UeGrid(L, f, 100.0, 0.0, s.c2, 0.22, true, 7.0, 14.0);
        UeStroke(L, f, s.c2, 0.24, false, UeBrackets(f));
    }
    else
    {   // Carbon hatch: two diagonal families every 0.75 m, ember squares every 15 m and 75 m
        float a = 0.085 * UeLod(0.75 / UeLen(f.gX) * 0.75, 5.0, 10.0);
        if (a > 0.003) UeStroke(L, f, s.c1, a, false, min(abs(UeFamily(f, float2(0.7071068, 0.7071068), 0.75, 0.0)), abs(UeFamily(f, float2(0.7071068, -0.7071068), 0.75, 0.0))));
        UeGrid(L, f, 15.0, 75.0, s.c2, 0.15, false, 7.0, 14.0);
        UeGrid(L, f, 75.0, 0.0, s.c2, 0.23, true, 7.0, 14.0);
    }
    // the floor ends 20 m past its edges: the lines fade out there (Backdrop.bake edgeFade)
    float fade = saturate((UE_HX + UE_FD - abs(P.x)) / UE_FD) * saturate((UE_HZ + UE_FD - abs(P.y)) / UE_FD);
    L.p *= fade; L.a *= fade;
    if (s.idx > 9.5) { float g = min(UE_LIGHT_INK, 1.0 / max(L.a, 1e-4)); L.p *= g; L.a *= g; }   // 1.3 item 26: the light styles' dark ink, stronger
    return L;
}

// ---------------------------------------------------------------------------------------------------- base, lines, motion
float3 UeFloorBody(UeIn f, UeStyle s)
{
    float3 C = s.base;                                                                   // (1) base
    float R = 0.62 * max(f.field.x, f.field.y);                                         // (2) the faint light in the free field's middle
    UeOver(C, s.tint, 0.05 * saturate(1.0 - length(f.px - f.centre) / max(R, 1.0)));
    if (s.lines < 0.5) return C;
    UeL L = UeLines(f, s);                                                               // (3) the line layer
    C = C * (1.0 - L.a) + L.p;
    int k = (int)(s.idx + 0.5);
    bool live = k == 7;                                                                  // Blueprint's crosshair follows the mouse even with the motion off
    if (s.motion < 0.5 && !live) return C;
    float2 P = f.P;
    if (k == 0 || k == 5)
    {   // a band of the floor re-lit: the lines drawn again additively inside three nested strips round Z = zc (mA: zc, half width, alpha, on)
        if (s.mA.w > 0.5)
        {
            float dz = abs(P.y - s.mA.x), hw = s.mA.y;
            float n = (dz <= hw / 3.0 ? 1.0 : 0.0) + (dz <= hw * 2.0 / 3.0 ? 1.0 : 0.0) + (dz <= hw ? 1.0 : 0.0);
            C = min(C + L.p * (s.mA.z / 3.0 * n), 1.0);
        }
    }
    else if (k == 1)
    {   // the 10 m dots breathe in a slow diagonal wave: 5 brightness steps up to + 6 %
        float2 q = round(P / 10.0) * 10.0;
        float w = 0.5 + 0.5 * sin(s.t / 12.0 * 2.0 * UE_PI - (q.x + q.y) / 45.0);
        float b = min(4.0, floor(w * 5.0));
        if (b >= 1.0) UeOver(C, s.hi, 0.06 * b / 4.0 * (0.4 + 0.6 * f.yf) * UeDot(f, 10.0, 0.0, 2.0));
    }
    else if (k == 2 || k == 10)
    {   // one ring of cells round a cell lights up and fades (mA: the cell's centre, alpha, on)
        if (s.mA.w > 0.5)
        {
            float2 c0 = UeHexCell(P), n; float m = UeHexM(P - c0, n);
            float2 c1 = c0 + n;                                                         // the cell across the nearest edge
            float r0 = length(c0 - s.mA.xy), r1 = length(c1 - s.mA.xy);
            if ((r0 >= 1.6 && r0 <= 2.1) || (r1 >= 1.6 && r1 <= 2.1)) UeOver(C, s.hi, s.mA.z * UeCov1((0.5 - m) / UeLen(n.x * f.gX + n.y * f.gZ)));
        }
    }
    else if (k == 3 || k == 11)
    {   // the index contours shimmer with a slow dash (14 on, 46 off pixels; mA.x = the dash offset in pixels)
        float gap = max(s.contourStep, 1e-5), lv = round(f.H / gap);
        if (UeMul(lv, 5.0))
        {
            float gl = UeLen(f.gH);
            float2 tg = float2(-f.gH.y, f.gH.x) / gl;
            float ph = frac((dot(f.rt, tg) + s.mA.x) / 60.0);
            if (ph < 14.0 / 60.0) UeOver(C, s.hi, 0.06 * UeCovW((f.H - lv * gap) / gl, 1.2));
        }
    }
    else if (k == 4)
    {   // a radar sweep line with a 30 degree fading wake, once per 10 s (mA.x = its angle)
        if (abs(P.x) <= UE_HX + UE_FD && abs(P.y) <= UE_HZ + UE_FD)
        {
            float rho = length(P);
            float dl = fmod(s.mA.x - atan2(P.y, P.x) + 4.0 * UE_PI, 2.0 * UE_PI);
            if (rho <= 260.0 && dl < UE_PI / 6.0) UeOver(C, s.hi, 0.03 * (1.0 - floor(dl / (UE_PI / 60.0)) / 10.0));
            float2 dir = float2(cos(s.mA.x), sin(s.mA.x));
            UeOver(C, s.hi, 0.06 * UeCov1(UeSeg(f, float2(0.0, 0.0), dir * 260.0)));
        }
    }
    else if (k == 6)
    {   // a soft light patch drifts across like cloud light (mA: its screen centre and radii as field fractions; mB.x: alpha, mB.w on)
        if (s.mB.w > 0.5)
        {
            float2 c = s.mA.xy * f.field, r = max(s.mA.zw * f.field.y, 1e-3);
            float rr = length((f.px - c) / r), n = 0.0;
            for (int q = 1; q <= 4; q++) n += rr <= q / 4.0 ? 1.0 : 0.0;
            C = min(C + L.p * (s.mB.x / 4.0 * n), 1.0);
        }
    }
    else if (k == 7)
    {   // a thin crosshair on the floor follows the mouse (the metres are a label of the script)
        if (s.mouse.z > 0.5)
        {
            float d = min(UeSeg(f, float2(-UE_HX - UE_FD, s.mouse.y), float2(UE_HX + UE_FD, s.mouse.y)),
                          UeSeg(f, float2(s.mouse.x, -UE_HZ - UE_FD), float2(s.mouse.x, UE_HZ + UE_FD)));
            UeOver(C, s.c1, 0.16 * UeCov1(d));
        }
    }
    else if (k == 8)
    {   // the corner brackets pulse softly (mA.x = this frame's alpha)
        UeOver(C, s.hi, s.mA.x * UeCovW(UeBrackets(f), 1.4));
    }
    else
    {   // an ember glint runs along the 75 m line nearest the view centre (mA: that line's Z, the glint's X, on)
        if (s.mA.z > 0.5)
        {
            float u = (P.x - (s.mA.y - 7.0)) / 14.0;
            if (u >= 0.0 && u <= 1.0)
            {
                float g = u < 0.6 ? 0.09 * u / 0.6 : 0.09 * (1.0 - u) / 0.4;
                float d = (P.y - s.mA.x) / UeLen(f.gZ);
                UeOver(C, s.hi, g * UeCovW(d, 3.0));
                UeOver(C, s.hi, g * UeCov1(d));
            }
        }
    }
    return C;
}

// ---------------------------------------------------------------------------------------------------- vignette, haze
float3 UeFloorScreen(float3 C, UeIn f, UeStyle s)
{
    float r = length(f.px - f.field * 0.5), r0 = 0.38 * min(f.field.x, f.field.y), r1 = 0.62 * length(f.field);
    float vk = s.idx > 9.5 ? 0.18 : 0.42;                                               // 1.3 item 26: a light floor's vignette is softer
    C *= 1.0 - vk * saturate((r - r0) / max(r1 - r0, 1.0));                            // (5) vignette
    if (s.lines > 0.5 && s.haze.z > 0.5)
    {   // (6) the floor's far edge is on screen and the view is not turned: a hi 10 % -> 0 band above it and a 1 px hi line on it
        float yE = s.haze.x * f.field.y, bh = s.haze.y * f.field.y;
        if (f.px.y >= yE - bh && f.px.y <= yE) UeOver(C, s.hi, 0.1 * (f.px.y - (yE - bh)) / max(bh, 1.0));
        UeOver(C, s.hi, 0.18 * UeCov1(f.px.y - yE));
    }
    return C;
}

#endif
