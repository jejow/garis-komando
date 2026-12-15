using System;
using System.Collections.Generic;
using GarisKomando.Sim;
using UnityEngine;

namespace GarisKomando
{
    internal enum UeApplyTo { ThisUnitOnly, SelectedUnits, RedTeam, BlueTeam, AllTeams }

    // A number box keeps this snapshot until it loses focus. Selection changes never retarget typed text.
    internal sealed class UeStatTarget
    {
        internal readonly UeApplyTo scope;
        internal readonly ZObject[] units;
        internal readonly Team side;
        internal bool Individual => scope == UeApplyTo.ThisUnitOnly || scope == UeApplyTo.SelectedUnits;
        internal static readonly UeStatTarget All = new UeStatTarget(UeApplyTo.AllTeams);

        internal UeStatTarget(UeApplyTo scope, params ZObject[] units)
        {
            this.scope = scope;
            this.units = units;
            side = scope == UeApplyTo.RedTeam ? OzUeKeys.ShownRed : scope == UeApplyTo.BlueTeam ? OzUeKeys.ShownBlue : Team.Neutral;
        }

        internal static UeApplyTo DefaultFor(bool typeOnly, int picked) =>
            typeOnly ? UeApplyTo.AllTeams : picked > 1 ? UeApplyTo.SelectedUnits : UeApplyTo.ThisUnitOnly;

        internal static UeStatTarget Selected(IReadOnlyList<ZObject> selection)
        {
            var result = new List<ZObject>();
            var seen = new HashSet<ZObject>();
            void Add(ZObject o)
            {
                if (OzUeSets.LiveUnit(o) && seen.Add(o)) result.Add(o);
            }
            foreach (var leader in selection)
            {
                if (!OzUeSets.LiveUnit(leader)) continue;
                Add(leader);
                foreach (var member in leader.Minions) Add(member);
            }
            return new UeStatTarget(UeApplyTo.SelectedUnits, result.ToArray());
        }

        internal string Label => scope switch
        {
            UeApplyTo.ThisUnitOnly => "This Unit Only",
            UeApplyTo.SelectedUnits => "Selected Units (" + units.Length + ")",
            UeApplyTo.RedTeam => "Red Team",
            UeApplyTo.BlueTeam => "Blue Team",
            _ => "All Teams"
        };

        internal bool Available
        {
            get
            {
                if (!Individual) return true;
                if (units.Length == 0) return false;
                foreach (var o in units) if (!OzUeSets.LiveUnit(o)) return false;
                return true;
            }
        }

        internal bool CanEdit(string id, UeStat st)
        {
            if (!OzUeSets.Editable(id, st) || !Available) return false;
            if (!Individual) return true;
            if (!OzUeSets.IndividualStat(st)) return false;
            foreach (var o in units)
            {
                var type = OzUePlayground.IdOf(o);
                if (!OzUeLiveStats.Known(type) || !OzUeSets.Editable(type, st)) return false;
            }
            return true;
        }

        internal UeCell Cell(string id, UeStat st, out bool mixed)
        {
            mixed = false;
            if (!Individual || units.Length == 0) return OzUeSets.TargetCell(id, st, side, null);
            var c = OzUeSets.TargetCell(id, st, units[0].Owner, units[0]);
            for (int i = 1; i < units.Length; i++)
            {
                var other = OzUeSets.TargetCell(id, st, units[i].Owner, units[i]);
                if (c.kind == other.kind && (!c.HasNumber || OzUeSets.SameShown(st, c.value, other.value))) continue;
                mixed = true;
                break;
            }
            return c;
        }

        internal string Toast(string id, UeStat st, bool reset)
        {
            if (scope == UeApplyTo.AllTeams) return OzUeSets.EditToast(id, st, reset);
            var cell = Cell(id, st, out bool mixed);
            string who = Individual ? Label : Label + " / " + OzUeSets.UnitName(id);
            string what = reset ? "reset" : mixed ? "updated" : OzUeSets.Text(st, cell) + " " + OzUeSets.StatUnit(st);
            return (who + "  ·  " + OzUeSets.StatName(st) + " " + what).ToUpperInvariant();
        }
    }

    public static partial class OzUeSets
    {
        internal static bool IndividualStat(UeStat st) => st != UeStat.Build && st != UeStat.Squad && st != UeStat.Dps;

        // Switching an existing profile on can change every unit. Require the player to opt into that
        // switch before a narrow edit if the active and saved sets may differ.
        internal static bool NeedsCustom => InUse != UeSet.Custom &&
            (InUse != UeSet.GarisKomando || D.individual.Count > 0 || CustomDiffFromGarisKomando > 0);

        internal static UeCell TargetCell(string id, UeStat st, Team side, ZObject o)
        {
            if (o != null) id = OzUePlayground.IdOf(o);
            if (id == null || !OzUeLiveStats.Known(id)) return UeCell.Of(UeCellKind.NotInSet);
            if (o == null && side == Team.Neutral) return Cell(id, st, UeSet.Custom);
            if (st == UeStat.Dps)
                return OzUeLiveStats.DpsCell(TargetCell(id, UeStat.Damage, side, o),
                    TargetCell(id, UeStat.Reload, side, o), TargetCell(id, UeStat.Hit, side, o));
            int i = (int)st;
            double[] local = null;
            if (o != null) D.individual.TryGetValue(o, out local);
            if (local != null && !double.IsNaN(local[i])) return UeCell.Num(local[i]);
            if (Editable(id, st))
            {
                if (D.custom.TryGetValue(OzUeStatsApply.Key(side, id), out var a) && !double.IsNaN(a[i])) return UeCell.Num(a[i]);
                return Cell(id, st, UeSet.Custom);
            }
            var p = D.customPlan.For(side);
            if (st == UeStat.VsGrunt && local != null && !double.IsNaN(local[(int)UeStat.Damage]))
                return UeCell.Num(OzUeLiveStats.VsGrunt(id, (int)local[(int)UeStat.Damage], p.rules));
            return p.table[id][i];
        }

