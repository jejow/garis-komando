#if !GARISKOMANDO_HARNESS
using UnityEditor;
using UnityEngine;

namespace GarisKomando.EditorTools
{
    /// <summary>The K256f menu (rule DV118, the EMPTY shuttle and EXIT in the air): the Play proof View/OzShuttleEmptyProof.cs on level 16
    /// (the testing panel's empty row and drop, a squad ordered in, the EXIT button and cursor over ground, water and a robot, EXIT in the
    /// air, a lone pilot). Its output folder: OzShuttleEmptyProof.Folder() (built at run time from the project's place, nothing named here).
    /// The counted check is menu GarisKomando/V1.1/Shuttle: K256f Empty Shuttle Check (Editor/OzShuttleEmptyCount.cs, out of Play).</summary>
    public static class OzShuttleEmptyMenu
    {
        [MenuItem("Garis Komando/V1.1/Shuttle: K256f Empty Shuttle Proof (Level 16, Play)")]
        static void Proof()
        {
            if (!Application.isPlaying) { Debug.LogWarning("[Garis Komando] K256f empty shuttle proof: start level 16 in Play first"); return; }
            OzShuttleEmptyProof.Run();
            Debug.Log("[Garis Komando] K256f empty shuttle proof started; its report: OzShuttleEmptyProof.Report, the log and pictures in " + OzShuttleEmptyProof.Folder());
        }
    }
}
#endif
