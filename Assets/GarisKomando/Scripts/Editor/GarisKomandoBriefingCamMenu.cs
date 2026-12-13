using UnityEditor;
using UnityEngine;

namespace GarisKomando.EditorTools
{
    /// <summary>
    /// Cinematic briefing camera: GarisKomando/Briefing Camera menu.
    ///  - Play Briefing From Start: the real level-start briefing (Zod's transmission, the GENERAL joke, the letterbox, the shot list,
    ///    the hand-back) on the open level. Outside Play it enters Play first and starts it once the level is up (a level opened directly
    ///    gets no briefing of its own). With no Zod cameo in the scene it falls back to the camera-only preview.
    ///  - Camera Only Preview: the shot list alone with the real briefing timing (ZodCinePreview).
    ///  - Hold Shot 1-5 / Release Hold: freeze one shot at the middle of its move for a frame check.
    ///  - Log Status: the shot list state and the last fitted plan.
    /// </summary>
    [InitializeOnLoad]
    public static class GarisKomandoBriefingCamMenu
    {
        const string PendingKey = "oz_briefcam_pending";
        static double levelSeen = -1;

        static GarisKomandoBriefingCamMenu() { EditorApplication.update -= Poll; EditorApplication.update += Poll; }

        [MenuItem("Garis Komando/Briefing Camera/Play Briefing From Start", false, 10)]
        static void PlayBriefing()
        {
            ZodFlyover.HoldShot = -1;
            if (!EditorApplication.isPlaying)
            {
                SessionState.SetBool(PendingKey, true); levelSeen = -1;
                Debug.Log("[Garis Komando BriefingCam] entering Play: the briefing starts once the level is up");
                EditorApplication.EnterPlaymode();
                return;
            }
            Debug.Log("[Garis Komando BriefingCam] " + StartBriefing());
        }

        static string StartBriefing()
        {
            if (ZodBriefing.BriefingActive) return "a briefing is already running: " + ZodFlyover.Status();
            ZodCinePreview.Stop();
            string r = ZodBriefing.DebugBriefing();
            if (r.StartsWith("briefing started")) return r + " (shot list: see the [ZodFlyover] lines)";
            return r + " -> camera-only preview: " + ZodCinePreview.Play();
        }

        static void Poll()
        {
            if (!SessionState.GetBool(PendingKey, false)) return;
            if (!EditorApplication.isPlaying)
            {
                if (!EditorApplication.isPlayingOrWillChangePlaymode) SessionState.SetBool(PendingKey, false);   // Play was cancelled
                return;
            }
            var game = ZGame.I;
            if (!game || game.World == null) return;
            if (levelSeen < 0) { levelSeen = EditorApplication.timeSinceStartup; return; }
            if (EditorApplication.timeSinceStartup - levelSeen < 1.6) return;                                      // the Zod stage prebuilds 1.5 s in
            SessionState.SetBool(PendingKey, false); levelSeen = -1;
            Debug.Log("[Garis Komando BriefingCam] " + StartBriefing());
        }

        [MenuItem("Garis Komando/Briefing Camera/Camera Only Preview", false, 11)]
        static void CameraOnly() => Debug.Log("[Garis Komando BriefingCam] " + ZodCinePreview.Play());

        [MenuItem("Garis Komando/Briefing Camera/Hold Shot 1", false, 30)] static void Hold1() => Hold(1);
        [MenuItem("Garis Komando/Briefing Camera/Hold Shot 2", false, 31)] static void Hold2() => Hold(2);
        [MenuItem("Garis Komando/Briefing Camera/Hold Shot 3", false, 32)] static void Hold3() => Hold(3);
        [MenuItem("Garis Komando/Briefing Camera/Hold Shot 4", false, 33)] static void Hold4() => Hold(4);
        [MenuItem("Garis Komando/Briefing Camera/Hold Shot 5", false, 34)] static void Hold5() => Hold(5);
        static void Hold(int k) => Debug.Log("[Garis Komando BriefingCam] " + ZodCinePreview.Hold(k));

        [MenuItem("Garis Komando/Briefing Camera/Release Hold", false, 40)]
        static void Release() => Debug.Log("[Garis Komando BriefingCam] " + ZodCinePreview.Release());

        [MenuItem("Garis Komando/Briefing Camera/Stop Preview", false, 41)]
        static void StopPreview() => Debug.Log("[Garis Komando BriefingCam] " + ZodCinePreview.Stop());

        [MenuItem("Garis Komando/Briefing Camera/Log Status", false, 50)]
        static void LogStatus() => Debug.Log("[Garis Komando BriefingCam] " + ZodFlyover.Status() + " | " + FlybySky.Status());

        [MenuItem("Garis Komando/Briefing Camera/Camera Only Preview", true)]
        [MenuItem("Garis Komando/Briefing Camera/Hold Shot 1", true)]
        [MenuItem("Garis Komando/Briefing Camera/Hold Shot 2", true)]
        [MenuItem("Garis Komando/Briefing Camera/Hold Shot 3", true)]
        [MenuItem("Garis Komando/Briefing Camera/Hold Shot 4", true)]
        [MenuItem("Garis Komando/Briefing Camera/Hold Shot 5", true)]
        [MenuItem("Garis Komando/Briefing Camera/Release Hold", true)]
        [MenuItem("Garis Komando/Briefing Camera/Stop Preview", true)]
        static bool InPlay() => EditorApplication.isPlaying;
    }
}
