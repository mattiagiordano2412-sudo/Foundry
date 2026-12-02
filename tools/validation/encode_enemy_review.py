"""Encode native Godot capture sequences into labelled Alpha 0.3 clips."""
import argparse
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory

CUTS = {
    "brawler": ("Brawler · avvicinamento e combo", ("brawler",)),
    "gunner": ("Gunner · mira, rinculo e ricarica", ("gunner","gunner-side")),
    "brute": ("Brute · appoggio pesante e colpo ampio", ("brute",)),
    "runner": ("Runner · pressione in movimento", ("runner",)),
    "gruppi-misti": ("Dieci NPC · archetipi misti", ("mixed",)),
    "due-fazioni": ("Venti NPC · scontro autonomo", ("factions",)),
    "interazioni-fisiche": ("Interazioni nello scontro", ("tribune",)),
    "spalla": ("Spalla · reazione localizzata e mano opposta", ("shoulder",)),
    "barcollamento": ("Gamba · cambio di appoggio", ("leg-stumble",)),
    "accasciamento": ("Accasciamento animato", ("collapse",)),
    "ragdoll-rialzata": ("Ragdoll e rialzata dalla posa fisica", ("ragdoll-get-up",)),
    "fuga": ("Coward · paura e fuga", ("flee",)),
    "resa": ("Coward · resa", ("surrender",)),
    "sprint-quadrupede": ("Sprint a quattro appoggi", ("quadruped","quadruped-side")),
}

def sequence(label, roots):
    for root in roots:
        folder=root/label
        if (folder/"frame-00000.jpg").is_file():
            return folder/"frame-%05d.jpg"
    raise FileNotFoundError(label)

def encode(out, roots):
    out.mkdir(parents=True,exist_ok=True)
    font="/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
    with TemporaryDirectory() as scratch:
        directory=Path(scratch)
        for key,(title,clips) in CUTS.items():
            ordered=[(name,1) for name in clips]
            ordered.append((clips[-1],2))
            files=[]
            for index,(clip,speed) in enumerate(ordered):
                text=directory/"title.txt"
                text.write_text(f"{title}  ·  {'1×' if speed==1 else '0,5×'}")
                target=directory/f"{index}.mp4"
                effect=(f"scale=800:450:flags=lanczos,setsar=1,setpts={speed}*PTS,fps=30,"
                        f"drawbox=x=0:y=415:w=800:h=35:color=0x152331@0.91:t=fill,"
                        f"drawtext=fontfile={font}:textfile={text}:x=13:y=426:fontsize=16:fontcolor=0xf1f5f8")
                subprocess.run(["ffmpeg","-v","error","-y","-filter_threads","2","-framerate","30","-i",
                                str(sequence(clip,roots)),"-vf",effect,"-an","-threads","2","-c:v","libx264",
                                "-preset","veryfast","-crf","20","-pix_fmt","yuv420p",str(target)],check=True)
                files.append(target)
            manifest=directory/"join.txt"
            manifest.write_text("".join(f"file '{item}'\n" for item in files))
            subprocess.run(["ffmpeg","-v","error","-y","-f","concat","-safe","0","-i",str(manifest),
                            "-c","copy","-movflags","+faststart",str(out/f"{key}.mp4")],check=True)
            print(key)

if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("out",type=Path)
    parser.add_argument("roots",nargs="+",type=Path)
    args=parser.parse_args()
    encode(args.out,args.roots)
