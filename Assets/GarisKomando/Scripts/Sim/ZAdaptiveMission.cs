using System;
using System.Collections.Generic;

namespace GarisKomando.Sim
{
    /// <summary>Optional mission mode for campaign maps. The sim clock drives both the performance review and the reinforcement generator.</summary>
    public sealed class ZAdaptiveMission
    {
        public static readonly IReadOnlyList<string> Levels = Array.AsReadOnly(new[] { "L02", "L07", "L16", "L17", "L18" });

        // Construct the whitelist only once. The menu checks eligibility every frame.
        static readonly Dictionary<string, string> Maps = CreateMapIndex();

        static Dictionary<string, string> CreateMapIndex()
        {
            var maps = new Dictionary<string, string>();
            foreach (var id in Levels) maps.Add(id, $"p02_bb_orig{id.Substring(1)}.map");
            return maps;
        }

        public static string MapFile(string level) => level != null && Maps.TryGetValue(level, out var file) ? file : null;

        internal static string LevelForMap(string file)
        {
            foreach (var map in Maps)
                if (map.Value == file) return map.Key;
            return null;
        }

        public const string Preference = "gk_adaptive_mission";
        public const int ReviewInterval = 30;
        public const int ActiveReinforcementLimit = 18;
        const int RetryDelay = 12;
        const int WarningTime = 8;
        const int DefendDuration = 40;

        public enum Tier { Relief, Standard, Pressure }
        public enum Tactic { Defend, Capture, Assault }

        public readonly struct WaveRules
        {
            public readonly int Groups, Interval, Budget, MaxVehicles;
            internal WaveRules(int groups, int interval, int budget, int maxVehicles)
            {
                Groups = groups;
                Interval = interval;
                Budget = budget;
                MaxVehicles = maxVehicles;
            }
        }

        public readonly struct Performance
        {
            public readonly int Kills, Losses, Flags, EnemyFlags, FlagChange;
            public readonly double FortHealth, Score;
            internal Performance(int kills, int losses, int flags, int enemyFlags, int flagChange, double fortHealth, double score)
            {
                Kills = kills;
                Losses = losses;
                Flags = flags;
                EnemyFlags = enemyFlags;
                FlagChange = flagChange;
                FortHealth = fortHealth;
                Score = score;
            }
        }

        public readonly struct ReviewSample
        {
            public readonly double Time;
            public readonly Tier Difficulty;
            public readonly Performance Stats;

            internal ReviewSample(double time, Tier difficulty, Performance stats)
            {
                Time = time;
                Difficulty = difficulty;
                Stats = stats;
            }
        }

        public readonly struct Deployment
        {
            public readonly string Type;
            public readonly int UnitId, X, Y, GoalX, GoalY, TargetId;
            public readonly Tactic Action;

            internal Deployment(string type, int unitId, int x, int y, int goalX, int goalY, int targetId, Tactic action)
            {
                Type = type;
                UnitId = unitId;
                X = x;
                Y = y;
                GoalX = goalX;
                GoalY = goalY;
                TargetId = targetId;
                Action = action;
            }
        }

        readonly ZWorld world;
        readonly Team player;
        readonly ZBot bot;
        readonly ZRng random;
        readonly Action<string> report;
        readonly List<int> reinforcementIds = new List<int>();
        readonly Dictionary<int, (int x, int y, double releaseAt)> guards = new Dictionary<int, (int, int, double)>();
        readonly List<int> released = new List<int>();
        readonly List<Deployment> lastWave = new List<Deployment>();

        readonly struct UnitType
        {
            public readonly string Key;
            public readonly bool Robot;
            public readonly int Cost;
            public readonly Tier Minimum;
            public UnitType(string key, bool robot, int cost, Tier minimum)
            {
                Key = key;
                Robot = robot;
                Cost = cost;
                Minimum = minimum;
            }
        }

        static readonly UnitType[] Types =
        {
            new UnitType("grunt", true, 1, Tier.Relief),
            new UnitType("psycho", true, 1, Tier.Relief),
            new UnitType("tough", true, 2, Tier.Standard),
            new UnitType("jeep", false, 2, Tier.Standard),
            new UnitType("light", false, 3, Tier.Pressure)
        };

