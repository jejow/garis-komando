using UnityEditor;
using UnityEngine;

namespace GarisKomando
{
    /// <summary>1.2 items 70 and 71: the dock's drag start (View/OzUeDragCheck.cs) and the factory time at every zoom
    /// (UI/GarisKomandoUnitOverlay.TimeAlways.cs).</summary>
    static class OzV12DockTimeMenu
    {
        [MenuItem("Garis Komando/V1.2/Unit Editor: 70 Dock Drag Gestures Check (unit editor open, Play)")]
        static void DragCheck()
        {
            if (!Application.isPlaying) { Debug.LogWarning("[Garis Komando DockDrag] enter Play and open the unit editor first"); return; }
            OzUeDragCheck.Begin();
        }

        [MenuItem("Garis Komando/V1.2/Factory Time: 71 Time At Every Zoom Check (edit mode or Play)")]
        static void TimeCheck()
        {
            string r = GarisKomandoUnitOverlay.TimeCheck(out int pass, out int fail, out int oldMiss);
            if (fail == 0 && pass > 0) Debug.Log(r); else Debug.LogError(r);
        }
    }
}
