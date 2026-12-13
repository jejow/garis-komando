using UnityEditor;
using UnityEngine;

namespace GarisKomando.EditorTools
{
    /// <summary>Editor switch for the difficulty (PlayerPrefs "oz_difficulty"), same values as the menu: Easy / Medium / Hard.</summary>
    public static class GarisKomandoDifficultyMenu
    {
        const string E = "GarisKomando/Difficulty/Easy", M = "GarisKomando/Difficulty/Medium", H = "GarisKomando/Difficulty/Hard (exactly Z)", X = "GarisKomando/Difficulty/Mayhem (Hard + fog of war)";   // 1.4 MAYHEM

        static void Set(GameDifficulty d) { GarisKomandoDifficulty.Choice = d; Debug.Log($"GarisKomando difficulty: {GarisKomandoDifficulty.Label(d)} ({GarisKomandoDifficulty.Hint(d)})"); }
        [MenuItem(E)] static void SetEasy() => Set(GameDifficulty.Easy);
        [MenuItem(M)] static void SetMedium() => Set(GameDifficulty.Medium);
        [MenuItem(H)] static void SetHard() => Set(GameDifficulty.Hard);
        [MenuItem(X)] static void SetMayhem() => Set(GameDifficulty.Mayhem);
        [MenuItem(E, true)] static bool CheckEasy() { Menu.SetChecked(E, GarisKomandoDifficulty.Level == GameDifficulty.Easy); return true; }
        [MenuItem(M, true)] static bool CheckMedium() { Menu.SetChecked(M, GarisKomandoDifficulty.Level == GameDifficulty.Medium); return true; }
        [MenuItem(H, true)] static bool CheckHard() { Menu.SetChecked(H, GarisKomandoDifficulty.Choice == GameDifficulty.Hard); return true; }
        [MenuItem(X, true)] static bool CheckMayhem() { Menu.SetChecked(X, GarisKomandoDifficulty.Choice == GameDifficulty.Mayhem); return true; }
    }
}