        readonly struct Placement
        {
            public readonly UnitType Unit;
            public readonly int TileX, TileY, GoalX, GoalY, TargetId;
            public readonly Tactic Action;
            public Placement(UnitType unit, int tx, int ty, int goalX, int goalY, int target, Tactic action)
            {
                Unit = unit;
                TileX = tx;
                TileY = ty;
                GoalX = goalX;
                GoalY = goalY;
                TargetId = target;
                Action = action;
            }
        }

        public int Seed { get; }
        public Tier PreviousDifficulty { get; private set; } = Tier.Standard;
        public Tier Difficulty { get; private set; } = Tier.Standard;
        public WaveRules Rules => For(Difficulty);
        public Performance LastPerformance { get; private set; }
        readonly List<ReviewSample> history = new List<ReviewSample>();
        public IReadOnlyList<ReviewSample> History => history;
        public int ReviewCount => history.Count;
        public int TierChanges { get; private set; }
        public bool TerritoryDecision { get; private set; }
        int previousLead;
        public int GroupsSent { get; private set; }
        public int UnitsSent { get; private set; }
        public int DefenseOrders { get; private set; }
        public int CaptureOrders { get; private set; }
        public int AssaultOrders { get; private set; }
        public int Deferrals { get; private set; }
        public double LastWaveAt => lastWaveAt;
        public double NextReviewAt => reviewAt;
        public int WaveCount { get; private set; }
        public string DeferredReason { get; private set; }
        public IReadOnlyList<Deployment> LastWave => lastWave;
        public double NextWaveAt => Math.Max(waveAt, retryAt);
        public Team Enemy => bot.Team;

        int intervalKills, intervalLosses, priorFlags;
        double reviewAt, waveAt, retryAt, lastWaveAt, guardCheckAt;

        internal ZAdaptiveMission(ZWorld world, Team player, ZBot bot, int seed, Action<string> report)
        {
            this.world = world;
            this.player = player;
            this.bot = bot;
            this.report = report;
            Seed = seed;
            random = new ZRng(unchecked(seed * 7919 + (int)player * 101 + 173));
            lastWaveAt = world.Time;
            reviewAt = world.Time + ReviewInterval;
            waveAt = world.Time + Rules.Interval;
            priorFlags = CountFlags(player);
            LastPerformance = new Performance(0, 0, priorFlags, CountFlags(Enemy), 0, FortHealth(), 0);
            report?.Invoke($"[Misi Adaptif] {LevelForMap(world.Map.file)} | pemain {player} | seed {seed} | gelombang pertama dalam {Rules.Interval} dtk");
        }

        public static WaveRules For(Tier tier)
        {
            switch (tier)
            {
                case Tier.Relief: return new WaveRules(2, 90, 2, 0);
                case Tier.Pressure: return new WaveRules(5, 45, 10, 2);
                default: return new WaveRules(3, 60, 5, 1);
            }
        }

        public static string Name(Tier tier)
        {
            switch (tier)
            {
                case Tier.Relief: return "RINGAN";
                case Tier.Pressure: return "BERAT";
                default: return "SEDANG";
            }
        }

        public static string Name(Tactic tactic)
        {
            switch (tactic)
            {
                case Tactic.Defend: return "BERTAHAN";
                case Tactic.Assault: return "TEKAN WILAYAH";
                default: return "REBUT BENDERA";
            }
        }

        internal void NoteDeath(ZObject unit, ZObject attacker)
        {
            if (world.GameOver || !unit.IsMobile || unit.IsFortDefender) return;
            if (unit.Owner == player) intervalLosses++;
            else if (unit.Owner == Enemy && attacker?.Owner == player) intervalKills++;
        }

        internal void Tick()
        {
            if (world.GameOver) return;
            if (world.Time >= guardCheckAt)
            {
                guardCheckAt = world.Time + 1;
                UpdateGuards();
            }
            if (world.Time + 0.0001 >= reviewAt) Review();
            if (world.Time + 0.0001 >= NextWaveAt) GenerateWave();
        }

        int CountFlags(Team team)
        {
            int count = 0;
            foreach (var flag in world.Flags)
                if (flag.Owner == team) count++;
            return count;
        }

