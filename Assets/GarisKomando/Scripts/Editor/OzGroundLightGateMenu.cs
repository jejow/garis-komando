using UnityEditor;
using UnityEngine;

namespace GarisKomando.EditorTools
{
    /// <summary>ground_lights_fix: GarisKomando/QC/Ground Light Gate (Play mode, a level scene; jumps to night when needed).</summary>
    public static class OzGroundLightGateMenu
    {
        [MenuItem("Garis Komando/QC/Ground Light Gate")]
        static void Run()
        {
            if (!Application.isPlaying) { Debug.LogWarning("[Garis Komando] Ground light gate: enter Play mode in L02_Desert or L17_CarPark first"); return; }
            OzGroundLightGate.Run();
        }
    }
}
