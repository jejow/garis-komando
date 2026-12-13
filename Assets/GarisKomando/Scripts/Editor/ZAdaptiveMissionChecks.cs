using System;
using System.Collections.Generic;
using System.Linq;
using GarisKomando.Sim;
#if UNITY_EDITOR
using UnityEditor;
using UnityEngine;
#endif

namespace GarisKomando.EditorTools
{
    public static class ZAdaptiveMissionChecks
    {
#if UNITY_EDITOR
        [MenuItem("Garis Komando/Misi Adaptif/Jalankan Pengujian")]
        public static void RunInEditor()
        {
            var settings = Resources.Load<TextAsset>("GarisKomando/default_settings");
            Require(settings != null, "Missing default settings.");
            RunCampaign(settings.text, id =>
            {
                var map = Resources.Load<TextAsset>($"GarisKomando/Maps/{id}_grid");
                Require(map != null, $"Missing map {id}.");
                return map.text;
            }, message => Debug.Log(message));
        }
#endif

        public static void RunCampaign(string settings, Func<string, string> load, Action<string> log)
        {
            string desert = load("L02");
            Run(settings, desert, log);
            CheckCapacity(settings, desert, log);
            CheckTerritory(settings, load("L16"), log);
            foreach (var id in ZAdaptiveMission.Levels)
            {
                string map = load(id);
                foreach (var player in new[] { Team.Red, Team.Blue })
                foreach (var tier in new[] { ZAdaptiveMission.Tier.Relief, ZAdaptiveMission.Tier.Standard, ZAdaptiveMission.Tier.Pressure })
                {
                    var w = Start(settings, map, player, 42, out var m);
                    Require(w.Map.file == ZAdaptiveMission.MapFile(id), "Wrong resource for " + id);
                    if (tier == ZAdaptiveMission.Tier.Pressure)
                    {
                        foreach (var f in w.Flags.Take(3)) w.AwardZone(f, player);
                        InflictLosses(w, m.Enemy, player, 2);
                    }
                    if (tier == ZAdaptiveMission.Tier.Relief)
                    {
                        var fort = w.Objects.First(o => o.IsFort && o.Owner == player);
                        fort.SetHealth(fort.MaxHealth / 3);
                    }
                    var rules = ZAdaptiveMission.For(tier);
                    for (int t = 30; t < rules.Interval; t += 30) At(w, t);
                    At(w, rules.Interval);
                    Require(m.Difficulty == tier, $"{id} {player} unexpected tier {m.Difficulty}.");
                    ValidateWave(w, m, rules.Groups, rules.Interval);
                    Require(m.History.Count == rules.Interval / 30 && m.History.Last().Difficulty == tier &&
                        m.GroupsSent == rules.Groups && m.DefenseOrders + m.CaptureOrders + m.AssaultOrders == m.GroupsSent &&
                        m.UnitsSent == m.LastWave.Sum(d => 1 + w.Get(d.UnitId).Minions.Count), $"{id} inconsistent summary.");
                    if (tier == ZAdaptiveMission.Tier.Relief)
                        Require(m.DefenseOrders == 2, $"{id} relief must guard.");
                    if (tier == ZAdaptiveMission.Tier.Pressure)
                        Require(m.LastWave.Any(o => o.Type == "light"), $"{id} missing light.");
                    if (tier == ZAdaptiveMission.Tier.Standard)
                    {
                        w.Bots[0].Ignored = false;
                        for (int step = 0; step < 300; step++) w.Tick(ZConst.TICK);
                        Require(m.LastWave.Any(o => w.Get(o.UnitId) is ZObject u &&
                            Math.Abs(u.CenterX - o.X) + Math.Abs(u.CenterY - o.Y) > 16), $"{id} {player} reinforcement did not move.");
                    }
                }
                log?.Invoke($"[Misi Adaptif] {id} lulus untuk dua faksi dan tiga tingkat, termasuk gerak CPU aktif.");
            }

            var playground = ZWorld.Create(settings, load("UE"), 1);
            playground.Bots.Add(new ZBot(playground, Team.Blue, 1));
            Require(!playground.StartAdaptiveMission(Team.Red, 42), "The unit editor cannot run adaptive waves.");
        }