        double FortHealth()
        {
            var fort = world.Objects.Find(o => o.IsFort && o.Owner == player && !o.Destroyed);
            return fort == null ? 0 : (double)fort.Health / Math.Max(1, fort.MaxHealth);
        }

        void Review()
        {
            int flags = CountFlags(player), enemyFlags = CountFlags(Enemy);
            int gain = flags - priorFlags;
            double fortHealth = FortHealth();
            double combat = Math.Clamp((intervalKills - intervalLosses) / 4.0, -1.0, 1.0);
            double territory = (flags - enemyFlags) / (double)Math.Max(1, world.Flags.Count);
            double advance = Math.Clamp(gain / 2.0, -1.0, 1.0);
            double score = 0.45 * combat + 0.30 * territory + 0.25 * advance;
            LastPerformance = new Performance(intervalKills, intervalLosses, flags, enemyFlags, gain, fortHealth, score);
            priorFlags = flags;
            intervalKills = intervalLosses = 0;
            reviewAt += ReviewInterval;

            // Territory alone contributes at most 0.30. On large maps the score can stay inside
            // the neutral band for the entire opening even if one side controls every flag.
            // A single kill must not cancel sustained territorial pressure. Require the net score
            // to point in the same direction as the flag margin, with no flag recovery in progress.
            int lead = territory >= 0.60 && gain >= 0 && score >= 0.08 ? 1 :
                territory <= -0.60 && gain <= 0 && score <= -0.08 ? -1 : 0;
            PreviousDifficulty = Difficulty;
            TerritoryDecision = false;
            if (fortHealth <= 0.40) Difficulty = Tier.Relief;
            else if (Difficulty == Tier.Relief && score >= 0.08) Difficulty = Tier.Standard;
            else if (Difficulty == Tier.Pressure && score <= 0.12) Difficulty = Tier.Standard;
            else if (Difficulty == Tier.Standard && score <= -0.32) Difficulty = Tier.Relief;
            else if (Difficulty == Tier.Standard && score >= 0.32) Difficulty = Tier.Pressure;
            else if (Difficulty == Tier.Standard && lead != 0 && previousLead == lead)
            {
                Difficulty = lead < 0 ? Tier.Relief : Tier.Pressure;
                TerritoryDecision = true;
            }
            previousLead = lead;

            history.Add(new ReviewSample(world.Time, Difficulty, LastPerformance));
            if (PreviousDifficulty != Difficulty)
            {
                TierChanges++;
                waveAt = Math.Max(world.Time + WarningTime, lastWaveAt + Rules.Interval);
            }
            var p = LastPerformance;
            string reason = fortHealth <= 0.40 ? "benteng kritis" : TerritoryDecision ? "selisih wilayah dua evaluasi" : "skor";
            report?.Invoke($"[Misi Adaptif/DDA] t={world.Time:F0} | musuh kalah {p.Kills}, unit hilang {p.Losses}, bendera {p.Flags}-{p.EnemyFlags} (delta {p.FlagChange:+0;-0;0}), benteng {p.FortHealth:P0}, skor {p.Score:+0.00;-0.00;0.00} | {Name(PreviousDifficulty)} > {Name(Difficulty)} ({reason}) | {Rules.Groups} regu/unit, jeda {Rules.Interval} dtk");
        }

