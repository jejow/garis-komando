"""Run the EAS checks and build a Universal Mac player without migrating the checkout."""
from argparse import ArgumentParser
from datetime import datetime
from pathlib import Path
from tempfile import TemporaryDirectory
import os
import plistlib
import re
import stat
import subprocess

ROOT = Path(__file__).resolve().parents[1]
HUB = Path("/Applications/Unity/Hub/Editor")
METHOD = "GarisKomando.EditorTools.GarisKomandoMacExperimentalBuild.BuildVerifiedMac"


def adapt_unity_66(project):
    """Apply 6.6 API changes exclusively to the disposable build copy."""
    for path in (project / "Assets/GarisKomando/Scripts").rglob("*.cs"):
        source = path.read_bytes().decode("utf-8")
        # Mesh cooking needs the full EntityId, including the CraterField worker job.
        text = re.sub(r"(Physics\.BakeMesh\([\w.]+|ch\.pending\.)GetInstanceID\(\)",
                      r"\1GetEntityId()", source)
        if path.name == "CraterField.cs":
            text = text.replace("public int id; public MeshColliderCookingOptions",
                                "public EntityId id; public MeshColliderCookingOptions")
        # The remaining consumers use int keys for local caches, effects and sound tags.
        text = text.replace("GetInstanceID()", "GetEntityId().GetHashCode()")
        text = re.sub(r"GetActiveScene\(\)\.handle(?!\.)", "GetActiveScene().handle.GetHashCode()", text)
        if "UnityStats.batches" in text:
            text = "".join(
                line.replace("UnityStats.batches", "UnityStats.drawCalls").replace(" batches", " draw calls")
                if "UnityStats.batches" in line else line
                for line in text.splitlines(keepends=True)
            )
        if source != text:
            path.write_bytes(text.encode("utf-8"))


def build_editor(app, temp):
    """Some Mac editors ship the Burst linker without its execute bit."""
    linker = Path("Contents/Resources/Burst/Client/bcl/hostmac/llvm-lipo")
    if not (app / linker).is_file() or os.access(app / linker, os.X_OK):
        return app
    # Never change the Unity installation. Keep its platform modules next to the clone.
    subprocess.run(["codesign", "--verify", "--strict", app / linker], check=True)
    clone = temp / "Editor/Unity.app"
    clone.parent.mkdir()
    subprocess.run(["cp", "-cR", app, clone], check=True)
    (clone.parent / "PlaybackEngines").symlink_to(app.parent / "PlaybackEngines", target_is_directory=True)
    tool = clone / linker
    tool.chmod(tool.stat().st_mode | stat.S_IXUSR)
    subprocess.run([tool, "-archs", tool], check=True)
    return clone


def main():
    version = (ROOT / "ProjectSettings/ProjectVersion.txt").read_text().splitlines()[0].split()[-1]
    preferred = HUB / version / "Unity.app"
    fallback = HUB / "6000.6.0f1/Unity.app"
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("--editor", type=Path, help="Path to Unity.app",
                        default=preferred if preferred.is_dir() else fallback)
    app = parser.parse_args().editor.expanduser().resolve()
    if not (app / "Contents/MacOS/Unity").is_file():
        parser.error(f"No Unity editor found at {app}. Specify --editor /path/to/Unity.app")
    with (app / "Contents/Info.plist").open("rb") as info:
        installed = plistlib.load(info)["CFBundleVersion"]
    if installed != version and not installed.startswith("6000.6."):
        parser.error(f"Use the project editor {version} or Unity 6000.6.x. Found {installed}.")

    builds = ROOT / "Builds"
    builds.mkdir(exist_ok=True)
    output = builds / datetime.now().strftime("macOS-%Y%m%d-%H%M%S")
    output.mkdir()
    log = output / "build.log"
    print(f"Unity {installed} | {log}", flush=True)
    with TemporaryDirectory(prefix=".mac-", dir=builds) as temp:
        binary = build_editor(app, Path(temp)) / "Contents/MacOS/Unity"
        project = Path(temp) / "GarisKomando"
        project.mkdir()
        subprocess.run(["cp", "-cR", ROOT / "Assets", ROOT / "Packages",
                        ROOT / "ProjectSettings", project], check=True)
        if installed.startswith("6000.6."):
            adapt_unity_66(project)
        subprocess.run([binary, "-batchmode", "-quit", "-projectPath", project,
                        "-buildTarget", "StandaloneOSX", "-accept-apiupdate", "-job-worker-count", "5",
                        "-executeMethod", METHOD, "-logFile", log], check=True)
        release = project / "Builds/release"
        player, = release.glob("*/GarisKomando.app")
        subprocess.run(["codesign", "--verify", "--deep", "--strict", player], check=True)
        player.rename(output / player.name)
        for info in release.glob("*_BUILD_INFO.txt"):
            info.rename(output / info.name)
    print(output / "GarisKomando.app")


if __name__ == "__main__":
    main()