        static void CheckTerritory(string settings, string jungle, Action<string> log)
        {
            foreach (var side in new[] { Team.Red, Team.Blue })
            {
                var w = Start(settings, jungle, side, 42, out var m);
                foreach (var flag in w.Flags.Take(10)) w.AwardZone(flag, m.Enemy);
                At(w, 30);
                Require(m.Difficulty == ZAdaptiveMission.Tier.Standard && !m.TerritoryDecision,
                    "One early territory sample must not determine the tier.");
                foreach (var flag in w.Flags.Take(12).Where(f => f.Owner != m.Enemy)) w.AwardZone(flag, m.Enemy);
                InflictLosses(w, m.Enemy, side, 1);  // A single kill did not recover 12 lost flags in the live Jungle run.
                At(w, 60);
                Require(m.LastPerformance.Kills == 1 && m.TerritoryDecision && m.Difficulty == ZAdaptiveMission.Tier.Relief &&
                    m.LastPerformance.Score > -0.32 && m.WaveCount == 0, "Sustained territory deficit ignored.");
                At(w, 90);
                ValidateWave(w, m, 2, 90);

                var recovering = Start(settings, jungle, side, 42, out var recovery);
                foreach (var f in recovering.Flags.Take(12)) recovering.AwardZone(f, recovery.Enemy);
                At(recovering, 30);
                recovering.AwardZone(recovering.Flags[0], side);
                At(recovering, 60);
                Require(!recovery.TerritoryDecision && recovery.Difficulty == ZAdaptiveMission.Tier.Standard,
                    "Recapturing a flag should interrupt the territory streak.");

                // Start with a modest lead, then extend it slowly without crossing the normal score threshold.
                var winning = Start(settings, jungle, side, 42, out var lead);
                foreach (var f in winning.Flags.Take(3)) winning.AwardZone(f, side);
                At(winning, 30);
                for (int n = 4; n <= 8; n++)
                {
                    winning.AwardZone(winning.Flags[n - 1], side);
                    At(winning, (n - 2) * 30);
                }
                Require(lead.Difficulty == ZAdaptiveMission.Tier.Standard, "Territory pressure applied too early.");
                At(winning, 210);
                Require(lead.TerritoryDecision && lead.Difficulty == ZAdaptiveMission.Tier.Pressure,
                    "Sustained territory advantage ignored.");
            }
            log?.Invoke("[Misi Adaptif] Dominasi wilayah lulus untuk kedua faksi, termasuk defisit 0–12 di Jungle.");
        }

