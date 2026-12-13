using GarisKomando.Sim;
using UnityEditor;
using UnityEngine;

namespace GarisKomando
{
    /// <summary>electrobot_v1: GarisKomando > FX > Electro FX menus (the look of the tesla bolt, the stun and the Electrobot's idle
    /// electricity; GarisKomandoElectroFx / ElectrobotView). Play mode for Show / Report.</summary>
    public static class GarisKomandoElectroFxMenu
    {
        const string Root = "Garis Komando/FX/Electro FX/";

        [MenuItem(Root + "Toggle A-B (GarisKomandoElectroFx.Enabled)")]
        static void Toggle()
        {
            GarisKomandoElectroFx.Enabled = !GarisKomandoElectroFx.Enabled;
            Debug.Log($"[GarisKomandoElectroFx] Enabled = {GarisKomandoElectroFx.Enabled} (off = no tesla FX at all; the sim is unchanged)");
        }

        /// <summary>From the selected unit (or the first Electrobot, else the first robot) onto the nearest unit of another team: 3 full
        /// cycles (windup, bolt, stun FX, recharge). View only: no sim event, no damage, no real stun (the FX run as a 15 s jolt).</summary>
        [MenuItem(Root + "Show (Play): 3 bolts onto the nearest enemy")]
        static void Show()
        {
            if (!Application.isPlaying || !ZGame.I) { Debug.LogWarning("[GarisKomandoElectroFx] Show: enter Play mode on a level first"); return; }
            if (!GarisKomandoElectroFx.I) new GameObject("GarisKomandoElectroFx").AddComponent<GarisKomandoElectroFx>();
            UnitView from = Selection.activeGameObject ? Selection.activeGameObject.GetComponentInParent<UnitView>() : null;
            if (!from) foreach (var v in ZGame.I.Views.Values) if (v && v.Obj != null && v.Obj.Kind == ZKind.Robot && v.Obj.Type == ZElectro.Type) { from = v; break; }
            if (!from) foreach (var v in ZGame.I.Views.Values) if (v && v.Obj != null && v.Obj.Kind == ZKind.Robot && !v.Dying) { from = v; break; }
            if (!from) { Debug.LogWarning("[GarisKomandoElectroFx] Show: no unit to fire from"); return; }
            UnitView to = null; float best = float.MaxValue;
            foreach (var v in ZGame.I.Views.Values)
            {
                if (!v || v == from || v.Obj == null || v.Dying || v.Obj.Owner == from.Obj.Owner || v.Obj.Owner == Team.Neutral) continue;
                float d = (v.transform.position - from.transform.position).sqrMagnitude;
                if (d < best) { best = d; to = v; }
            }
            if (!to) { Debug.LogWarning("[GarisKomandoElectroFx] Show: no enemy unit found"); return; }
            GarisKomandoElectroFx.I.DemoCycle(from, to, 3);
            var rts = Object.FindFirstObjectByType<RtsCamera>(); if (rts) rts.FlyTo((from.transform.position + to.transform.position) * 0.5f);
            Debug.Log($"[GarisKomandoElectroFx] Show: {from.Obj.Type} #{from.Obj.Id} -> {to.Obj.Type} #{to.Obj.Id}, {Mathf.Sqrt(best):F1} m");
        }

        [MenuItem(Root + "Report (Play)")]
        static void Report()
        {
            if (!GarisKomandoElectroFx.I) { Debug.Log("[GarisKomandoElectroFx] not running (enter Play on a level)"); return; }
            Debug.Log(GarisKomandoElectroFx.I.Report());
            foreach (var ev in GarisKomandoElectroFx.I.Electrobots)
                if (ev) Debug.Log($"[GarisKomandoElectroFx] ElectrobotView #{ev.Id}: bound {ev.Bound}, sockets found {ev.SocketsFound} (of 16 named: ElectroMuzzle, ChargeBall, RingCentre, CellsCentre, BarrelSpin, Gauge_Needle, CoilTop_L / R, Ring_0..7), glow slots {ev.GlowSlots} (want 4+)");
        }
    }
}
