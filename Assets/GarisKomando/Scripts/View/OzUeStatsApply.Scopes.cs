using System;
using System.Collections.Generic;
using GarisKomando.Sim;

namespace GarisKomando
{
    public static partial class OzUeStatsApply
    {
        // Older profiles have only plain type IDs. The prefix is part of the saved key, never the sim type.
        internal static readonly Team[] Sides = { Team.Red, Team.Blue };
        internal static string Key(Team team, string id) =>
            team == Team.Red ? "red:" + id : team == Team.Blue ? "blue:" + id : id;

        internal static string TypeOf(string key)
        {
            if (key == null) return null;
            if (key.StartsWith("red:", StringComparison.Ordinal)) return key.Substring(4);
            if (key.StartsWith("blue:", StringComparison.Ordinal)) return key.Substring(5);
            return key;
        }

        internal static IEnumerable<string> Keys()
        {
            foreach (string id in OzUeLiveStats.Units) yield return id;
            foreach (Team team in Sides)
                foreach (string id in OzUeLiveStats.Units) yield return Key(team, id);
        }

        internal static bool Any(double[] a)
        {
            if (a != null) foreach (double v in a) if (!double.IsNaN(v)) return true;
            return false;
        }

        // A shallow copy is safe here. Only the rows with overrides are cloned and written.
        static Plan Overlay(Plan parent)
        {
            var p = new Plan { rows = new ZSettings(), rules = parent.rules.Clone(),
                shuttleHp = parent.shuttleHp, shuttleSpeed = parent.shuttleSpeed };
            foreach (var row in parent.rows.Units) p.rows.Units.Add(row.Key, row.Value);
            return p;
        }

        static void Override(Plan p, string id, double[] values)
        {
            var source = p.rows.Unit(id);
            ZUnitSettings row = null;
            if (source != null)
            {
                row = new ZUnitSettings { name = id };
                CopyRow(source, row);
                p.rows.Units[id] = row;
            }
            for (int i = 0; i < (int)UeStat.Dps; i++)
            {
                if (double.IsNaN(values[i])) continue;
                var st = (UeStat)i;
                var route = OzUeLiveStats.Route(id, st, p.rules, out _);
                if (!OzUeLiveStats.Editable(route)) continue;
                double v = OzUeLiveStats.Limit(id, st, values[i]);
                if (route == UeRoute.Unit)
                {
                    if (st == UeStat.Health) p.shuttleHp = v; else p.shuttleSpeed = v;
                }
                else Write(p, id, st, route, v);
            }
            if (row == null) return;
            // Keep overrides for special rules on this private row, never in ZWorld's statics.
            if (id == "sniper" && p.rules.sniperOn)
            {
                row.ScopedSniper = true;
                row.attack_damage_chance = p.rules.sniperHit;
                row.attack_speed = p.rules.sniperReload;
            }
            if (id == ZElectro.Type) row.ScopedCycle = p.rules.electroCycle;
            if (p.rules.pairOn) row.ScopedGruntHit = p.rules.pairs.TryGetValue((id, "grunt"), out int pair) ? pair : 0;
        }

        internal static Plan Individual(Plan parent, string id, double[] values)
        {
            var p = Overlay(parent);
            Override(p, id, values);
            return p;
        }

        internal static Plan WithTeams(Plan parent, Dictionary<string, double[]> values)
        {
            if (values == null) return parent;
            foreach (Team team in Sides)
            {
                Plan p = null;
                var stats = new ZCustomStats();
                foreach (string id in OzUeLiveStats.Units)
                {
                    if (!values.TryGetValue(Key(team, id), out var a) || !Any(a)) continue;
                    p ??= Overlay(parent);
                    Override(p, id, a);
                    if (p.rows.Unit(id) != null) stats.Rows[id] = p.rows.Unit(id);
                }
                if (p == null) continue;
                FinishTable(p);
                stats.ShuttleHp = p.Hp;
                stats.ShuttleSpeedPx = p.SpeedPx;
                stats.HasShuttleSpeed = p.SpeedPx >= 0;
                parent.teams ??= new Dictionary<Team, Plan>();
                parent.teamRows ??= new Dictionary<Team, ZCustomStats>
                {
                    [Team.Neutral] = new ZCustomStats { ShuttleHp = parent.Hp, ShuttleSpeedPx = parent.SpeedPx }
                };
                parent.teams[team] = p;
                parent.teamRows[team] = stats;
            }
            return parent;
        }
    }
}
