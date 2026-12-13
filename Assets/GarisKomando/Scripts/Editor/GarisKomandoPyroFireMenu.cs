using UnityEditor;
using UnityEngine;

namespace GarisKomando.EditorTools
{
    /// <summary>
    /// the old FxManager.Flame, and a status line (jets, sprites, burning things, ground patches, lights, loops).</summary>
    public static class GarisKomandoPyroFireMenu
    {
        const string Root = "Garis Komando/FX/Pyro Fire v2/";

        [MenuItem(Root + "Stage Fire Show (Play mode)")]
        static void Stage()
        {
            if (!Application.isPlaying) { Debug.LogWarning("pyro_fire_v2: enter Play mode on L02 or L17 first"); return; }
            var s = GarisKomando.GarisKomandoPyroFireShow.Begin();
            Debug.Log(s ? $"pyro_fire_v2: staged; report in ~{GarisKomando.GarisKomandoPyroFireShow.Duration:F0} s -> work/records/qc/pyro_fire_v2_show_*.md" : "pyro_fire_v2: no running ZGame");
        }

        [MenuItem(Root + "Toggle v2 fire (A-B, Play mode)")]
        static void Toggle()
        {
            GarisKomando.GarisKomandoPyroFire.Enabled = !GarisKomando.GarisKomandoPyroFire.Enabled;
            if (!GarisKomando.GarisKomandoPyroFire.Enabled && GarisKomando.GarisKomandoPyroFire.I) GarisKomando.GarisKomandoPyroFire.I.ClearAll();
            Debug.Log($"pyro_fire_v2 {(GarisKomando.GarisKomandoPyroFire.Enabled ? "ON (the legacy M12 flamethrower)" : "OFF (the old FxManager.Flame)")}");
        }

        [MenuItem(Root + "Toggle v2 fire (A-B, Play mode)", true)]
        static bool ToggleCheck() { Menu.SetChecked(Root + "Toggle v2 fire (A-B, Play mode)", GarisKomando.GarisKomandoPyroFire.Enabled); return true; }

        [MenuItem(Root + "Status (Play mode)")]
        static void Status()
        {
            var p = GarisKomando.GarisKomandoPyroFire.I;
            Debug.Log(p ? "[GarisKomandoPyroFire] " + p.Status + " | " + p.Diagnostics() : "[GarisKomandoPyroFire] not running (it starts when a game level loads; GarisKomandoPyroFire.AutoCreate off = never)");
        }
    }
}
