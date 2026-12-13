using UnityEditor;
using UnityEngine;

namespace GarisKomando
{
    /// <summary>1.3 item 2: the Unit editor's NUKE, its counted Play check (View/OzUeNukeCheck.cs; set OzUeNukeCheck.Folder first for its
    /// report and sound log in a folder). Its tile picture: Resources/GarisKomando/UnitEditor/ue_nuke_tile.png, a 3D nuclear bomb with the owner's radiation sign.</summary>
    static class OzUeNukeMenu
    {
        [MenuItem("Garis Komando/V1.3/Unit Editor/2 NUKE Check (Play, the unit editor open)")]
        static void NukeCheck()
        {
            if (!Application.isPlaying) { Debug.LogWarning("[Garis Komando NukeCheck] enter Play and open the unit editor first"); return; }
            if (string.IsNullOrEmpty(OzUeNukeCheck.Folder))
                OzUeNukeCheck.Folder = System.IO.Path.GetFullPath(System.IO.Path.Combine(Application.dataPath, "../../../../work/staging/v1_3/solutions/item02_ue_nuke/proof"));
            OzUeNukeCheck.Begin();
        }

        [MenuItem("Garis Komando/V1.3/Unit Editor/2 NUKE Check: last report")]
        static void NukeReport() => Debug.Log(OzUeNukeCheck.Running ? "[Garis Komando NukeCheck] running" : OzUeNukeCheck.Report);
    }
}
