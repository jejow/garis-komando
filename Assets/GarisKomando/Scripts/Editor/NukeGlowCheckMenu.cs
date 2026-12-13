using UnityEditor;
using UnityEngine;

namespace GarisKomando.EditorTools
{
    /// <summary>nuke_fx_v3: menus for the Play-mode nuke glow gate (NukeGlowCheck), the fort shockwave and the heavy shells.</summary>
    public static class NukeGlowCheckMenu
    {
        [MenuItem("Garis Komando/Checks/Nuke Glow (Play, day + night)")]
        static void Run()
        {
            if (!EditorApplication.isPlaying) { Debug.LogWarning("[Garis Komando] Nuke Glow check: enter Play mode in L02 or L17 first"); return; }
            Debug.Log("[Garis Komando] " + NukeGlowCheck.Run());
        }

        [MenuItem("Garis Komando/Checks/Nuke Glow (Play, real strike - ends the match)")]
        static void RunReal()
        {
            if (!EditorApplication.isPlaying) { Debug.LogWarning("[Garis Komando] Nuke Glow check: enter Play mode in L02 or L17 first"); return; }
            Debug.Log("[Garis Komando] " + NukeGlowCheck.Run(true, true, true));
        }

        [MenuItem("Garis Komando/Checks/Heavy Shell Test - Fort Gun (Play)")]
        static void ShellFort()
        {
            if (!EditorApplication.isPlaying) { Debug.LogWarning("[Garis Komando] Heavy shell test: enter Play mode first"); return; }
            Debug.Log("[Garis Komando] " + GarisKomandoHeavyShells.Test(true));
            GarisKomandoHeavyShells.Status();
        }

        [MenuItem("Garis Komando/Checks/Heavy Shell Old Body On-Off (test only)")]
        static void ShellOldBody()
        {
            GarisKomandoHeavyShells.Modelled = !GarisKomandoHeavyShells.Modelled;
            Debug.Log("[Garis Komando] heavy shells: " + (GarisKomandoHeavyShells.Modelled ? "modelled bodies" : "old baked body (comparison only)"));
        }

        [MenuItem("Garis Komando/Checks/Heavy Shell Test (Play)")]
        static void Shell()
        {
            if (!EditorApplication.isPlaying) { Debug.LogWarning("[Garis Komando] Heavy shell test: enter Play mode first"); return; }
            Debug.Log("[Garis Komando] " + GarisKomandoHeavyShells.Test(false));
        }

        /// <summary>A light tank shell and a heavy tank shell side by side, 28 m in 2.4 real seconds across the camera focus,
        /// with their drawn sizes in the Console (FX_Shell is 0.45 m long, 0.19 m wide at scale 1).</summary>
        [MenuItem("Garis Komando/Checks/Tank Shell Size Pair (Play)")]
        static void TankShellPair()
        {
            if (!EditorApplication.isPlaying) { Debug.LogWarning("[Garis Komando] Tank shell pair: enter Play mode first"); return; }
            var r = Object.FindFirstObjectByType<RtsCamera>(); var g = ZGame.I; var z = GarisKomandoFxPlayer.I;
            if (!r || g == null || !z) { Debug.LogWarning("[Garis Komando] Tank shell pair: no camera / game / fx player"); return; }
            for (int i = 0; i < 2; i++)
            {
                var w = i == 0 ? FxWeapon.TankShell : FxWeapon.HeavyShell;
                var from = r.focus + new Vector3(-14f, 0f, i * 3f - 1.5f); from.y = g.GroundY(from.x, from.z) + 1.6f;
                var to = r.focus + new Vector3(14f, 0f, i * 3f - 1.5f); to.y = g.GroundY(to.x, to.z) + 0.3f;
                z.Launch(from, to, 2.4f * g.gameSpeed, w);
                var spec = GarisKomandoFxCatalog.ProjectileOf(w);
                float thick = spec.bodyThick > 1.001f ? spec.bodyThick : 1f;
                Debug.Log($"[Garis Komando] {w}: body {0.45f * spec.bodyScale:F3} m long x {0.19f * spec.bodyScale * thick:F3} m wide (scale {spec.bodyScale:F3}, thick {thick:F2}), halo {spec.haloPx:F2} px");
            }
        }

        [MenuItem("Garis Komando/Checks/Fort Shockwave Status (Play)")]
        static void Wave()
        {
            if (!EditorApplication.isPlaying) return;
            GarisKomandoFortShockwave.Status();
        }
    }
}
