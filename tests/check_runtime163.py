"""Run Duke's real welcome and the module handoff against the unchanged 163 PCK."""
import argparse
import hashlib
import os
from pathlib import Path
import subprocess
import tempfile

RUNTIME_SHA = "11a179fdc78e5d274ffeb5ec5a0c316a4d5277e10330a9f08a0d0bd1daef3262"
ROOT = Path(__file__).resolve().parents[1]
END = "\n quit(failures)\n"
PROBE = """
func check_module_handoff() -> void:
 var module_script := GDScript.new()
 module_script.source_code = FileAccess.get_file_as_string(OS.get_environment("DUKE_MODULE_SOURCE"))
 var status := module_script.reload()
 expect(status == OK,"Duke mission module loads alongside the exact runtime")
 if status != OK:
  return
 var handoff = module_script.new()
 var journal := {}
 handoff.bind(null,func(next: Dictionary) -> bool:
  journal.merge(next,true)
  return true)
 var saved: Dictionary = progress.read_chapter()
 var origin: Vector3 = chapter.bases[&"duke"]
 var heading: Vector3 = chapter.base_outward[&"duke"]
 var exact: bool = ProjectSettings.get_setting("application/config/version") == "0.11.5" and chapter.phase == 10 and saved.stage == 10 and saved.faction == &"duke"
 expect(exact and origin.distance_to(Vector3(33.0,3.184,171.4)) < .01 and heading.dot(Vector3.BACK) > .99,
  "Exact post-welcome stage and authored Duke doorway")
 handoff.handoff(chapter.faction,exact,false,false,not world.control.blocked)
 expect(not handoff.accept(true) and journal.is_empty(),"An input at the previous dialogue cannot start the mission")
 expect(await until(func():return chapter.caption_time <= 0.0,470),"The native welcome relinquishes its caption")
 var out: Vector3 = origin+heading*3.2
 var moved: bool = await walk(out,.38)
 expect(moved and not world.control.blocked,"Real touch movement remains free after Duke's welcome")
 handoff.handoff(chapter.faction,exact,chapter.caption_time<=0.0,true,not world.control.blocked)
 expect(handoff.is_enabled() and handoff.phase() == "available" and journal.is_empty(),
  "Handoff makes the module available without starting or saving it")
 expect(not handoff.accept(false) and handoff.accept(true) and journal.phase == "outbound",
  "Only the module's explicit at-contact action creates a new mission state")
 expect(progress.read_chapter() == saved and world.get("chapter") == chapter,
  "The module's test writer leaves native campaign state and controller intact")
"""


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("runtime", type=Path)
    parser.add_argument("kit_test", type=Path)
    options = parser.parse_args()
    with options.runtime.open("rb") as pack:
        if hashlib.file_digest(pack, "sha256").hexdigest() != RUNTIME_SHA:
            parser.error("Expected the unchanged Unhinged 0.11.5 build 163 PCK")
    kit = options.kit_test.read_text()
    if kit.count(END) != 1:
        parser.error("Pass qa-duke-after-motel.gd from the Duke kit")
    with tempfile.TemporaryDirectory(prefix="duke-163-probe-") as temp:
        sandbox = Path(temp)
        test = sandbox / "duke-final-check.gd"
        test.write_text(kit.replace(END, "\n await check_module_handoff()" + END) + PROBE)
        env = os.environ.copy()
        env["DUKE_MODULE_SOURCE"] = str(ROOT / "mission/duke_mission.gd")
        for kind in ("data", "config", "cache"):
            path = sandbox / kind
            path.mkdir()
            env[f"XDG_{kind.upper()}_HOME"] = str(path)
        subprocess.run(["godot", "--headless", "--fixed-fps", "60", "--main-pack",
                        str(options.runtime.resolve()), "--script", str(test), "--",
                        "--island-mobile", "--empty", "--duke"], cwd=sandbox, env=env, check=True)


if __name__ == "__main__":
    main()