        internal static bool TargetChanged(UeStatTarget target, string id, UeStat st)
        {
            if (target.scope == UeApplyTo.AllTeams) return IsChanged(id, st);
            if (!target.Individual) return D.custom.TryGetValue(OzUeStatsApply.Key(target.side, id), out var a) && !double.IsNaN(a[(int)st]);
            foreach (var o in target.units)
                if (D.individual.TryGetValue(o, out var row) && !double.IsNaN(row[(int)st])) return true;
            return false;
        }

        // A broader explicit edit wins for that stat only. Other stats and the other team are untouched.
        static void ClearNarrower(string id, UeStat st, Team team)
        {
            if (team == Team.Neutral)
                foreach (var side in OzUeStatsApply.Sides)
                    if (D.custom.TryGetValue(OzUeStatsApply.Key(side, id), out var row)) row[(int)st] = double.NaN;
            foreach (var kv in D.individual)
                if ((team == Team.Neutral || kv.Key.Owner == team) && OzUePlayground.IdOf(kv.Key) == id)
                    kv.Value[(int)st] = double.NaN;
        }

        internal static bool EditTarget(UeStatTarget target, string id, UeStat st, double value, bool reset = false)
        {
            if (!target.CanEdit(id, st) || (!reset && (double.IsNaN(value) || double.IsInfinity(value)))) return false;
            if (target.scope == UeApplyTo.AllTeams)
            {
                if (!reset) return SetCustom(id, st, value);
                ResetCustom(id, st);
                return true;
            }
            if (NeedsCustom) return false;
            SetTargetCell(target, id, st, reset, type => OzUeLiveStats.Clamp(type, st, value));
            if (!reset) CustomEdits++;
            CommitTarget(target, id, !reset);
            return true;
        }

        internal static bool CopyTarget(UeStatTarget target, string id, UeSet source, bool reset)
        {
            if (target.scope == UeApplyTo.AllTeams)
            {
                if (reset) ResetUnit(id); else CopyToCustom(id, source);
                return true;
            }
            if (!target.Available || NeedsCustom) return false;
            bool any = false;
            for (int i = 0; i < (int)UeStat.Dps; i++)
            {
                var st = (UeStat)i;
                if (!target.CanEdit(id, st)) continue;
                SetTargetCell(target, id, st, reset, type =>
                {
                    var c = Cell(type, st, source);
                    return c.HasNumber ? OzUeLiveStats.Limit(type, st, c.value) : D.gariskomando[type][i].value;
                });
                any = true;
            }
            if (any) CommitTarget(target, id, !reset);
            return any;
        }

        static void SetTargetCell(UeStatTarget target, string id, UeStat st, bool reset, Func<string, double> value)
        {
            int i = (int)st;
            if (!target.Individual)
            {
                ClearNarrower(id, st, target.side);
                var a = Slot(OzUeStatsApply.Key(target.side, id));
                double v = reset ? double.NaN : value(id);
                a[i] = OzUeLiveStats.Same(v, CustomValue(id, st)) ? double.NaN : v;
                return;
            }
            foreach (var o in target.units)
            {
                string type = OzUePlayground.IdOf(o);
                if (!D.individual.TryGetValue(o, out var a))
                {
                    if (reset) continue;
                    D.individual[o] = a = NewSlot();
                }
                double v = reset ? double.NaN : value(type);
                a[i] = OzUeLiveStats.Same(v, TargetCell(type, st, o.Owner, null).value) ? double.NaN : v;
                if (!OzUeStatsApply.Any(a)) D.individual.Remove(o);
            }
        }

        static void CommitTarget(UeStatTarget target, string id, bool edit)
        {
            // NeedsCustom ensures the active base already matches. Avoid reinitialising bystanders
            // (movement, crew, health rounding) or changing shared combat rules on a scoped edit.
            var d = D;
            EditSwitched = edit && inUse != UeSet.Custom;
            if (EditSwitched)
            {
                SwitchesToCustom++;
                inUse = UeSet.Custom;
                PlayerPrefs.SetInt(KeySet, (int)inUse);
            }
            if (!target.Individual)
            {
                d.customPlan = MakePlan(d, UeSet.Custom);
                saveDirty = true;
                saveAt = Time.unscaledTime + 1f;
            }
            if (inUse == UeSet.Custom)
            {
                d.inUsePlan = d.customPlan;
                if (world != null)
                {
                    world.TeamStats = d.customPlan.teamRows;
                    world.ReapplyIndividual = ApplyIndividual;
                    if (target.Individual)
                    {
                        foreach (var o in target.units) RefreshIndividual(o);
                    }
                    else
                    {
                        foreach (var o in world.Objects)
                        {
                            if (o.Owner != target.side || !o.IsUnit) continue;
                            if (o.Type == id || (o.Type == "apc" && o.CrewWeaponType == id))
                                RefreshIndividual(o);
                        }
                    }
                }
            }
            RaiseChanged();
        }
    }
}
