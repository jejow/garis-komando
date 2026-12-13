using GarisKomando.Sim;
using UnityEngine;
using UnityEngine.UI;

namespace GarisKomando
{
    /// <summary>Score samples and the actual, piecewise-constant DDA decision share the simulation clock.</summary>
    [RequireComponent(typeof(CanvasRenderer))]
    public sealed class AdaptiveTrendGraphic : MaskableGraphic
    {
        ZAdaptiveMission mission;
        OzText time;
        float end;
        int reviews = -1;

        public static AdaptiveTrendGraphic Create(RectTransform parent, ZAdaptiveMission mission, float width, float height)
        {
            Hud.Label(parent, "ScoreKey", "SKOR", 11, OzUi.Amber, 0.1f).At(0, 1, OzH.L, false, 52);
            Hud.Label(parent, "TierKey", "TEKANAN", 11, OzUi.BlueText, 0.1f).At(63, 1, OzH.L, false, 92);
            var rt = Hud.Node("Trend", parent).TL(26, 20, width - 96, height - 23);
            var chart = rt.gameObject.AddComponent<AdaptiveTrendGraphic>();
            chart.raycastTarget = false;
            chart.mission = mission;
            chart.time = Hud.Label(parent, "Range", "", 11, OzUi.Ink2, 0.04f).At(width, 1, OzH.R, false, width - 160);
            for (int i = 0; i < 3; i++)
            {
                float y = 23 + (height - 29) * i / 2;
                Hud.Label(parent, "Score" + i, i == 0 ? "+1" : i == 1 ? "0" : "−1", 11, OzUi.Amber, 0f)
                    .At(19, y, OzH.R, true, 19);
                Hud.Label(parent, "Level" + i, ZAdaptiveMission.Name((ZAdaptiveMission.Tier)(2 - i)), 11, OzUi.BlueText, 0f)
                    .At(width - 60, y, OzH.L, true, 60);
            }
            return chart;
        }

        public void ShowUntil(double seconds)
        {
            float next = Mathf.Max(1, (float)seconds);
            if (reviews == mission.ReviewCount && Mathf.FloorToInt(end) == Mathf.FloorToInt(next)) return;
            reviews = mission.ReviewCount;
            end = next;
            time.Set(reviews == 0 ? "Menunggu evaluasi pertama" : $"0:00  –  {UnitInfo.Duration(end)}");
            SetVerticesDirty();
        }

        protected override void OnPopulateMesh(VertexHelper vh)
        {
            vh.Clear();
            if (mission == null) return;
            Rect r = rectTransform.rect;
            float lo = r.yMin + 3, hi = r.yMax - 3;
            float Score(double score) => Mathf.Lerp(lo, hi, 0.5f + (float)score * 0.5f);
            float Tier(ZAdaptiveMission.Tier tier) => Mathf.Lerp(lo, hi, (int)tier * 0.5f);
            for (int i = -1; i <= 1; i++)
                Line(vh, new Vector2(r.xMin, Score(i)), new Vector2(r.xMax, Score(i)), 1, OzUi.A(OzUi.Khaki, 0.22f));

            // Keep the vertex count bounded even for exceptionally long sessions.
            var samples = mission.History;
            int stride = Mathf.Max(1, Mathf.CeilToInt(samples.Count / 1200f));
            var tier = new Vector2(r.xMin, Tier(ZAdaptiveMission.Tier.Standard));
            var score = Vector2.zero;
            for (int i = 0; i < samples.Count; i += stride)
            {
                var sample = samples[Mathf.Min(i + stride, samples.Count) - 1];
                float x = Mathf.Lerp(r.xMin, r.xMax, (float)sample.Time / end);
                var turn = new Vector2(x, tier.y);
                Line(vh, tier, turn, 2, OzUi.BlueText);
                tier = new Vector2(x, Tier(sample.Difficulty));
                Line(vh, turn, tier, 2, OzUi.BlueText);
                var value = new Vector2(x, Score(sample.Stats.Score));
                if (i > 0) Line(vh, score, value, 2, OzUi.Amber);
                Line(vh, value - Vector2.right * 2, value + Vector2.right * 2, 4, OzUi.Amber);
                score = value;
            }
            Line(vh, tier, new Vector2(r.xMax, tier.y), 2, OzUi.BlueText);
        }

        static void Line(VertexHelper vh, Vector2 a, Vector2 b, float width, Color32 color)
        {
            var d = b - a;
            if (d.sqrMagnitude < 0.0001f) return;
            var normal = new Vector2(-d.y, d.x).normalized * (width * 0.5f);
            int k = vh.currentVertCount;
            vh.AddVert(a - normal, color, Vector2.zero);
            vh.AddVert(a + normal, color, Vector2.zero);
            vh.AddVert(b + normal, color, Vector2.zero);
            vh.AddVert(b - normal, color, Vector2.zero);
            vh.AddTriangle(k, k + 1, k + 2);
            vh.AddTriangle(k, k + 2, k + 3);
        }
    }
}
