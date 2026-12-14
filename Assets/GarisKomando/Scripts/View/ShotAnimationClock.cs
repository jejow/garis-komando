namespace GarisKomando
{
    /// <summary>
    /// Controls the timing of each unit's firing animation, visual effects and sounds.
    /// The simulation calculates damage independently of the visible frames.
    /// </summary>
    public sealed class ShotAnimationClock
    {
        public enum Kind { PerRoll, Rifle, Sniper, Toggle, Pyro, Laser }

        public static Kind KindOf(string type)
        {
            switch (type)
            {
                case "grunt": return Kind.Rifle;                                      // simulation
                case "sniper": return Kind.Sniper;                                    // simulation
                case "psycho": case "jeep": case "gatling": return Kind.Toggle;      // simulation, simulation
                case "pyro": return Kind.Pyro;                                        // simulation
                case "laser": return Kind.Laser;                                      // simulation
                default: return Kind.PerRoll;                                         // APC crew: one bullet per roll
            }
        }

        /// <summary>Mean interval in seconds between visible shots on a continuous clock.</summary>
        public static double MeanPeriod(Kind k)
        {
            const double r = 0.495;                                                   // mean of (rand() % 100) * 0.01
            switch (k)
            {
                case Kind.Rifle: return 2 * (0.40 + 0.2 * r);                         // 0.998 s: bullet on every 2nd 0.40-0.60 s step
                case Kind.Sniper: return 2 * (0.30 + 0.18 * r);                       // 0.778 s
                case Kind.Toggle: return 2 * (0.07 + 0.03 * r);                       // 0.170 s
                case Kind.Pyro: return (0.07 + 0.03 * r) + 2 * (0.05 + 0.03 * r);     // 0.215 s
                case Kind.Laser: return (0.30 + 0.2 * r) + 2 * (0.05 + 0.03 * r);     // 0.529 s
                default: return 0;
            }
        }

        /// <summary>Speed for the robots' looping `shooting` clip (0.2 s) so one loop lasts one firing cycle (at most 1x).</summary>
        public static float ShootClipRate(string type) => ShootClipRate(type, 0.2f);

        /// <summary>Same for a `shooting` clip of `clipSeconds` (Robot/shooting.anim 0.2 s; the BS-01 Humanoid clip from
        /// LEGACY_Robot_Clips.fbx is 5 frames): one loop per firing cycle, never faster than authored.</summary>
        public static float ShootClipRate(string type, float clipSeconds)
        {
            double p = MeanPeriod(KindOf(type));
            return p > 0 && clipSeconds > 0f ? (float)System.Math.Min(1.0, clipSeconds / p) : 1f;
        }

        public readonly Kind kind;
        readonly System.Random rng;
        int action;
        double next = double.NegativeInfinity;

        public ShotAnimationClock(Kind kind, int seed) { this.kind = kind; rng = new System.Random(seed); }

        /// <summary>1.4 laser_beam_speed: true while a laser's clock is in the charge step (fire sprite n01, 0.05-0.08 s), the step just
        /// before the fire frame. Read only: the clock's steps and shots are as before.</summary>
        public bool Charging => kind == Kind.Laser && action == 1;
        /// <summary>1.4 laser_beam_speed: the sim time of the clock's next step (in the charge step: the release).</summary>
        public double NextStep => next;

        /// <summary>A new attack: the fire sprite starts over (the first frame has index zero).</summary>
        public void Reset(double now) { action = 0; next = now; }

        /// <summary>Steps the clock up to sim time `now` and returns how many visible shots fell due (normally 0 or 1).
        /// Steps are scheduled from the previous step time, so the result does not depend on the frame rate.</summary>
        public int Advance(double now)
        {
            if (kind == Kind.PerRoll) return 0;
            if (double.IsNegativeInfinity(next)) next = now;
            int shots = 0, guard = 0;
            while (now >= next && guard++ < 64)
            {
                bool fire; double dt;
                switch (kind)
                {
                    case Kind.Rifle:
                    case Kind.Sniper:
                        if (++action >= 5) action = 3;
                        dt = action >= 3 ? (kind == Kind.Rifle ? 0.40 + R() * 0.2 * 0.01 : 0.30 + R() * 0.18 * 0.01) : 0.02;
                        fire = action == 4;
                        break;
                    case Kind.Toggle:
                        action = 1 - action;
                        dt = 0.07 + R() * 0.03 * 0.01;
                        fire = action == 1;
                        break;
                    default:                                                          // Pyro, Laser: 0 -> 1 -> 2 (fire) -> 0
                        action = (action + 1) % 3;
                        dt = action == 0 ? (kind == Kind.Pyro ? 0.07 + R() * 0.03 * 0.01 : 0.30 + R() * 0.2 * 0.01) : 0.05 + R() * 0.03 * 0.01;
                        fire = action == 2;
                        break;
                }
                next += dt;
                if (fire) shots++;
            }
            return shots;
        }

        int R() => rng.Next(100);
    }
}