        void GenerateWave()
        {
            reinforcementIds.RemoveAll(id => world.Get(id) is not ZObject unit || unit.Destroyed || unit.Owner != Enemy);
            int capacity = Math.Min(ActiveReinforcementLimit - reinforcementIds.Count,
                ZWorld.MAX_UNITS_PER_TEAM - world.UnitCount(Enemy));
            var rules = Rules;
            var fort = world.Objects.Find(o => o.IsFort && o.Owner == Enemy && !o.Destroyed);
            if (fort == null)
            {
                Defer("benteng CPU tidak tersedia");
                return;
            }
            if (capacity < rules.Groups || !TryComposition(rules, capacity, out var composition))
            {
                Defer("batas pasukan CPU");
                return;
            }
            if (!TryPlace(fort, composition, out var placements))
            {
                Defer("titik masuk aman belum tersedia");
                return;
            }

            lastWave.Clear();
            foreach (var place in placements)
            {
                int x = place.TileX * 16, y = place.TileY * 16;
                var unit = place.Unit.Robot
                    ? world.CreateRobotGroup(place.Unit.Key, x, y, Enemy)
                    : world.CreateObject("vehicle", place.Unit.Key, x, y, Enemy);
                GroupsSent++;
                UnitsSent += 1 + unit.Minions.Count;
                if (place.Action == Tactic.Defend) DefenseOrders++;
                else if (place.Action == Tactic.Assault) AssaultOrders++;
                else CaptureOrders++;
                TrackSpawn(unit);
                foreach (var member in unit.Minions) TrackSpawn(member);

                bot.OrderAdaptiveReinforcement(unit, place.GoalX, place.GoalY, place.TargetId, place.Action == Tactic.Assault);
                if (place.Action == Tactic.Defend)
                    guards.Add(unit.Id, (place.GoalX, place.GoalY, world.Time + DefendDuration));
                lastWave.Add(new Deployment(unit.Type, unit.Id, unit.CenterX, unit.CenterY,
                    place.GoalX, place.GoalY, place.TargetId, place.Action));
            }
            WaveCount++;
            DeferredReason = null;
            retryAt = 0;
            lastWaveAt = world.Time;
            waveAt = world.Time + rules.Interval;
            var orders = lastWave.ConvertAll(o => $"{o.Type}#{o.UnitId} ({o.X / 16},{o.Y / 16}) > {Name(o.Action)} ({o.GoalX / 16},{o.GoalY / 16})");
            report?.Invoke($"[Misi Adaptif/PCG+AI] t={world.Time:F0} | gelombang {WaveCount}, {Name(Difficulty)}, {lastWave.Count} regu/unit | {string.Join(" | ", orders)}");
        }

        bool TryComposition(WaveRules rules, int capacity, out List<UnitType> result)
        {
            result = new List<UnitType>(rules.Groups);
            return CompleteComposition(rules, result, rules.Budget, capacity, 0);
        }

        // The limit counts individual squad members. A cheap group can occupy more slots than
        // an expensive one. Try the seeded choice first and backtrack only if its suffix cannot fit.
        // The search is finite (5 groups at most) and never creates a partial wave in the world.
        bool CompleteComposition(WaveRules rules, List<UnitType> plan, int budget, int capacity, int vehicles)
        {
            int remaining = rules.Groups - plan.Count;
            if (remaining == 0) return true;
            if (capacity < remaining || budget < remaining) return false;

            var candidates = new List<UnitType>(Types.Length);
            foreach (var unit in Types)
            {
                if (plan.Count == 0 && (Difficulty == Tier.Standard && unit.Robot ||
                    Difficulty == Tier.Pressure && unit.Key != "light")) continue;
                if (unit.Minimum > Difficulty || !unit.Robot && vehicles >= rules.MaxVehicles) continue;
                int size = UnitSize(unit);
                if (size > 0 && unit.Cost + remaining - 1 <= budget && size + remaining - 1 <= capacity)
                    candidates.Add(unit);
            }
            while (candidates.Count > 0)
            {
                int pick = random.Next(candidates.Count);
                var unit = candidates[pick];
                candidates.RemoveAt(pick);
                plan.Add(unit);
                if (CompleteComposition(rules, plan, budget - unit.Cost, capacity - UnitSize(unit),
                    vehicles + (unit.Robot ? 0 : 1))) return true;
                plan.RemoveAt(plan.Count - 1);
            }
            return false;
        }

        int UnitSize(UnitType unit)
        {
            var stats = world.S.Unit(unit.Key);
            return stats == null ? 0 : unit.Robot ? stats.group_amount : 1;
        }

