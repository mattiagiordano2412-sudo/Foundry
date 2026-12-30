#!/usr/bin/env python3
"""Run portable R11 regressions on an isolated, hash-verified overlay tree.

No original game, external assets, signed secrets or Apple device is required.
These are host-side unit/geometry tests, not playable-game certification.
"""
import argparse
import json
import io
import tarfile
import os
import platform
from pathlib import Path
import shlex
import shutil
import subprocess
import tempfile

SOURCE = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--report", type=Path, help="Optional JSON result destination")
parser.add_argument("--upstream-source", type=Path, help="Local Git repository containing the pinned public GPL source commit; enables generated-runtime tests")
parser.add_argument("--skip-network", action="store_true", help="Explicitly skip UDP loopback if environment disallows sockets")
args = parser.parse_args()
results = []
with tempfile.TemporaryDirectory(prefix="usm-r11-qa-") as work:
    root = Path(work) / "source"
    root.mkdir()
    for folder in ("port-app", "port-input", "port-runtime", "perf", "r11-overrides", "simulator-smoke", "experiments"):
        shutil.copytree(SOURCE / folder, root / folder, ignore=shutil.ignore_patterns("out", "lua-source", "__pycache__", "core", "core.*"))
    if args.upstream_source:
        # Only the exact public compatibility-source tree is materialized;
        # never read a game executable, original game files, or signing materials.
        pinned = "6a400c34d961136130b5cdc5237336f87fc0f2f5"
        upstream = args.upstream_source.resolve()
        blob = subprocess.check_output(["git", "-C", str(upstream), "archive", pinned, "src/android", "src/recomp", "LICENSE"], timeout=180)
        target = root / "upstream"
        target.mkdir()
        with tarfile.open(fileobj=io.BytesIO(blob)) as archive:
            archive.extractall(target, filter="data")
        subprocess.run(["python3", "port-runtime/integration/adapt.py"], cwd=root, check=True, timeout=120)
        duo = root / "simulator-smoke/online-prep/duo-integration"
        dual = dict(os.environ, USM_DUO_BASE=str(root / "ios-runtime-draft"), USM_DUO_APP=str(root / "port-app/USMApp.m"))
        for script in ("wire.py", "draw.py", "apple_customize.py"):
            subprocess.run(["python3", script], cwd=duo, env=dual, check=True, timeout=60)
        subprocess.run(["python3", "integrate_web_hook.py", "hud.c", "hud-r9.c"], cwd=duo, check=True, timeout=60)
        (duo / "hud-r9.c").replace(duo / "hud.c")
        subprocess.run(["python3", "integrate_objective_ui.py", "."], cwd=duo, check=True, timeout=60)
    for phase in ("pre", "post"):
        subprocess.run(["python3", "r11-overrides/apply.py", phase], cwd=root, check=True, timeout=60)
    out = Path(work) / "bin"
    out.mkdir()
    compiler = shlex.split(os.environ.get("CC", "cc"))
    identity = subprocess.run([*compiler, "--version"], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, check=True).stdout.splitlines()[0]
    print("Compiler:", identity, flush=True)
    warning_flags = ["-Wall", "-Wextra", "-Werror"]
    # GCC treats legacy condensed one-line statements as misleading indentation.
    # Keep the diagnostic visible but do not mistake it for a runtime regression.
    if "clang" not in identity.lower():
        warning_flags.append("-Wno-error=misleading-indentation")

    def record(name, tool, cmd, inputs=(), env=None):
        compiled = subprocess.run(cmd, cwd=root, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=60)
        if compiled.returncode:
            result = {"test": name, "status": "failed", "phase": tool, "returncode": compiled.returncode, "output": compiled.stdout}
        elif tool == "compile":
            run = subprocess.run([str(out / name), *inputs], cwd=root, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=60)
            result = {"test": name, "status": "passed" if run.returncode == 0 else "failed", "phase": "run", "returncode": run.returncode, "output": run.stdout, "compiler_warnings": compiled.stdout}
        else:
            result = {"test": name, "status": "passed", "phase": tool, "returncode": 0, "output": compiled.stdout}
        results.append(result)
        print(f"{result['status'].upper()} {name}", flush=True)
        if result["output"]:
            print(result["output"].strip(), flush=True)
        if result.get("compiler_warnings") and result["status"] == "failed":
            print(result["compiler_warnings"], flush=True)

    def cc(name, sources, inputs=()):
        record(name, "compile", [*compiler, "-std=c11", "-D_POSIX_C_SOURCE=200809L", *warning_flags, "-Iport-input", "-Iport-runtime/integration", "-pthread", *map(str,sources), "-lm", "-o", str(out / name)], inputs)

    for f in sorted((root / "port-input/tests").glob("*.c")):
        cc(f.stem, [f.relative_to(root), "port-input/pad.c"])
    cc("frame_metrics", ["perf/frame_metrics.c", "perf/tests/frame_metrics_test.c"])
    cc("visual_preset", ["port-runtime/mods/mod_preset.c", "port-runtime/mods/test_mod_preset.c"])
    cc("crowd_policy", ["port-runtime/integration/test_crowd.c"])
    for name in ("quality", "sky", "panel_scope", "r9_contextual", "uniform_epoch", "native_ui_resolution"):
        cc(name, [f"simulator-smoke/test_{name}.c"])
    with tempfile.TemporaryDirectory(dir=work) as sandbox:
        for name in ("mode_vars", "session", "paths"):
            cc(name, [f"simulator-smoke/test_{name}.c", "port-runtime/integration/freeroam_session_mode.c", "port-runtime/integration/session_paths.c", "port-runtime/integration/mode_vars.c"], [sandbox] if name == "paths" else [])
    cc("free_profile_auto", ["simulator-smoke/test_free_profile_auto.c", "port-runtime/integration/free_profile_auto.c"])
    cc("zip_combo", ["simulator-smoke/test_zip_combo.c", "port-input/pad.c"])
    # The R11 overlay contains exact generated renderer/options sources, so these
    # regression fixtures can exercise actual code snippets without upstream files.
    pyenv = dict(os.environ, USM_GENERATED_RUNTIME=str(root / "ios-runtime-draft"),
                 PYTHONPATH=str(root / "port-runtime/integration"))
    for name in ("test_combat_state_cache", "test_combat_wire", "test_hd_sign_budget",
                 "test_mini_exact", "test_preserve_mips", "test_r8_mobile_geometry",
                 "test_mobile_graphics"):
        record(name, "python", ["python3", f"simulator-smoke/{name}.py"], env=pyenv)
    if args.upstream_source:
        for name in ("r5_regression", "r6_regression", "test_press_start", "test_progression",
                     "test_save_path_language", "test_audio_stream_perf", "test_fs_stream_perf"):
            record(name, "python", ["python3", f"simulator-smoke/{name}.py"], env=pyenv)
    if args.upstream_source and platform.system()=="Linux":
        record("signed_update_and_path_guards", "shell", ["bash", "simulator-smoke/update-native/verify_signed_update.sh", str(root)])
    # Native release flags explicitly disable math. Real legacy records must
    # still work, mixed math must fail atomically without private descriptors.
    record("math_disabled_link", "compile", [*compiler, "-std=c11", *warning_flags,
           "-DUSM_CORE_MATH_ENABLE=0", "-Iport-runtime/integration/r9-update",
           "simulator-smoke/core-fixtures/math_disabled_link_test.c",
           "port-runtime/integration/r9-update/core_aggregate.c",
           "port-runtime/integration/r9-update/dispatch_vm.c", "-o", str(out / "math_disabled_link")])
    record("wardrobe_guard_prototype", "compile", [*compiler, "-std=c11", *warning_flags, "-pedantic",
           "experiments/wardrobe/test_wardrobe_contract.c", "-o", str(out / "wardrobe_guard_prototype")])
    record("three_player_ui_projection", "shell", ["bash", "experiments/three_ui/verify-three-ui.sh"])
    if args.skip_network:
        results.extend({"test":name, "status":"skipped", "reason":"explicit --skip-network"} for name in ("native_wire","uso3_transport_prototype","coop4_source_integration"))
    else:
        record("native_wire", "shell", ["bash", "simulator-smoke/online-prep/native-wire/verify-native-wire.sh"])
        record("uso3_transport_prototype", "shell", ["bash", "experiments/uso3/verify-uso3.sh"])
        record("coop4_source_integration", "shell", ["bash", "experiments/coop4/verify-coop4.sh"])

passed = sum(r["status"] == "passed" for r in results)
failed = sum(r["status"] == "failed" for r in results)
skipped = sum(r["status"] == "skipped" for r in results)
report = {"generated_runtime": bool(args.upstream_source), "scope": "R11 effective public sources and synthetic host tests; no legitimate game assets, native device execution or Internet gameplay", "passed": passed, "failed": failed, "skipped": skipped, "results": results}
if args.report:
    args.report.write_text(json.dumps(report, indent=2) + "\n")
print(f"R11 HOST QA: {passed} passed, {failed} failed, {skipped} skipped")
raise SystemExit(1 if failed else 0)
