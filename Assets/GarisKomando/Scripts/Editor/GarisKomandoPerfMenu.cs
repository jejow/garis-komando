using UnityEditor;
using UnityEngine;

namespace GarisKomando.EditorTools
{
    /// <summary>
    /// windows, CSV in Application.persistentDataPath). Session only: Play exit removes it and restores the 60 fps cap.</summary>
    static class GarisKomandoPerfMenu
    {
        const string StartItem = "GarisKomando/Perf/Probe: start (uncapped, this Play only)", StopItem = "GarisKomando/Perf/Probe: stop", MarkItem = "GarisKomando/Perf/Probe: mark window";

        [MenuItem(StartItem)] static void StartProbe()
        {
            OzPerfProbe.TempSource = () => GpuGuard.LastTemp;
            OzPerfProbe.Begin("editor menu");
        }
        [MenuItem(StartItem, true)] static bool StartOk() => Application.isPlaying && !OzPerfProbe.I;

        [MenuItem(StopItem)] static void StopProbe() => OzPerfProbe.End();
        [MenuItem(StopItem, true)] static bool StopOk() => Application.isPlaying && OzPerfProbe.I;

        [MenuItem(MarkItem)] static void MarkWindow() => OzPerfProbe.Mark("manual");
        [MenuItem(MarkItem, true)] static bool MarkOk() => Application.isPlaying && OzPerfProbe.I;

        const string StormItem = "GarisKomando/Perf/Moment: night rain storm now (900 s)";
        [MenuItem(StormItem)] static void Storm() { if (OzWeather.Force(900f)) OzPerfProbe.Mark("storm"); else Debug.LogWarning("[Garis Komando Perf] no OzWeather in this level"); }
        [MenuItem(StormItem, true)] static bool StormOk() => Application.isPlaying;
    }
}
