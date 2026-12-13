using System;
using System.Linq;
using GarisKomando.Sim;
using UnityEngine;

namespace GarisKomando
{
    public partial class GarisKomandoMainMenu
    {
        HudButton adaptiveMissionButton;
        OzText adaptiveGuide;

        void BuildAdaptiveMissionButton(RectTransform parent)
        {
            var bounds = new OzRect(OzAnchor.TR, 1558, 174, 242, 30);
            adaptiveMissionButton = SmallButton(parent, "AdaptiveMission", "MISI ADAPTIF", bounds,
                View.Select, Side.Any, ToggleAdaptiveMission, 12, 0.1f);
            Hud.Keycap(adaptiveMissionButton.Content, "Key", "J", bounds.w - 9, (bounds.h - 14) * 0.5f);
            adaptiveGuide = Hud.Label(parent, "AdaptiveGuide", "", 12, OzUi.Ink2, 0.025f, OzStyle.Plain)
                .At(XR(bounds.x - 16), bounds.y + 15, OzH.R, true, Mathf.Min(680, CW - 500));
            RefreshAdaptiveMissionButton();
        }

        void RefreshAdaptiveMissionButton()
        {
            bool supported = ZAdaptiveMission.MapFile(levels[focusCard].Id) != null;
            adaptiveMissionButton.Rt.gameObject.SetActiveFast(supported);
            adaptiveGuide.rectTransform.gameObject.SetActiveFast(supported);
            if (!supported) return;
            adaptiveGuide.Set("CPU menentukan lawan dasar. Misi Adaptif menyesuaikan jumlah, jeda dan taktik regu tiap 30 detik.");
            bool active = PlayerPrefs.GetInt(ZAdaptiveMission.Preference, 0) == 1;
            adaptiveMissionButton.Label.Set(active ? "MISI ADAPTIF  AKTIF" : "MISI ADAPTIF  NONAKTIF");
            SetSelected(adaptiveMissionButton, active);
        }

        void ToggleAdaptiveMission()
        {
            if (ZAdaptiveMission.MapFile(levels[focusCard].Id) == null) return;
            bool active = PlayerPrefs.GetInt(ZAdaptiveMission.Preference, 0) != 1;
            PlayerPrefs.SetInt(ZAdaptiveMission.Preference, active ? 1 : 0);
            PlayerPrefs.Save();
            RefreshAdaptiveMissionButton();
            Sfx(active ? "ui_toggle_on" : "ui_toggle_off");
        }
    }

    public partial class GarisKomandoHud
    {
        static readonly OzRect AdaptivePanelRect = new OzRect(OzAnchor.TC, 690, 110, 540, 132);
        const float TrendHeight = 104;
        RectTransform adaptiveMissionPanel, trendPanel, orderMarker;
        AdaptiveTrendGraphic trend;
        HudButton trendButton, orderButton;
        OzText adaptiveTier, adaptiveMetrics, adaptiveNextWave, adaptiveLastWave, orderStatus;
        int adaptiveSecond = -1, adaptiveWaveShown, inspectedOrder = -1;
        float markerUntil;

        float AdaptiveMessageOffset => adaptiveMissionPanel && adaptiveMissionPanel.gameObject.activeSelf &&
            !OzHudLayout.Moved(OzPanel.Messages)
            ? AdaptivePanelRect.y + adaptiveMissionPanel.sizeDelta.y + 8f + OzHudLayout.ToastRise - OzLayout.Toast.y : 0f;

