"""Generate Flutter-owned platform wrappers without replacing application sources."""
from pathlib import Path
import argparse
import shutil
import subprocess
import tempfile
import re
import json

root = Path(__file__).resolve().parents[1]
app = root / "app"
parser = argparse.ArgumentParser()
parser.add_argument("platforms", nargs="+", choices=["android", "web", "windows", "ios"])
args = parser.parse_args()
with tempfile.TemporaryDirectory() as scratch:
    generated = Path(scratch) / "evolyra_life"
    flutter = shutil.which("flutter")
    if not flutter:
        raise SystemExit("Flutter SDK not available on PATH")
    subprocess.run([flutter, "create", "--no-pub", "--empty",
                    "--org", "com.shreejitechventures", "--project-name", "evolyra_life",
                    "--platforms", ",".join(args.platforms), str(generated)], check=True)
    for target in args.platforms:
        destination = app / target
        if not destination.exists():
            shutil.copytree(generated / target, destination)
    # Flutter tooling also uses the project's generated metadata.
    if not (app / ".metadata").exists() and (generated / ".metadata").exists():
        shutil.copy2(generated / ".metadata", app / ".metadata")
    android = app / "android" / "app" / "src" / "main" / "AndroidManifest.xml"
    if android.exists():
        text = android.read_text(encoding="utf-8")
        android.write_text(text.replace('android:label="evolyra_life"', 'android:label="Evolyra Life"'), encoding="utf-8")
    web = app / "web"
    if web.exists():
        index = web / "index.html"
        text = index.read_text(encoding="utf-8")
        text = re.sub(r"<title>.*?</title>", "<title>Evolyra Life</title>", text)
        index.write_text(text.replace("evolyra_life", "Evolyra Life"), encoding="utf-8")
        manifest = web / "manifest.json"
        data = json.loads(manifest.read_text(encoding="utf-8"))
        data.update(name="Evolyra Life", short_name="Evolyra", description="Plan. Progress. Evolve.", theme_color="#123D32", background_color="#F7F7EF")
        manifest.write_text(json.dumps(data, indent=2), encoding="utf-8")
    win = app / "windows" / "runner" / "main.cpp"
    if win.exists():
        win.write_text(win.read_text(encoding="utf-8").replace('L"evolyra_life"', 'L"Evolyra Life"'), encoding="utf-8")
