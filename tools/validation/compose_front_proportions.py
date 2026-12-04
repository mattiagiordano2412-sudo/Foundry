"""Compose equally registered Godot captures against the original concept sheet."""

import argparse
import csv
import json
import struct
from math import asin, cos, hypot, sin
from pathlib import Path

from PIL import Image, ImageDraw

from compose_vehicle_review import NAMES, ROOT, font


def dimensions(points):
    hood = (points["hood_x"], points["hood_y"])
    glass = (points["windshield_base_x"], points["windshield_base_y"])
    lamp = (points["near_lamp_right"] - points["near_lamp_left"],
            points["near_lamp_bottom"] - points["near_lamp_top"])
    return (points["chin_y"] - hood[1], round(hypot(hood[0]-glass[0], hood[1]-glass[1])), *lamp)


def measure_edge(project, vehicle, track, points):
    glb = (project/"assets/vehicles"/(vehicle+".glb")).read_bytes()
    json_size = struct.unpack_from("<I",glb,12)[0]
    scene = json.loads(glb[20:20+json_size])
    binary = memoryview(glb)[28+json_size:]
    nodes = {node["name"]:node for node in scene["nodes"]}
    axle = nodes[vehicle+"_WheelFR"]["translation"][2]
    width = track["size"][0]
    radius = track["radius"]
    along = (points["rear_wheel_x"]-points["front_wheel_x"])/track["wheelbase"]
    scale = max(points["front_tire_height"]/(2*radius),along/.80)
    yaw = asin(along/scale)
    hub_x = width*.5+.032-track.get("front_wheel_inset",0)
    body = scene["meshes"][nodes[vehicle+"_Body"]["mesh"]]
    ignored = {"Chassis iron","Pressed dark seam","Warm brushed exhaust alloy",
               "Window seals","Deep recess","Dusty dark underbody"}
    left = float("inf")
    for primitive in body["primitives"]:
        material = scene["materials"][primitive["material"]]["name"]
        if material in ignored:
            continue
        position = scene["accessors"][primitive["attributes"]["POSITION"]]
        view = scene["bufferViews"][position["bufferView"]]
        first = view.get("byteOffset",0)+position.get("byteOffset",0)
        stride = view.get("byteStride",12)
        for index in range(position["count"]):
            x,height,z = struct.unpack_from("<fff",binary,first+index*stride)
            if z>axle+.04 and height>radius*.69:
                screen_x = points["front_wheel_x"]+scale*((x-hub_x)*cos(yaw)-(z-axle)*sin(yaw))
                left = min(left,screen_x)
    return round(left)


def compare_extent(baseline, marks, output):
    old_track,new_track = [
        json.loads((base/"assets/vehicles/geometry.gd").read_text().partition("const SIZES := ")[2])
        for base in (baseline,ROOT)
    ]
    with (output/"ingombro-frontale-proiettato.csv").open("w",newline="",encoding="utf-8") as file:
        writer = csv.writer(file,lineterminator="\n")
        writer.writerow(("modello","bordo reference (px)","prima (px)","dopo (px)",
                         "scarto prima (px)","scarto dopo (px)"))
        for index,(vehicle,points) in enumerate(marks.items()):
            ref = points["far_front_edge_x"]
            old = measure_edge(baseline,vehicle,old_track[vehicle],points)
            new = measure_edge(ROOT,vehicle,new_track[vehicle],points)
            writer.writerow((NAMES[index],ref,old,new,abs(old-ref),abs(new-ref)))


def board(before, after, out, baseline):
    source = Image.open(ROOT/"docs/previews/vehicles/reference-auto.png").convert("RGB")
    landmarks = json.loads((Path(__file__).parent/"reference_front_landmarks.json").read_text())
    out.mkdir(parents=True, exist_ok=True)
    crop = (0,32,410,323)
    height = crop[3]-crop[1]
    row_height = height+9
    margin = 194
    gap = 7
    width = margin+3*(410+gap)
    if baseline:
        compare_extent(baseline,landmarks,out)
    csv_path = out/"punti-reference.csv"
    with csv_path.open("w",newline="",encoding="utf-8") as file:
        writer = csv.writer(file,lineterminator="\n")
        writer.writerow(("modello","altezza frontale (px)","cofano proiettato (px)",
                         "larghezza ottica vicina (px)","altezza ottica vicina (px)"))
        for group in range(2):
            sheet = Image.new("RGB",(width,45+7*row_height),"#d0dbe4")
            pen = ImageDraw.Draw(sheet)
            for column,title in enumerate(("Reference a tre quarti","Prima · Godot","Dopo · Godot")):
                pen.text((margin+column*(410+gap)+5,12),title,font=font(19),fill="#203c4a")
            for column in range(7):
                i = group*7+column
                points = list(landmarks.values())[i]
                n = f"{i+1:02d}"
                top = 43+column*row_height
                front,hood,lamp_w,lamp_h = dimensions(points)
                writer.writerow((NAMES[i],front,hood,lamp_w,lamp_h))
                pen.text((10,top+14),f"{n}   {NAMES[i]}",font=font(16),fill="#193039")
                pen.text((10,top+52),f"Frontale   {front} px",font=font(15),fill="#28414c")
                pen.text((10,top+75),f"Cofano     {hood} px",font=font(15),fill="#28414c")
                pen.text((10,top+98),f"Ottica       {lamp_w} × {lamp_h} px",font=font(15),fill="#28414c")
                ref_left,ref_right = (round(source.width*v/7) for v in (column,column+1))
                ref_top = group*source.height//2
                ref = source.crop((ref_left,ref_top,ref_right,ref_top+source.height//2))
                reference_tile = Image.new("RGB",(410,362),ref.getpixel((1,45)))
                reference_tile.paste(ref.crop((2,0,ref.width-2,ref.height)),(52,0))
                frames = (reference_tile, Image.open(before/f"{n}-reference.png"),
                          Image.open(after/f"{n}-reference.png"))
                for j,img in enumerate(frames):
                    resized = img.resize((410,362),Image.Resampling.LANCZOS)
                    x = margin+j*(410+gap)
                    sheet.paste(resized.crop(crop),(x,top))
            sheet.save(out/f"proporzioni-{group+1}.jpg",quality=95,optimize=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("before",type=Path)
    parser.add_argument("after",type=Path)
    parser.add_argument("output",type=Path)
    parser.add_argument("--baseline-project",type=Path)
    args = parser.parse_args()
    board(args.before,args.after,args.output,args.baseline_project)
