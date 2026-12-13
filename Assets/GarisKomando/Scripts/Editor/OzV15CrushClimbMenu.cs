#if !GARISKOMANDO_HARNESS
using GarisKomando.Sim;
using UnityEditor;
using UnityEngine;

namespace GarisKomando.EditorTools
{
    /// <summary>1.5 kit bizon_crush_climb: DV187's counted check from the menu (headless, the simulation only, nothing saved).</summary>
    public static class OzV15CrushClimbMenu
    {
        [MenuItem("Garis Komando/V1.5/Bizon Crush Climb: Roll Off Count (headless, DV187)")]
        static void Count()
        {
            var settings = Resources.Load<TextAsset>("GarisKomando/default_settings");
            if (!settings) { Debug.LogError("[Garis Komando V1.5] roll off count: no Resources/GarisKomando/default_settings"); return; }
            string r; using (OzV11Kit.GameSwitches()) r = OzV15CrushRollOffCount.Run(settings.text, true);
            int pass = 0, fail = 0; foreach (var l in r.Split('\n')) { if (l.StartsWith("PASS")) pass++; else if (l.StartsWith("FAIL")) fail++; }
            Debug.Log($"[Garis Komando V1.5] roll off count (DV187): {pass} PASS, {fail} FAIL\n{r}");
        }
    }
}
#endif