        void BuildAdaptiveMissionPanel()
        {
            var m = W.AdaptiveMission;
            if (m == null) return;

            adaptiveMissionPanel = Hud.Node("AdaptiveMission", Root).Place(AdaptivePanelRect);
            AddBlocker(adaptiveMissionPanel);
            Hud.Plate(adaptiveMissionPanel, "md", 0f, OzUi.Amber);
            Hud.Label(adaptiveMissionPanel, "Title", $"MISI ADAPTIF  ·  SEED {m.Seed}", 14, OzUi.Amber, 0.06f, OzStyle.Plain)
                .At(14, 10, OzH.L, false, 240);
            adaptiveTier = Hud.Label(adaptiveMissionPanel, "Tier", "", 13, OzUi.Ink, 0.06f, OzStyle.Plain)
                .At(526, 10, OzH.R, false, 264);
            adaptiveMetrics = Row("Performance", 32, OzUi.Ink2);
            adaptiveNextWave = Row("NextWave", 53, OzUi.Ink);
            adaptiveLastWave = Row("LastWave", 74, OzUi.Ink2);
            trendButton = HudButton.Make(adaptiveMissionPanel, "TrendButton", "GRAFIK DDA", new Vector2(110, 25),
                HudButtonKind.Small, 11, 0.06f);
            trendButton.Rt.TL(14, 96, 110, 25);
            trendButton.Tooltip = "GRAFIK DDA|Garis emas menunjukkan skor evaluasi. Garis biru menunjukkan tingkat tekanan CPU.|";
            trendButton.OnClick = _ => ToggleTrend();
            orderButton = HudButton.Make(adaptiveMissionPanel, "Orders", "SOROT REGU", new Vector2(134, 25),
                HudButtonKind.Small, 11, 0.06f);
            orderButton.Rt.TL(130, 96, 134, 25);
            orderButton.Tooltip = "PERINTAH NPC|Klik untuk beralih regu. Garis di minimap menghubungkan titik masuk dan tujuan awal.|";
            orderButton.OnClick = _ => InspectOrder(inspectedOrder + 1);
            orderButton.Interactable = false;
            orderButton.Refresh();
            orderStatus = Hud.Label(adaptiveMissionPanel, "Status", "", 11, OzUi.AmberHi, 0.01f, OzStyle.Plain)
                .At(526, 108, OzH.R, true, 253);
            trendPanel = Hud.Node("History", adaptiveMissionPanel).TL(14, 132, 512, TrendHeight - 12);
            trend = AdaptiveTrendGraphic.Create(trendPanel, m, 512, TrendHeight - 12);
            trendPanel.gameObject.SetActive(false);
            TickAdaptiveMissionPanel();

            OzText Row(string name, int y, Color color) =>
                Hud.Label(adaptiveMissionPanel, name, "", 12, color, 0.02f, OzStyle.Plain)
                    .At(14, y, OzH.L, false, 512);
        }

        void ToggleTrend()
        {
            bool show = !trendPanel.gameObject.activeSelf;
            trendPanel.gameObject.SetActive(show);
            trendButton.Selected = show;
            trendButton.Label.Set(show ? "TUTUP GRAFIK" : "GRAFIK DDA");
            trendButton.Refresh();
            adaptiveMissionPanel.sizeDelta = new Vector2(AdaptivePanelRect.w, AdaptivePanelRect.h + (show ? TrendHeight : 0));
            if (show) trend.ShowUntil(W.Time);
        }

        // These are the issued orders, not a live tracker. Never reveal a moving unit through fog or a missing radar.
        void InspectOrder(int index)
        {
            var m = W.AdaptiveMission;
            if (m == null || m.LastWave.Count == 0 || W.GameOver || Modal) return;
            inspectedOrder = index % m.LastWave.Count;
            var order = m.LastWave[inspectedOrder];
            orderButton.Label.Set($"REGU {inspectedOrder + 1}/{m.LastWave.Count}   →");
            if (rts) rts.FlyTo(ZGame.PxToWorld(order.GoalX, order.GoalY));
            if (Minimap && Minimap.MapRect)
            {
                Minimap.PingAlert(order.GoalX, order.GoalY);
                ShowOrderMarker(Minimap.PxToLocal(order.X, order.Y), Minimap.PxToLocal(order.GoalX, order.GoalY));
            }
            UpdateOrderStatus(m);
        }

        void ShowOrderMarker(Vector2 start, Vector2 goal)
        {
            if (!orderMarker)
            {
                orderMarker = Hud.Node("AdaptiveOrder", Minimap.MapRect);
                orderMarker.Anchor(Vector2.zero, new Vector2(0f, 0.5f), Vector2.zero, Vector2.zero);
                Hud.Img(orderMarker, "Outline", OzUi.GM950).rectTransform.Fill(-1, -1, -1, -1);
                Hud.Img(orderMarker, "Direction", OzUi.Amber).rectTransform.Fill();
                var pin = Hud.Img(orderMarker, "Target", OzUi.AmberHi).rectTransform;
                pin.Anchor(new Vector2(1, 0.5f), Vector2.one * 0.5f, Vector2.zero, new Vector2(8, 8));
                pin.localRotation = Quaternion.Euler(0, 0, 45);
            }
            Vector2 d = goal - start;
            orderMarker.anchoredPosition = start;
            orderMarker.sizeDelta = new Vector2(d.magnitude, 2);
            orderMarker.localRotation = Quaternion.Euler(0, 0, Mathf.Atan2(d.y, d.x) * Mathf.Rad2Deg);
            orderMarker.SetAsLastSibling();
            orderMarker.gameObject.SetActiveFast(true);
            markerUntil = Time.unscaledTime + 8f;
        }

