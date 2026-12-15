using System.Collections.Generic;

namespace GarisKomando.Sim
{
    /// <summary>
    /// Rifle pairs, deviation DV78. the baseline: a bullet that hits removes the attacker's attack_damage whatever the target is
    /// ; a grunt's rifle takes 11 HP of a grunt's 1081 per hit, so two grunt squads without grenades
    /// stand and fire at each other for minutes. GarisKomando: for the attacker / target pairs of ZWorld.RiflePair a bullet that hits the
    /// robot removes the pair's own value instead. Only the damage of that hit changes: the hit roll, the cooldown, the range, who
    /// is engaged, grenades (thrown as before while the squad has any) and every pair not listed stay the baseline's. The roof defender of a
    /// fort (DV41) is left out on both sides. Pure sim, no extra draw from the baseline's rand() stream.
    /// </summary>
    public partial class ZObject
    {
        /// <summary>ProcessAttackDamage, hitscan branch, a hit that is not a driver snipe: the HP it removes from t. DV78 for a
        /// listed robot pair, else HullDamage (the baseline's Damage, DV29).</summary>
        int DirectHitDamage(ZObject t) => HeroHit(BaseHitDamage(t));                      // DV108: a hero squad's strong shot (Sim/ZHeroSquad.cs); every other robot: as before

        /// <summary>The hit of a robot of this type (before DV108's strong shot).</summary>
        int BaseHitDamage(ZObject t)
        {
            if (ZWorld.RiflePairDeviation && IsRobot && t.IsRobot && !IsFortDefender && !t.IsFortDefender)
            {
                int pair = PairHit(t.Type);
                if (pair > Damage) return SmallArmsHit(t, pair);
            }
            return SmallArmsHit(t, HullDamage(t));                                       // 1.5 DV212 (kit small_arms_balance_r8): a grunt / psycho / jeep gun / gatling hit on a robot on foot (Sim/ZObject.SmallArms.cs); part 2 (off): a hull
        }

        int PairHit(string target)
        {
            if (target == "grunt" && U?.ScopedGruntHit is int local) return local;
            return ZWorld.RiflePair.TryGetValue((Type, target), out int pair) ? pair : 0;
        }
    }

    public sealed partial class ZWorld
    {
        /// <summary>DV78 switch. Static like SnipeDeviation: ZGame sets it at every start (on, off in 'Classic mode');
        /// off by default so every headless world (parity rows, tests) keeps the baseline's damage.</summary>
        public static bool RiflePairDeviation = false;

        /// <summary>DV78: HP one rifle hit removes, per attacker robot type and target robot type (the baseline: the attacker's damage, grunt 11).
        /// Set on counted mirror fights of two fresh squads (Editor menu GarisKomando/Deviations/Count Grunt Mirror Fights).</summary>
        public static readonly Dictionary<(string attacker, string target), int> RiflePair =
            new Dictionary<(string attacker, string target), int>
            {
                [("grunt", "grunt")] = 125,    // 9 hits fell a grunt (the baseline: 99): two fresh squads standing in range, one is dead after about 10 s
                [("grunt", "sniper")] = 100,   // 1.2 sniper balance: 18 hits fell a sniper (the baseline 11: 160 hits, rifles could not hurt them)
                [("psycho", "sniper")] = 90,   // 1.2 sniper balance: 20 hits fell a sniper (the baseline 26: 68 hits)
            };
    }
}
