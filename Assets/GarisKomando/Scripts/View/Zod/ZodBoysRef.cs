// Commander Zod v3 (zod_briefings_v3): Resources/GarisKomando/Zod/ZodBoys.asset points at the BS-01 grunt prefab, so the
// two red soldiers Zod talks to also stand in his HQ where no ZGame hands out Z_bs01_grunt (the main menu greeting).
using UnityEngine;

namespace GarisKomando
{
    public sealed class ZodBoysRef : ScriptableObject
    {
        public const string ResPath = "GarisKomando/Zod/ZodBoys";
        [Tooltip("Assets/GarisKomando/Prefabs/Z_bs01_grunt.prefab (the same prefab ZGame spawns)")] public GameObject grunt;
    }
}
