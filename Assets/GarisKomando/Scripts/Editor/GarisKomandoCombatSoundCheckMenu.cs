using UnityEditor;
using UnityEngine;

namespace GarisKomando.EditorTools
{
    /// <summary></summary>
    public static class GarisKomandoCombatSoundCheckMenu
    {
        [MenuItem("Garis Komando/Audio/Combat Sound Check (Play)")]
        static void Run()
        {
            if (!EditorApplication.isPlaying) { Debug.LogWarning("[OzCombatSoundCheck] enter Play mode in a level first"); return; }
            OzCombatSoundCheck.Run();
        }

        [MenuItem("Garis Komando/Audio/Sound Log: dump last 60 s")]
        static void Dump()
        {
            var es = OzSoundLog.Since(Time.unscaledTime - 60f);
            var path = System.IO.Path.Combine(GarisKomandoPaths.Records, "sound_log_last60s.txt");
            System.IO.File.WriteAllText(path, OzSoundLog.Format(es));
            Debug.Log($"[OzSoundLog] {es.Count} entries -> {path}");
        }
    }
}
