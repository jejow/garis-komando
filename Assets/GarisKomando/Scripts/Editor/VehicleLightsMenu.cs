using UnityEditor;
using UnityEngine;

namespace GarisKomando.EditorTools
{
    /// <summary>vehicle_lights package: play-mode helpers (menu GarisKomando/Vehicle Lights). The clock jumps live in GarisKomando/Night.</summary>
    public static class VehicleLightsMenu
    {
        [MenuItem("Garis Komando/Vehicle Lights/Log Vehicle Lights Status", false, 60)]
        static void LogStatus()
        {
            if (!Application.isPlaying || !VehicleLights.I) { Debug.Log("[Garis Komando] VehicleLights: enter Play in a level scene first"); return; }
            Debug.Log(VehicleLights.I.Status());
        }

        [MenuItem("Garis Komando/Vehicle Lights/Fire FX Stage Test At Camera Focus (projectile glow)", false, 62)]
        static void StageTest()
        {
            var fx = GarisKomandoFxPlayer.I; var rts = Object.FindFirstObjectByType<RtsCamera>();
            if (!Application.isPlaying || !fx || !rts) { Debug.Log("[Garis Komando] VehicleLights: enter Play in a level scene first"); return; }
            fx.RunStageTest(rts.focus);                                        // shells, rockets, MLRS salvo, grenade, rifle / MG shots
        }

        [MenuItem("Garis Komando/Vehicle Lights/Toggle Projectile Glow By Day (test only)", false, 61)]
        static void DayGlow()
        {
            var g = NightProjectileGlow.I;
            if (!Application.isPlaying || !g) { Debug.Log("[Garis Komando] VehicleLights: enter Play in a level scene first"); return; }
            g.dayShare = g.dayShare > 0.5f ? 0f : 1f;
            Debug.Log($"[Garis Komando] VehicleLights: projectile glow by day {(g.dayShare > 0.5f ? "ON (test only, switch off before a take)" : "off")}");
        }
    }
}
