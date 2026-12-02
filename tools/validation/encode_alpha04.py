"""Encode a matched Godot capture and a half-speed replay with FFmpeg."""

import argparse
import subprocess
from pathlib import Path


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("before", type=Path)
    parser.add_argument("after", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--fps", type=float, default=20, help="Physics rate divided by capture stride")
    parser.add_argument("--versions", nargs=2, default=("0.3", "0.4"), metavar=("BEFORE", "AFTER"))
    args = parser.parse_args()
    if any(not version or any(char not in "0123456789." for char in version) for version in args.versions):
        parser.error("Version labels must contain only digits and periods")
    for folder in (args.before, args.after):
        if not (folder / "frame-00000.jpg").is_file():
            parser.error(f"No frame sequence at {folder}")
    args.output.parent.mkdir(parents=True, exist_ok=True)
    label = "fontfile=/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf:fontsize=16:fontcolor=white"
    filters = (
        f"[0:v]setsar=1,drawtext={label}:text='PRIMA  /  ALPHA {args.versions[0]}':x=16:y=12[a];"
        f"[1:v]setsar=1,drawtext={label}:text='DOPO  /  ALPHA {args.versions[1]}':x=16:y=12[b];"
        "[a][b]hstack=shortest=1,pad=iw:ih+30:0:30:color=0x15202a,split=2[real][slow];"
        f"[real]drawtext={label}:text='VELOCITA NORMALE':x=(w-tw)/2:y=7,fps=30,setsar=1[r];"
        f"[slow]setpts=2*PTS,drawtext={label}:text='REPLAY A META VELOCITA':x=(w-tw)/2:y=7,fps=30,setsar=1[s];"
        "[r][s]concat=n=2:v=1:a=0,format=yuv420p[out]"
    )
    command = ["ffmpeg", "-y", "-v", "error", "-filter_complex_threads", "2"]
    for folder in (args.before, args.after):
        command.extend(("-framerate", str(args.fps), "-i", str(folder / "frame-%05d.jpg")))
    command.extend(("-filter_complex", filters, "-map", "[out]", "-c:v", "libx264", "-crf", "21",
                    "-threads", "2", "-movflags", "+faststart", str(args.output)))
    subprocess.run(command, check=True)


if __name__ == "__main__":
    main()