        bool TryPlace(ZObject fort, List<UnitType> units, out List<Placement> placed)
        {
            const int searchRadius = 16;
            int fx = fort.CenterX / 16, fy = fort.CenterY / 16;
            var tiles = new List<(int x, int y)>();
            for (int y = fy - searchRadius; y <= fy + searchRadius; y++)
                for (int x = fx - searchRadius; x <= fx + searchRadius; x++)
                {
                    if (Math.Max(Math.Abs(x - fx), Math.Abs(y - fy)) < 5) continue;
                    int zone = world.GetZoneIndex(x * 16 + 16, y * 16 + 16);
                    if (zone >= 0 && world.Zones[zone].Owner == Enemy) tiles.Add((x, y));
                }
            for (int i = tiles.Count - 1; i > 0; i--)
            {
                int swap = random.Next(i + 1);
                (tiles[i], tiles[swap]) = (tiles[swap], tiles[i]);
            }

            var threats = world.Objects.FindAll(o => o.Owner == player && o.IsUnit && !o.Destroyed);
            placed = new List<Placement>(units.Count);
            foreach (var unit in units)
            {
                int before = placed.Count;
                foreach (var tile in tiles)
                {
                    if (placed.Exists(p => Math.Abs(p.TileX - tile.x) < 4 && Math.Abs(p.TileY - tile.y) < 4)) continue;
                    var (x, y) = ZReach.FootCentre(tile.x, tile.y, unit.Robot);
                    if (threats.Exists(o => DistanceSquared(x, y, o.CenterX, o.CenterY) < 96 * 96)) continue;
                    if (!CanDeployAt(unit, tile.x, tile.y, x, y)) continue;
                    if (!TryObjective(fort, unit, x, y, out int gx, out int gy, out int target, out Tactic action)) continue;
                    placed.Add(new Placement(unit, tile.x, tile.y, gx, gy, target, action));
                    break;
                }
                if (placed.Count == before) return false;
            }
            return true;
        }

        bool CanDeployAt(UnitType type, int tx, int ty, int centerX, int centerY)
        {
            int tiles = type.Robot ? 1 : 2;
            int size = tiles * 16;
            int x = tx * 16, y = ty * 16, right = x + size, bottom = y + size;
            if (!world.Pathing.Reach.BoxFree(x - 4, y - 4, size + 8, size + 8, type.Robot, false)) return false;
            int zone = world.GetZoneIndex(x, y);
            if (zone < 0 || world.Zones[zone].Owner != Enemy || world.GetZoneIndex(right - 1, bottom - 1) != zone) return false;
            for (int row = ty; row < ty + tiles; row++)
                for (int col = tx; col < tx + tiles; col++)
                    if (!DryTile(col, row)) return false;
            if (world.NearParkedShuttle(tx, ty)) return false;

            foreach (var o in world.Objects)
            {
                if (o.Destroyed && o.Kind != ZKind.Building) continue;
                if (x - 8 < o.LocX + o.WidthPix && right + 8 > o.LocX &&
                    y - 8 < o.LocY + o.HeightPix && bottom + 8 > o.LocY) return false;
            }
            if (ZWorld.ParkingKeepOutMap == world.Map.file)
                foreach (var prop in ZWorld.ParkingKeepOut)
                {
                    int nearX = Math.Clamp(prop.x, x - 4, right + 4);
                    int nearY = Math.Clamp(prop.y, y - 4, bottom + 4);
                    if (DistanceSquared(prop.x, prop.y, nearX, nearY) <= prop.r * prop.r) return false;
                }

            return !world.NearGateFace(x, y, right, bottom, 24) &&
                !world.InExitLane(centerX, centerY, size / 2 + 4);
        }

        bool DryTile(int x, int y) =>
            (world.Map.ClassAt(x, y) is ZClass.Ground or ZClass.Road) && !world.Map.LavaAt(x, y);

