#if !GARISKOMANDO_HARNESS && !OZ_RELEASE
using UnityEditor;
using UnityEngine;

namespace GarisKomando.EditorTools
{
    /// <summary>1.4 DV174: the Play check of EvilZod's drawn gun at every drawn volley (View/OzEvilFacePlayCheck.cs) and its last report. The headless count is
    /// Editor/OzV14EvilFaceCount.cs.</summary>
    public static class OzV14EvilFaceMenu
    {
        [MenuItem("Garis Komando/V1.4/EvilZod: Face Play Check (a level playing, DV174)")]
        static void Play()
        {
            if (!Application.isPlaying) { Debug.LogError("[Garis Komando EvilZod face] start a level in Play first"); return; }
            OzEvilFacePlayCheck.Run();
            Debug.Log("[Garis Komando EvilZod face] Play check started, about 2 minutes: report and frame sheets in " + OzEvilFacePlayCheck.Folder());
        }

        [MenuItem("Garis Komando/V1.4/EvilZod: Face Play Check, last report")]
        static void Last() => Debug.Log("[Garis Komando EvilZod face] " + OzEvilFacePlayCheck.Report + " (" + OzEvilFacePlayCheck.Folder() + ")");
    }
}
#endif
