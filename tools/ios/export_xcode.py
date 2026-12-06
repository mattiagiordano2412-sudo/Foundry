"""Configure an isolated Godot export and generate the Xcode project."""
import argparse
import os
import plistlib
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

from consolidate_packs import consolidate
from landscape_plist import configure

ROOT = Path(__file__).resolve().parents[2]


def checked_godot(args, timeout):
    label = args[args.index("--script") + 1] if "--script" in args else (
        "iOS project export" if "--export-debug" in args else "resource import"
    )
    try:
        result = subprocess.run(args, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                text=True, timeout=timeout)
    except subprocess.TimeoutExpired as error:
        print(f"::error::Godot {label} timed out after {timeout}s", flush=True)
        raise SystemExit(1) from error
    print(result.stdout, end="", flush=True)
    # A Godot --script parse error can exit zero without running the SceneTree.
    if result.returncode or re.search(r"^\s*(?:SCRIPT ERROR:|ERROR: Failed to load script)", result.stdout, re.M):
        failure = next((line.strip() for line in result.stdout.splitlines()
                        if line.startswith(("FAIL", "SCRIPT ERROR:", "ERROR: Failed to load script"))), "")
        print(f"::error::Godot {label} failed. {failure}", flush=True)
        raise SystemExit(1)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("destination", type=Path)
    args = parser.parse_args()
    destination = args.destination.resolve()
    destination.mkdir(parents=True, exist_ok=True)
    team = os.environ.get("APPLE_TEAM_ID") or "UNSIGNED00"
    bundle = os.environ.get("IOS_BUNDLE_ID") or "org.sandbox.alpha01"
    if not re.fullmatch(r"[A-Z0-9]{10}", team):
        parser.error("APPLE_TEAM_ID must contain 10 uppercase letters or digits")
    if not re.fullmatch(r"[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+", bundle):
        parser.error("IOS_BUNDLE_ID must be a bundle identifier")
    with tempfile.TemporaryDirectory(prefix="alpha-ios-source-") as work:
        source = Path(work)
        for directory in ("assets", "scenes", "scripts"):
            shutil.copytree(ROOT / directory, source / directory)
        shutil.copy2(ROOT / "project.godot", source)
        consolidate(source)
        presets = (ROOT / "export_presets.cfg").read_text()
        start = presets.index('[preset.1]')
        end = presets.index('[preset.2]')
        preset = presets[start:end].replace("[preset.1", "[preset.0")
        preset = re.sub(r'^application/app_store_team_id=.*$', f'application/app_store_team_id="{team}"', preset, flags=re.M)
        preset = re.sub(r'^application/bundle_identifier=.*$', f'application/bundle_identifier="{bundle}"', preset, flags=re.M)
        preset += "application/export_project_only=true\n"
        (source / "export_presets.cfg").write_text(preset)
        checked_godot(["godot", "--headless", "--editor", "--path", work, "--import"], timeout=300)
        (source / "tests").mkdir()
        for test in ("wave_mode_test.gd", "locomotion_target_test.gd", "drivable_fleet_test.gd", "unhinged_map_test.gd", "vehicle_downhill_test.gd", "driving_replay.gd", "fleet_paint_variants_test.gd", "prologue_test.gd",
                     "biped_footwork_test.gd", "combo_rotation_test.gd", "combat_contact_audio_test.gd", "sprint_jump_test.gd", "slope_foot_contact_test.gd",
                     "combat_voice_priority_test.gd", "connector_sites_test.gd",
                     "minimap_cache_test.gd", "combat_overhaul_test.gd", "camera_wall_recovery_test.gd", "input_suspend_test.gd", "hit_sweep_regression_test.gd", "sandbox_respawn_touch_test.gd", "defeat_lockout_test.gd", "pursuit_road_index_test.gd", "road_surface_index_test.gd"):
            shutil.copy2(ROOT / "tests" / test, source / "tests" / test)
            checked_godot(["godot", "--headless", "--path", work, "--fixed-fps", "60",
                           "--script", f"tests/{test}", "--", "--empty"], timeout=120)
        # These tests deliberately use the live population and full world.
        for test in ("city_architecture_test.gd", "hood_street_identity_test.gd",
                     "population_spatial_test.gd", "surface_dressing_test.gd", "landscape_swap_test.gd",
                     "facade_fit_test.gd", "island_weather_test.gd"):
            shutil.copy2(ROOT / "tests" / test, source / "tests" / test)
            options = ["--facade-audit"] if test == "facade_fit_test.gd" else []
            checked_godot(["godot", "--headless", "--path", work, "--fixed-fps", "60",
                           "--script", f"tests/{test}", "--", "--island-mobile", *options], timeout=180)
        checked_godot(["godot", "--headless", "--path", work, "--export-debug", "iOS",
                       str(destination / "AlphaSandbox.ipa")], timeout=300)
    # Export templates have historically set a single orientation for each
    # device class. Normalize this before Xcode signs the application.
    candidates = sorted(destination.glob("**/*.plist"))
    candidate = destination / "AlphaSandbox" / "Info.plist"
    if candidate.is_file():
        candidates.append(candidate)
    edited = 0
    for info in set(candidates):
        raw = info.read_bytes()
        metadata = plistlib.loads(raw)
        if "UISupportedInterfaceOrientations" not in metadata or "CFBundlePackageType" not in metadata:
            continue
        configure(metadata)
        fmt = plistlib.FMT_BINARY if raw.startswith(b"bplist") else plistlib.FMT_XML
        info.write_bytes(plistlib.dumps(metadata, fmt=fmt, sort_keys=False))
        edited += 1
    if not edited:
        raise SystemExit("No iOS app Info.plist found for landscape verification")
    project = destination / "AlphaSandbox.xcodeproj" / "project.pbxproj"
    pack = destination / "AlphaSandbox.pck"
    if not project.is_file() or not pack.is_file() or pack.stat().st_size == 0:
        raise SystemExit("Godot did not generate the Xcode project and game data")
    print(f"iOS Godot pack: {pack.stat().st_size} bytes", flush=True)


if __name__ == "__main__":
    main()
