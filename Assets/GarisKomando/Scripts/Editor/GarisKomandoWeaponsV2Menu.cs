using UnityEditor;
using UnityEngine;

namespace GarisKomando.EditorTools
{
    /// <summary></summary>
    public static class GarisKomandoWeaponsV2Menu
    {
        [MenuItem("Garis Komando/Weapons v2/Stage Weapon Show (Play mode)")]
        static void Stage()
        {
            if (!Application.isPlaying) { Debug.LogWarning("weapons_v2: enter Play mode on L02 or L17 first"); return; }
            var c = GarisKomando.WeaponsV2Check.Begin();
            Debug.Log(c ? $"weapons_v2: staged; report in {GarisKomando.WeaponsV2Check.Duration:F0} s -> work/records/weapons_v2_check.md" : "weapons_v2: no running ZGame");
        }

        [MenuItem("Garis Komando/Weapons v2/Toggle weapons_v2 (A-B, Play mode)")]
        static void Toggle()
        {
            GarisKomando.WeaponsV2.Enabled = !GarisKomando.WeaponsV2.Enabled;
            Debug.Log($"weapons_v2 {(GarisKomando.WeaponsV2.Enabled ? "ON" : "OFF (the pre-weapons_v2 look)")}");
        }

        [MenuItem("Garis Komando/Weapons v2/Toggle weapons_v2 (A-B, Play mode)", true)]
        static bool ToggleCheck() { Menu.SetChecked("Garis Komando/Weapons v2/Toggle weapons_v2 (A-B, Play mode)", GarisKomando.WeaponsV2.Enabled); return true; }
    }
}
