using System.IO;
using UnityEngine;

namespace GarisKomando.EditorTools
{
    /// <summary>Repository-relative paths (no machine-specific paths in code).
    /// </summary>
    public static class GarisKomandoPaths
    {
        public static string RepoRoot => Path.GetFullPath(Path.Combine(Application.dataPath, "..", "..", "..", ".."));
        public static string ReviewRoot => Path.GetFullPath(Path.Combine(Application.dataPath, "..", "Captures", "Review"));
        public static string Records { get { var p = Path.Combine(RepoRoot, "work", "records"); Directory.CreateDirectory(p); return p; } }
    }
}