        bool TryObjective(ZObject fort, UnitType unit, int x, int y, out int gx, out int gy, out int target, out Tactic action)
        {
            var reach = world.Pathing.Reach;
            var (tx, ty) = ZReach.FootTileAt(x, y, unit.Robot);
            int component = reach.Comp(tx, ty, unit.Robot, false);
            gx = x;
            gy = y;
            target = -1;
            action = Tactic.Defend;
            if (component < 0) return false;

            if (Difficulty != Tier.Relief)
            {
                int best = int.MaxValue;
                bool assault = Difficulty == Tier.Pressure;
                bool foundPreferred = false;
                foreach (var flag in world.Flags)
                {
                    if (flag.Owner == Enemy) continue;
                    int half = unit.Robot ? 8 : 16;
                    bool MissesFlag(int px, int py) => px - half >= flag.LocX + flag.WidthPix ||
                        px + half <= flag.LocX || py - half >= flag.LocY + flag.HeightPix || py + half <= flag.LocY;
                    if (!reach.Nearest(flag.CenterX, flag.CenterY, unit.Robot, false, component, MissesFlag,
                        out int nx, out int ny, 2)) continue;
                    bool preferred = flag.Owner == (assault ? player : Team.Neutral);
                    int rating = DistanceSquared(x, y, nx, ny);
                    if (foundPreferred && !preferred) continue;
                    if (preferred == foundPreferred && rating >= best) continue;
                    foundPreferred = preferred;
                    best = rating;
                    gx = nx;
                    gy = ny;
                    target = flag.Id;
                    action = assault && flag.Owner == player ? Tactic.Assault : Tactic.Capture;
                }
                if (target >= 0) return true;
            }

            // Defenders move a short distance toward the front, within the CPU's own territory.
            int towardX = x + Math.Sign(world.Path.WidthPix / 2 - fort.CenterX) * 48;
            int towardY = y + Math.Sign(world.Path.HeightPix / 2 - fort.CenterY) * 48;
            bool OutsideDefenseArea(int px, int py)
            {
                var (gxTile, gyTile) = ZReach.FootTileAt(px, py, unit.Robot);
                int span = unit.Robot ? 1 : 2;
                for (int row = gyTile; row < gyTile + span; row++)
                    for (int col = gxTile; col < gxTile + span; col++)
                        if (!DryTile(col, row)) return true;
                int zone = world.GetZoneIndex(px, py);
                return zone < 0 || world.Zones[zone].Owner != Enemy ||
                    DistanceSquared(x, y, px, py) < 16 * 16 || world.InExitLane(px, py, 16);
            }
            return reach.Nearest(towardX, towardY, unit.Robot, false, component, OutsideDefenseArea, out gx, out gy, 4);
        }

        static int DistanceSquared(int ax, int ay, int bx, int by)
        {
            int x = ax - bx, y = ay - by;
            return x * x + y * y;
        }

        void TrackSpawn(ZObject unit)
        {
            reinforcementIds.Add(unit.Id);
            world.Emit(ZEventType.Created, unit);
        }

        void Defer(string reason)
        {
            if (DeferredReason != reason)
                report?.Invoke($"[Misi Adaptif/PCG] t={world.Time:F0} | gelombang ditunda, {reason}");
            Deferrals++;
            DeferredReason = reason;
            retryAt = world.Time + RetryDelay;
        }

        internal bool Guarding(ZObject unit) => guards.ContainsKey(unit.Id);

        void UpdateGuards()
        {
            released.Clear();
            foreach (var guard in guards)
            {
                var unit = world.Get(guard.Key);
                if (unit == null || unit.Destroyed || unit.Owner != Enemy)
                {
                    released.Add(guard.Key);
                    continue;
                }
                if (world.Time >= guard.Value.releaseAt)
                {
                    if (unit.HoldPosition) world.SendWaypoints(Enemy, unit, Array.Empty<ZWaypoint>());
                    released.Add(guard.Key);
                }
                else if (!unit.HoldPosition && (unit.Waypoints.Count == 0 ||
                    DistanceSquared(unit.CenterX, unit.CenterY, guard.Value.x, guard.Value.y) <= 20 * 20))
                    world.SendHold(Enemy, unit);
            }
            foreach (int id in released) guards.Remove(id);
        }
    }

    public sealed partial class ZWorld
    {
        public ZAdaptiveMission AdaptiveMission { get; private set; }

        public bool StartAdaptiveMission(Team player, int seed, Action<string> report = null)
        {
            if (AdaptiveMission != null || ZAdaptiveMission.LevelForMap(Map?.file) == null ||
                GameOver || player == Team.Neutral || Bots.Count != 1 || Bots[0].Team == player || Bots[0].Team == Team.Neutral)
                return false;
            AdaptiveMission = new ZAdaptiveMission(this, player, Bots[0], seed, report);
            return true;
        }
    }

    public sealed partial class ZBot
    {
        internal void OrderAdaptiveReinforcement(ZObject unit, int x, int y, int flag, bool attackOnMove)
        {
            var order = new ZWaypoint { mode = WpMode.Move, refId = flag, x = x, y = y, attackTo = attackOnMove };
            if (W.SendWaypoints(Team, unit, new[] { order }) && ClientView) Relay(unit);
        }
    }
}
