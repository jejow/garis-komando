using System.Collections.Generic;
using GarisKomando.Sim;
using UnityEngine;

namespace GarisKomando
{
    public static partial class OzUeSets
    {
        internal static bool LiveUnit(ZObject o) => o != null && o.IsUnit && !o.Destroyed && o.KillAt < 0
            && world != null && ReferenceEquals(world.Get(o.Id), o);

        static bool ApplyIndividual(ZObject o)
        {
            if (data == null || inUse != UeSet.Custom || o == null || !data.individual.TryGetValue(o, out var values)
                || !LiveUnit(o) || !OzUeStatsApply.Any(values)) return false;
            var p = OzUeStatsApply.Individual(data.customPlan.For(o.Owner), o.Type, values);
            return world.RefreshStats(o, p.rows.Unit(o.Type), p.Hp, p.SpeedPx);
        }

        static void RefreshIndividual(ZObject o)
        {
            if (!LiveUnit(o) || inUse != UeSet.Custom || ApplyIndividual(o)) return;
            OzUeStatsApply.Recopy(world, o, D.customPlan);
        }

        static float nextPrune;
        internal static void ClearFieldStats()
        {
            if (data == null) return;
            data.individual.Clear();
            data.savedField.Clear();
            nextPrune = 0f;
        }

        static void PruneFieldStats()
        {
            if (data == null || world == null || Time.unscaledTime < nextPrune) return;
            nextPrune = Time.unscaledTime + 1f;
            Prune(data.individual);
            Prune(data.savedField);
        }

        static void Prune(Dictionary<ZObject, double[]> rows)
        {
            List<ZObject> expired = null;
            foreach (var kv in rows)
                if (!LiveUnit(kv.Key) || !OzUeStatsApply.Any(kv.Value)) (expired ??= new List<ZObject>()).Add(kv.Key);
            if (expired != null) foreach (var o in expired) rows.Remove(o);
        }

        // The rows are parallel to the existing field hp array (leader, then live members).
        // Never persist a runtime object ID. A later spawn can reuse it.
        internal static object FieldValues(ZObject o)
        {
            if (data == null || o == null || !data.individual.TryGetValue(o, out var a) || !OzUeStatsApply.Any(a)) return null;
            var row = new Dictionary<string, object>();
            for (int i = 0; i < (int)UeStat.Dps; i++)
                if (!double.IsNaN(a[i])) row[OzUeLiveStats.Defs[i].key] = a[i];
            return row;
        }

        internal static void LoadFieldValues(ZObject o, List<object> rows, int index)
        {
            if (rows == null || index >= rows.Count || !(rows[index] is Dictionary<string, object> row) || !LiveUnit(o)) return;
            var id = OzUePlayground.IdOf(o);
            if (!OzUeLiveStats.Known(id)) return;
            var a = NewSlot();
            foreach (var kv in row)
            {
                if (!OzUeLiveStats.TryKey(kv.Key, out var st) || !IndividualStat(st) || !Editable(id, st)) continue;
                double v = Number(kv.Value);
                if (!double.IsNaN(v) && !double.IsInfinity(v)) a[(int)st] = OzUeLiveStats.Limit(id, st, v);
            }
            if (!OzUeStatsApply.Any(a)) return;
            D.individual[o] = a;
            D.savedField[o] = (double[])a.Clone();
            RefreshIndividual(o);
        }

        static int Differences(double[] a, double[] b)
        {
            if (a == null && b == null) return 0;
            int n = 0;
            for (int i = 0; i < (int)UeStat.Dps; i++)
            {
                double x = a == null ? double.NaN : a[i], y = b == null ? double.NaN : b[i];
                if (!x.Equals(y) && !OzUeLiveStats.Same(x, y)) n++;
            }
            return n;
        }

        static int FieldDifference(Dictionary<ZObject, double[]> saved)
        {
            int n = 0;
            foreach (var kv in D.individual)
            {
                if (!LiveUnit(kv.Key)) continue;
                double[] old = null;
                saved?.TryGetValue(kv.Key, out old);
                n += Differences(kv.Value, old);
            }
            if (saved != null)
                foreach (var kv in saved)
                    if (LiveUnit(kv.Key) && !D.individual.ContainsKey(kv.Key)) n += Differences(null, kv.Value);
            return n;
        }

        static int TeamDifference(Dictionary<string, double[]> saved)
        {
            int n = 0;
            foreach (var team in OzUeStatsApply.Sides)
                foreach (string id in OzUeLiveStats.Units)
                {
                    string key = OzUeStatsApply.Key(team, id);
                    D.custom.TryGetValue(key, out var a);
                    double[] b = null;
                    saved?.TryGetValue(key, out b);
                    n += Differences(a, b);
                }
            return n;
        }

        static void RestoreTeamValues(Dictionary<string, double[]> saved)
        {
            foreach (var team in OzUeStatsApply.Sides)
                foreach (string id in OzUeLiveStats.Units)
                {
                    string key = OzUeStatsApply.Key(team, id);
                    if (saved != null && saved.TryGetValue(key, out var a)) D.custom[key] = (double[])a.Clone();
                    else D.custom.Remove(key);
                }
        }
    }
}