        static void CheckCapacity(string settings, string desert, Action<string> log)
        {
            foreach (var player in new[] { Team.Red, Team.Blue })
            foreach (int free in new[] { 8, 9, 10, 18 })
            for (int seed = 1; seed <= 16; seed++)
            {
                var w = Start(settings, desert, player, seed, out var m);
                foreach (var flag in w.Flags.Take(3)) w.AwardZone(flag, player);
                At(w, 30);
                int extra = ZWorld.MAX_UNITS_PER_TEAM - w.UnitCount(m.Enemy) - free;
                for (int i = 0; i < extra; i++)
                    w.CreateObject("robot", "grunt", 32 + 16 * (i % 10), 32 + 16 * (i / 10), m.Enemy);
                int before = w.UnitCount(m.Enemy);
                At(w, 45);
                string context = $"{player}, seed {seed}, free {free}";
                Require(m.Difficulty == ZAdaptiveMission.Tier.Pressure && before + free == ZWorld.MAX_UNITS_PER_TEAM, context);
                if (free == 8)
                    Require(m.WaveCount == 0 && m.Deferrals == 1 && m.UnitsSent == 0 && m.GroupsSent == 0 &&
                        w.UnitCount(m.Enemy) == before && m.NextWaveAt > 56.99, "Partial or early wave " + context);
                else
                {
                    Require(m.WaveCount == 1 && m.Deferrals == 0 && m.GroupsSent == 5 && m.UnitsSent <= free &&
                        w.UnitCount(m.Enemy) == before + m.UnitsSent, "Feasible wave was rejected " + context);
                    ValidateWave(w, m, 5, 45);
                }
            }

            // Two 9-member waves fill the active cap without reaching the team limit.
            var pair = Start(settings, desert, Team.Red, 42, out var director);
            foreach (var flag in pair.Flags.Take(4)) pair.AwardZone(flag, Team.Red);
            foreach (int t in new[] { 30, 45, 60, 90 }) At(pair, t);
            Require(director.WaveCount == 2 && director.UnitsSent == ZAdaptiveMission.ActiveReinforcementLimit &&
                director.Deferrals == 0, "The second 9-slot wave must fit at t=90.");
            At(pair, 120);
            At(pair, 135);
            Require(director.WaveCount == 2 && director.Deferrals == 1 &&
                pair.UnitCount(director.Enemy) < ZWorld.MAX_UNITS_PER_TEAM, "The active limit was bypassed.");
            log?.Invoke("[Misi Adaptif] Kapasitas lulus untuk 128 kasus, dua gelombang beruntun dan batas 18 anggota aktif.");
        }