        void UpdateOrderStatus(ZAdaptiveMission m)
        {
            if (inspectedOrder < 0)
            {
                int left = Math.Max(0, (int)Math.Ceiling(m.NextReviewAt - W.Time));
                orderStatus.Set($"Evaluasi dalam {left} dtk");
                return;
            }
            var order = m.LastWave[inspectedOrder];
            var unit = W.Get(order.UnitId);
            bool observed = GarisKomandoMinimap.HasRadar && unit != null && unit.Owner == m.Enemy &&
                !unit.Destroyed && !OzFogOfWar.Covers(unit);
            string state = observed ? unit.AttackObject != null ? "Kontak" : unit.HoldPosition ? "Menjaga" :
                unit.Waypoints.Count > 0 ? "Bergerak" : "Siaga" : "Perintah awal";
            orderStatus.Set($"{order.Type} · {state} · tujuan {order.GoalX / 16},{order.GoalY / 16}");
        }

        void TickAdaptiveMissionPanel()
        {
            if (!adaptiveMissionPanel) return;
            bool visible = hudVisible && !Modal && !exited && minK > 0.001f && !W.GameOver && !(banner && banner.gameObject.activeSelf);
            adaptiveMissionPanel.gameObject.SetActiveFast(visible);
            if (orderMarker) orderMarker.gameObject.SetActiveFast(visible && Time.unscaledTime < markerUntil);
            if (!visible) return;

            var mission = W.AdaptiveMission;
            int sec = (int)W.Time;
            if (adaptiveSecond == sec && mission.WaveCount == adaptiveWaveShown) return;
            adaptiveSecond = sec;
            if (trendPanel.gameObject.activeSelf) trend.ShowUntil(W.Time);
            var stats = mission.LastPerformance;
            var wave = mission.Rules;
            int wait = Math.Max(0, (int)Math.Ceiling(mission.NextWaveAt - W.Time));
            string tier = ZAdaptiveMission.Name(mission.Difficulty);
            if (mission.PreviousDifficulty != mission.Difficulty)
                tier = $"{ZAdaptiveMission.Name(mission.PreviousDifficulty)} → {tier}";
            string reason = stats.FortHealth <= 0.40 ? "Benteng kritis" :
                mission.TerritoryDecision ? "Dominasi wilayah" : $"Skor {stats.Score:+0.00;-0.00;0.00}";
            adaptiveTier.Set(mission.ReviewCount == 0 ? tier : $"{tier}  ·  {reason}");
            adaptiveMetrics.Set(mission.ReviewCount == 0
                ? "Evaluasi tiap 30 detik berdasarkan pertempuran, bendera dan benteng"
                : $"Evaluasi {UnitInfo.Duration(mission.History[mission.ReviewCount - 1].Time)}  ·  Musuh kalah {stats.Kills}  ·  Hilang {stats.Losses}  ·  Bendera {stats.Flags}–{stats.EnemyFlags} ({stats.FlagChange:+0;-0;0})  ·  Benteng {stats.FortHealth:P0}");
            adaptiveNextWave.Set(mission.DeferredReason == null
                ? $"BERIKUTNYA   {wave.Groups} kelompok  ·  jeda {wave.Interval} dtk  ·  masuk dalam {wait} dtk"
                : $"DITUNDA   {mission.DeferredReason}  ·  coba lagi dalam {wait} dtk");

            if (mission.WaveCount == 0)
                adaptiveLastWave.Set("Klik notifikasi gelombang untuk melihat tujuan perintah CPU.");
            else if (adaptiveWaveShown != mission.WaveCount)
            {
                inspectedOrder = -1;
                markerUntil = 0;
                orderButton.Label.Set("SOROT REGU");
                orderButton.Interactable = true;
                orderButton.Refresh();
                adaptiveWaveShown = mission.WaveCount;
                var units = string.Join(", ", mission.LastWave.GroupBy(u => u.Type).Select(g => $"{g.Count()}× {g.Key}"));
                var action = string.Join(" / ", mission.LastWave.Select(u => ZAdaptiveMission.Name(u.Action)).Distinct());
                adaptiveLastWave.Set($"#{adaptiveWaveShown}   {units}  ·  {action}");
                var first = mission.LastWave[0];
                int waveNumber = mission.WaveCount;
                if (Minimap) Minimap.PingAlert(first.X, first.Y);
                Toast($"GELOMBANG ADAPTIF #{waveNumber}", "flag", true,
                    () => { if (mission.WaveCount == waveNumber) InspectOrder(0); });
            }
            UpdateOrderStatus(mission);
        }
    }
}