        public static void Run(string settings, string desert, Action<string> log)
        {
            var compositions = new HashSet<string>();
            foreach (var player in new[] { Team.Red, Team.Blue })
            {
                var variations = new HashSet<string>();
                string first = null;
                // Keep the world, CPU, faction and performance fixed. Vary only the generator.
                for (int seed = 1; seed <= 8; seed++)
                {
                    var world = Start(settings, desert, player, seed, out var mission);
                    At(world, 30);
                    Require(mission.Seed == seed && mission.ReviewCount == 1 && mission.Difficulty == ZAdaptiveMission.Tier.Standard,
                        "The initial review or generator seed is incorrect.");
                    At(world, 59);
                    Require(mission.WaveCount == 0, "A wave launched before its interval.");
                    At(world, 60);
                    ValidateWave(world, mission, 3, 60);
                    Require(mission.LastWave.Any(w => w.Action == ZAdaptiveMission.Tactic.Capture), "No capture orders on a neutral map.");
                    var composition = string.Join("/", mission.LastWave.Select(order => order.Type).OrderBy(key => key));
                    compositions.Add(composition);
                    variations.Add(composition);
                    if (seed == 1) first = Signature(mission);
                }
                Require(variations.Count > 1, $"Seed changes did not vary the composition for {player}.");
                var repeat = Start(settings, desert, player, 1, out var replay);
                At(repeat, 30);
                At(repeat, 59);
                At(repeat, 60);
                Require(Signature(replay) == first, "Same seed and outcome generated a different wave.");
            }
            log?.Invoke($"[Misi Adaptif] PCG lulus: 8 seed per faksi, {compositions.Count} komposisi unik, hasil seed yang sama dapat diulang.");

            foreach (var player in new[] { Team.Red, Team.Blue })
            {
                var winning = Start(settings, desert, player, 914, out var pressure);
                var cpuFort = winning.Objects.First(u => u.IsFort && u.Owner == pressure.Enemy);
                var captured = winning.Flags.OrderBy(f => Math.Abs(f.CenterX - cpuFort.CenterX) + Math.Abs(f.CenterY - cpuFort.CenterY)).Take(2);
                foreach (var flag in captured) winning.AwardZone(flag, player);
                InflictLosses(winning, pressure.Enemy, player, 3);
                At(winning, 30);
                Require(pressure.Difficulty == ZAdaptiveMission.Tier.Pressure && pressure.LastPerformance.Kills == 3 &&
                        pressure.LastPerformance.FlagChange == 2, "Leading performance did not raise pressure.");
                Require(pressure.NextWaveAt < 46, "The Pressure decision did not shorten the first interval.");
                At(winning, 45);
                ValidateWave(winning, pressure, 5, 45);
                Require(pressure.LastWave.Any(w => w.Action == ZAdaptiveMission.Tactic.Assault) &&
                        pressure.LastWave.Any(w => w.Type == "light"), "Pressure must send armor and attack-move toward player-held territory.");
                Require(!pressure.LastWave.Where(w => w.Action == ZAdaptiveMission.Tactic.Assault)
                    .Any(w => !winning.Get(w.UnitId).Waypoints[0].attackTo), "The assault order must engage on approach.");

                // Combat counters must reset. The fort emergency overrides even a favourable review.
                At(winning, 60);
                Require(pressure.LastPerformance.Kills == 0 && pressure.LastPerformance.FlagChange == 0 &&
                        pressure.PreviousDifficulty == ZAdaptiveMission.Tier.Pressure && pressure.Difficulty == ZAdaptiveMission.Tier.Standard,
                    "The old performance carried over into a neutral review.");
                var fort = winning.Objects.First(u => u.IsFort && u.Owner == player);
                fort.SetHealth(fort.MaxHealth * 4 / 10);
                foreach (var flag in winning.Flags.Where(f => f.Owner != player).Take(2)) winning.AwardZone(flag, player);
                At(winning, 90);
                Require(pressure.LastPerformance.FortHealth <= 0.40 && pressure.LastPerformance.Score >= 0.32 &&
                        pressure.Difficulty == ZAdaptiveMission.Tier.Relief, "A critical fort must override a high score.");
                fort.SetHealth(fort.MaxHealth);
                At(winning, 120);
                Require(pressure.PreviousDifficulty == ZAdaptiveMission.Tier.Relief && pressure.Difficulty == ZAdaptiveMission.Tier.Standard &&
                        pressure.NextWaveAt >= winning.Time + 7.99, "Recovery skipped a tier or launched an unannounced wave.");

                Require(pressure.History.Count == 4 && pressure.TierChanges == 4 &&
                        pressure.History[0].Stats.Kills == 3 && pressure.History[1].Stats.Kills == 0 &&
                        pressure.History[2].Difficulty == ZAdaptiveMission.Tier.Relief &&
                        pressure.History[3].Time > pressure.History[2].Time, "Invalid DDA history.");
                var struggling = Start(settings, desert, player, 914, out var relief);
                var lostFlag = struggling.Flags[0];
                struggling.AwardZone(lostFlag, player);
                struggling.AwardZone(lostFlag, relief.Enemy);
                InflictLosses(struggling, player, relief.Enemy, 4);
                At(struggling, 30);
                Require(relief.Difficulty == ZAdaptiveMission.Tier.Relief && relief.LastPerformance.Losses == 4 &&
                        relief.LastPerformance.EnemyFlags == 1, "Struggling performance did not reduce pressure.");
                At(struggling, 60);
                Require(relief.WaveCount == 0 && relief.NextWaveAt >= 90, "Relief did not postpone the wave.");
                At(struggling, 90);
                ValidateWave(struggling, relief, 2, 90);
                Require(relief.LastWave.All(w => w.Action == ZAdaptiveMission.Tactic.Defend &&
                        struggling.Get(w.UnitId).IsRobot && !struggling.Get(w.UnitId).Waypoints[0].attackTo),
                    "Relief must produce infantry that deploys defensively.");
                var defending = struggling.Get(relief.LastWave[0].UnitId);
                var post = relief.LastWave[0];
                defending.SetCords(post.GoalX - defending.WidthPix / 2, post.GoalY - defending.HeightPix / 2);
                At(struggling, 92);
                Require(!ZWorld.PatrolDeviation || defending.HoldPosition, "A defender that arrived should hold its position.");
                At(struggling, 131);
                Require(!defending.HoldPosition, "The defensive hold did not expire.");
            }
            log?.Invoke("[Misi Adaptif] DDA dan AI lulus: kinerja naik menyiapkan 5/45 dan aksi tekan, kinerja turun menyiapkan 2/90 dan aksi bertahan.");

            log?.Invoke("[Misi Adaptif] Evaluasi beruntun lulus: metrik direset, benteng kritis diprioritaskan, pemulihan bertahap.");
            var blocked = Start(settings, desert, Team.Red, 8, out var retry);
            var zoneOwners = blocked.Zones.Select(z => z.Owner).ToArray();
            blocked.Zones.ForEach(z => z.Owner = Team.Red);
            int startingUnits = blocked.UnitCount(retry.Enemy);
            At(blocked, 30);
            At(blocked, 60);
            Require(retry.WaveCount == 0 && blocked.UnitCount(retry.Enemy) == startingUnits && retry.DeferredReason != null,
                "Unsafe territory must defer the entire wave.");
            for (int i = 0; i < zoneOwners.Length; i++) blocked.Zones[i].Owner = zoneOwners[i];
            At(blocked, 72);
            ValidateWave(blocked, retry, 3, 60);

            // Unlike the isolated checks, let the ordinary CPU planner and pathfinder run at the actual simulation tick.
            blocked.Bots[0].Ignored = false;
            for (int i = 0; i < 300; i++) blocked.Tick(ZConst.TICK);
            Require(retry.LastWave.Any(order => {
                var unit = blocked.Get(order.UnitId);
                return unit != null && (Math.Abs(unit.CenterX - order.X) + Math.Abs(unit.CenterY - order.Y) > 16);
            }), "The reinforcements did not move under the live CPU planner.");
            var defeated = blocked.Objects.First(o => o.IsFort && o.Owner == retry.Enemy);
            defeated.SetHealth(0);
            blocked.UpdateObjectHealth(defeated);
            At(blocked, 80);
            Require(blocked.GameOver && blocked.Winner == Team.Red, "Destroying the CPU fort did not end the mission.");
            At(blocked, 180);
            Require(retry.WaveCount == 1 && retry.ReviewCount == 2, "The director continued after game over.");

            var full = Start(settings, desert, Team.Red, 8, out var capped);
            int missing = ZWorld.MAX_UNITS_PER_TEAM - full.UnitCount(capped.Enemy);
            for (int i = 0; i < missing; i++)
                full.CreateObject("robot", "grunt", 32 + 16 * (i % 10), 32 + 16 * (i / 10), capped.Enemy);
            At(full, 30);
            At(full, 60);
            Require(capped.WaveCount == 0 && full.UnitCount(capped.Enemy) <= ZWorld.MAX_UNITS_PER_TEAM &&
                    capped.DeferredReason == "batas pasukan CPU", "The wave bypassed the team's unit cap.");

            var classic = ZWorld.Create(settings, desert, 41);
            At(classic, 100);
            Require(classic.AdaptiveMission == null, "A classic match accidentally acquired a director.");
            Require(!classic.StartAdaptiveMission(Team.Red, 41), "Adaptive was allowed without a CPU opponent.");
            classic.Bots.Add(new ZBot(classic, Team.Red, 2));
            classic.Bots.Add(new ZBot(classic, Team.Blue, 3));
            Require(!classic.StartAdaptiveMission(Team.Red, 41), "Adaptive was allowed in a bot-versus-bot match.");
            log?.Invoke("[Misi Adaptif] Validasi lulus: spawn tertunda saat area tidak aman, retry berhasil, batas unit berlaku, mode klasik tetap terpisah.");
        }

        static ZWorld Start(string settings, string map, Team player, int seed, out ZAdaptiveMission mission)
        {
            var world = ZWorld.Create(settings, map, 1);
            var cpu = player == Team.Red ? Team.Blue : Team.Red;
            world.Bots.Add(new ZBot(world, cpu, 1) { Ignored = true });
            Require(world.StartAdaptiveMission(player, seed), "Could not start adaptive " + world.Map.file);
            mission = world.AdaptiveMission;
            Require(!world.StartAdaptiveMission(player, seed), "A second director replaced a running one.");
            return world;
        }

        static void At(ZWorld world, double time)
        {
            world.Time = time;
            world.Tick(0.01);
        }

        static void InflictLosses(ZWorld world, Team victim, Team attacker, int count)
        {
            var killer = world.Objects.First(o => o.IsMobile && o.Owner == attacker && !o.IsMinion);
            var targets = world.Objects.Where(o => o.IsMobile && o.Owner == victim && !o.IsMinion && !o.IsFortDefender).Take(count).ToArray();
            Require(targets.Length == count, "The scenario has too few units to exercise the loss metric.");
            foreach (var unit in targets)
            {
                unit.SetHealth(0);
                world.UpdateObjectHealth(unit, killer.Id);
            }
        }

        static void ValidateWave(ZWorld world, ZAdaptiveMission mission, int groups, int interval)
        {
            Require(mission.WaveCount == 1 && mission.LastWave.Count == groups && mission.Rules.Interval == interval,
                $"Expected one wave of {groups}/{interval}, actual {mission.WaveCount}/{mission.LastWave.Count}/{mission.DeferredReason}.");
            Require(mission.LastWave.Count(w => !world.Get(w.UnitId).IsRobot) <= mission.Rules.MaxVehicles &&
                    mission.LastWave.Sum(w => 1 + world.Get(w.UnitId).Minions.Count) <= ZAdaptiveMission.ActiveReinforcementLimit,
                "Wave exceeded its vehicle or active unit limit.");
            int cost = mission.LastWave.Sum(d => d.Type switch
            {
                "grunt" or "psycho" => 1, "tough" or "jeep" => 2, "light" => 3, _ => int.MaxValue
            });
            Require(cost <= mission.Rules.Budget, "Wave exhausted its budget.");
            var spots = new HashSet<(int, int)>();
            foreach (var order in mission.LastWave)
            {
                var unit = world.Get(order.UnitId);
                Require(unit != null && unit.Owner == mission.Enemy && spots.Add((order.X, order.Y)), "Invalid or duplicated deployed unit.");
                Require(world.ZoneOf(unit)?.Owner == mission.Enemy && unit.Waypoints.Count > 0, "A deployment has no valid CPU entry or order.");
                var reach = world.Pathing.Reach;
                var (sx, sy) = ZReach.FootTile(unit.LocX, unit.LocY);
                int footprint = unit.IsRobot ? 1 : 2;
                for (int y = sy; y < sy + footprint; y++)
                    for (int x = sx; x < sx + footprint; x++)
                        Require((world.Map.ClassAt(x, y) is ZClass.Ground or ZClass.Road) && !world.Map.LavaAt(x, y),
                            "A reinforcement spawned outside dry land.");
                Require(!mission.LastWave.Any(other => other.UnitId != order.UnitId &&
                    Math.Abs(world.Get(other.UnitId).LocX - unit.LocX) < 64 &&
                    Math.Abs(world.Get(other.UnitId).LocY - unit.LocY) < 64), "Spawn spacing violated.");
                int component = reach.Comp(sx, sy, unit.IsRobot, false);
                Require(component >= 0 && reach.PointOk(order.GoalX, order.GoalY, unit.IsRobot, false, component), "A generated mission point cannot be reached.");
                Require(world.Events.Any(e => e.type == ZEventType.Created && e.objId == unit.Id), "The spawned unit did not emit a view event.");
                foreach (var member in unit.Minions)
                    Require(world.Events.Any(e => e.type == ZEventType.Created && e.objId == member.Id), "A squad member did not emit a view event.");
            }
        }

        static string Signature(ZAdaptiveMission mission) => string.Join("|", mission.LastWave.Select(w => $"{w.Type}:{w.X},{w.Y}>{w.GoalX},{w.GoalY}:{w.Action}"));

        static void Require(bool condition, string error)
        {
            if (!condition) throw new InvalidOperationException("[Misi Adaptif] " + error);
        }
    }
}
