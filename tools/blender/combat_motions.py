"""Combat poses for the existing cartoon rig. Targets are in metres, Blender -Y forward."""
import json
from math import sin, pi
from pathlib import Path
from mathutils import Vector

CATALOG=Path(__file__).resolve().parents[2]/"assets/combat/catalog.json"
# Anticipation, contact and follow-through. X is measured out from the striking
# shoulder, so negative values cross the centreline. Independent hand profiles
# put the fist or blade on different arcs even with the same support foot.
PATHS={
 "jab":       ((.32,-.035,.85),(.17,-.66,1.00),(.12,-.49,1.03)),
 "cross":     ((.43,.132,.87),(.105,-.69,1.02),(-.13,-.41,.94)),
 "hook":      ((.61,.045,1.03),(.13,-.51,1.14),(-.32,-.36,1.01)),
 "uppercut":  ((.37,-.03,.55),(.12,-.53,.91),(-.07,-.29,1.46)),
 "double":    ((.35,-.056,.89),(.19,-.65,1.01),(.09,-.42,.96)),
 "overhand":  ((.44,.05,1.44),(.15,-.59,1.12),(-.10,-.62,.72)),
 "heavy":     ((.49,.18,.70),(.10,-.75,1.02),(-.24,-.55,.85)),
 "charge":    ((.38,.03,.69),(.19,-.72,.99),(-.11,-.59,.78)),
 "air":       ((.36,-.01,1.24),(.22,-.57,.82),(-.05,-.51,.64)),
 "sweep":     ((.60,.14,.93),(.27,-.55,.94),(-.40,-.36,.91)),
 "diagonal":  ((.50,.025,1.48),(.18,-.56,1.03),(-.34,-.32,.56)),
 "twin":      ((.63,.045,1.19),(.20,-.61,.93),(-.075,-.45,.59)),
 "shear":     ((-.14,-.29,1.05),(.26,-.59,1.00),(.66,-.16,.94)),
 "reverse":   ((-.32,-.29,.76),(.16,-.58,.88),(.53,.04,1.18)),
 "spin":      ((.29,-.15,.88),(.61,-.23,1.02),(.54,.18,.90)),
 "rake":      ((.53,.09,1.48),(.26,-.63,1.04),(.09,-.58,.65)),
 "pounce":    ((.55,.05,.79),(.34,-.69,1.08),(-.05,-.46,.86)),
 "dive":      ((.43,.02,1.51),(.24,-.55,.89),(-.35,-.37,.54)),
 "finish":    ((.59,.10,1.13),(.15,-.60,1.01),(-.32,-.38,.72)),
}
# Weight, rotation, reach and spring per move. The four values are intentionally
# separate from contact timing so they can be tuned in the source independently.
BODY={
 "jab":(.065,29,.048,.045),"cross":(.084,54,.086,.073),"hook":(.089,76,.049,.090),
 "uppercut":(.128,39,.047,.145),"double":(.068,42,.059,.058),
 "overhand":(.123,58,.075,.105),"heavy":(.153,77,.105,.127),"charge":(.085,45,.120,.115),
 "air":(.075,32,.065,.150),"sweep":(.069,64,.068,.071),"diagonal":(.111,67,.074,.129),
 "twin":(.097,23,.086,.104),"shear":(.075,43,.053,.085),"reverse":(.083,-62,.045,.095),
 "spin":(.098,33,.022,.111),"rake":(.146,26,.101,.150),"pounce":(.116,34,.116,.153),
 "dive":(.079,69,.044,.189),"finish":(.118,72,.084,.144),
}
TOGGLES={"extend":(.46,.43,.40),"retract":(.38,.36,.35)}
SIDES=(("L",1),("R",-1))

def author_combat(clip, rotate, shift, solve, legs, curve):
    def f(t,*keys):
        return curve(t,keys)

    def guard(t, sharp, strength=1):
        # The compact fists and outward claws use different centres of gravity.
        w=sin(2*pi*t)
        p=strength
        shift("Pelvis",(.042*w+.023)*p,.019*p,(-.036-.076*p+.012*w*p))
        rotate("Pelvis",4*p,-8*p+4*w*p,-(9 if sharp else 16)*p)
        rotate("SpineLower",11*p,5*p,(11 if sharp else 14)*p)
        rotate("SpineUpper",5*p,-4*w*p,-5*p)
        rotate("Chest",(10 if sharp else 2)*p,5*w*p,(3 if sharp else 9)*p)
        rotate("Neck",-9*p,0,-3*p)
        rotate("Head",-9*p,2.5*w*p,3*p)
        legs({side:((sign*(.205+.032*p),.018+sign*.076*p,.091),0) for side,sign in SIDES})
        for side,sign in SIDES:
            wrist=(sign*(.47 if sharp else .27),-.15 if sharp else -.28,.72 if sharp else .99)
            rest=(sign*.383,-.013,.692)
            target=Vector(rest).lerp(Vector(wrist),p)
            solve("UpperArm_"+side,"Forearm_"+side,"Hand_"+side,target,
                  (sign,.13,-.43),(sign*.32,-.37,-1) if sharp else (sign*.11,-.82,-.24))

    def move(t, data):
        kind=data["style"]
        sharp=data["mode"]=="claw"
        primary=1 if data["hand"]==0 else -1
        wind, strike, tail=PATHS[kind]
        drop, yaw, lunge, spring=BODY[kind]
        impact=data["impacts"][0]
        end=data["impacts"][-1][2]
        peak=(impact[1]+impact[2])*.5
        full=(end+.065)
        ready=max(.13,impact[1]-.095)
        load=f(t,(0,.16),(ready,1),(peak,.38),(full,.58),(1,.18))
        twist=f(t,(0,-.12),(ready,-.64),(peak,.83),(full,1),(1,.19))
        settle=f(t,(0,0),(ready,-.38),(peak,1),(full,.61),(1,.10))
        chase=f(t,(0,0),(ready,0),(peak,.36),(full,1),(1,.09))
        transfer=0.0
        if len(data["impacts"])>1:
            alternate=data["impacts"][1]
            switch=(alternate[1]+alternate[2])*.5
            transfer=f(t,(0,0),(impact[2],0),(alternate[1],.58),(switch,1),(end+.12,.69),(1,.15))
            twist-=1.51*transfer
            settle=max(settle,.78*transfer)
            chase=max(chase,.89*transfer)
            load+=.21*transfer
        pose_lift=0
        if data["context"]=="air":
            pose_lift=.12
        if kind=="uppercut":
            pose_lift=-.065*load+.11*chase
        signed=primary
        # Send the forward drive through the hips first. A smaller fold at the
        # waist keeps the shoulders over the support and leaves room for the elbow.
        brace=f(t,(0,0),(ready,.58),(peak,1),(full,.82),(1,.10))
        shift("Pelvis",signed*(-.041*twist+.028*load+.024*transfer),-.023-lunge*settle,
              -.043-drop*load+pose_lift)
        rotate("Pelvis",9*settle-7*load+3.5*brace, signed*9*twist,-signed*yaw*.46*twist)
        rotate("SpineLower",10*settle+7*load,signed*5*settle,-signed*yaw*.23*twist)
        rotate("SpineUpper",4*settle, signed*8*twist,-signed*yaw*.18*twist)
        rotate("Chest",8*settle-6*load, signed*9*settle,-signed*yaw*.19*twist)
        rotate("Neck",-8*settle,signed*5*chase,signed*yaw*.13*chase)
        rotate("Head",-10*settle+10*chase,-signed*12*chase,signed*yaw*.30*chase)
        feet={}
        drive=f(t,(0,0),(ready,1),(full,1),(1,.21))
        for side,sign in SIDES:
            lead=sign!=primary
            lift=sin(pi*drive)**2*(.040 if lead else .007)
            if transfer and not lead:
                lift+=.035*sin(pi*transfer)**2
            pitch=0
            if lead:
                fore=-.16*drive
            else:
                fore=.11*drive
                pitch=-25*max(settle,0)
                lift+=.038*max(settle,0)
            if kind in ("charge","pounce"):
                fore*=1.33
                lift+=spring*sin(pi*t)**2*(.32 if lead else .65)
            if data["context"]=="air":
                fore=sign*primary*.18*(.52+settle*.65)
                lift+=.11+spring*(load if lead else chase)
                pitch=24 if lead else -29
            if kind=="spin":
                lift+=.056*(1+sign*sin(2*pi*t))*sin(pi*t)**2
                pitch=-21*sin(pi*t)**2
            feet[side]=((sign*(.20+.051*drive),.018+fore,.091+lift),pitch)
        legs(feet)
        for side,sign in SIDES:
            hand=0 if sign==1 else 1
            timing=next((x for x in data["impacts"] if x[0] in (hand,2)),None)
            if timing:
                a=(timing[1]+timing[2])*.5
                prepare=max(.13,timing[1]-.096)
                follow=min(.87,timing[2]+.105)
                rest=(.40 if sharp else .31,-.21,.86)
                if kind in ("hook","sweep","diagonal"):
                    rest=(rest[0]+.09,rest[1]+.045,rest[2]+.051)
                elif kind in ("shear","reverse"):
                    rest=(.20,-.27,.99)
                outside=wind
                if kind in ("double","finish") and hand!=data["hand"]:
                    outside=(wind[0]+.02,wind[1]+.05,wind[2]-.07)
                values=[f(t,(0,rest[i]),(prepare,outside[i]),(a,strike[i]),
                           (follow,tail[i]),(1,rest[i]+(tail[i]-rest[i])*.21)) for i in range(3)]
                if timing[0]==2 and kind!="spin" and hand!=data["hand"]:
                    # Preserve the shared impact window and recover the far
                    # wrist on a higher, slightly offset return arc.
                    echo=f(t,(0,0),(prepare,.72),(timing[1],0),(timing[2],0),(follow,1),(1,.25))
                    values[0]+=.051*echo
                    values[2]+=.073*echo
                if kind=="spin":
                    rim=f(t,(0,.12),(.25,.68),(.39,1),(.67,1),(.85,.30),(1,.14))
                    values=[.36+.245*rim,-.07-.225*rim,.88+.14*rim+sign*.044]
                rotate("Clavicle_"+side, signed*5*load+16*settle,sign*10*settle,-sign*12*twist)
                if sharp:
                    if kind in ("diagonal","rake","dive"):
                        direction=(sign*(.31-.60*chase),-.94,-.44-.32*chase)
                    elif kind=="spin":
                        direction=(sign,-.28,-.09)
                    elif kind in ("shear","reverse"):
                        direction=(sign*(.70+.14*chase),-.84,.18*settle)
                    else:
                        direction=(sign*(.35-.74*chase),-.98,-.21-.21*chase)
                else:
                    direction=(-sign*.11,-.87,.70*chase if kind=="uppercut" else -.18*chase)
                solve("UpperArm_"+side,"Forearm_"+side,"Hand_"+side,
                      (sign*values[0],values[1],values[2]),(sign,.10,-.55),direction)
            else:
                # The free arm balances the turn and catches up after the torso.
                opening=(.068 if sharp else .038)*chase
                wrist=(sign*(.31+.055*chase+opening),-.24+.085*chase-.023*load,
                       1.00-.149*chase+.028*load)
                rotate("Clavicle_"+side,-7*settle,sign*5*chase,sign*6*chase)
                solve("UpperArm_"+side,"Forearm_"+side,"Hand_"+side,wrist,(sign,.14,-.72),
                      (sign*.15,-.64,-.64))

        # The IK targets are authored in the unrotated rig frame. Rotate the
        # resolved pose as a unit so the blades actually sweep with the feet.
        if kind=="spin":
            angle=f(t,(0,0),(.16,-36),(.24,0),(.35,63),(.52,167),(.69,318),(.84,360),(1,360))
            rotate("Root",0,0,angle)

    def toggle(t, opening, context):
        moving=context=="moving"
        fight=context=="combat"
        if opening:
            grip=f(t,(0,0),(.19,1),(.41,.72),(.69,0),(1,0))
            flare=f(t,(0,0),(.27,0),(.54,1),(.73,.80),(1,.25))
            curl=f(t,(0,0),(.36,-.53),(.61,1),(.81,-.22),(1,0))
        else:
            grip=f(t,(0,.20),(.22,.91),(.45,1),(.74,.32),(1,0))
            flare=f(t,(0,.88),(.23,1),(.51,.42),(.83,0),(1,0))
            curl=f(t,(0,.08),(.20,.57),(.49,-1),(.71,-.20),(1,0))
        if not moving:
            guard(t*.23,opening,.39+.41*grip+( .12 if fight else 0))
        rotate("SpineUpper",7*grip,-6*flare,4*curl)
        rotate("Chest",9*grip-6*flare,7*flare,(-6 if fight else 3)*curl)
        rotate("Head",-10*grip-6*flare,5*curl,-3*flare)
        for side,sign in SIDES:
            offset=1.0 if side=="L" else .79
            flick=curl if side=="L" else .84*curl+.16*sin(pi*t)
            rotate("Clavicle_"+side,-6*grip,sign*9*flare,sign*7*flare)
            rotate("UpperArm_"+side,-23*grip+11*flare,sign*(8*grip+14*flare),sign*22*flare*offset)
            rotate("Forearm_"+side,-63*grip-16*flare,sign*12*flare,sign*9*grip)
            rotate("Hand_"+side,23*flick-sign*7*grip,sign*25*flick*offset,sign*8*flare)

    def transition(t, sharp, kind):
        if kind=="combat_enter":
            guard(t*.24,sharp,f(t,(0,.16),(.38,.96),(1,1)))
        elif kind=="combat_exit":
            guard(t*.27,sharp,f(t,(0,1),(.42,.64),(1,.05)))
        elif kind=="combo_recovery":
            guard(t*.40,sharp,f(t,(0,.90),(.33,.66),(.66,.93),(1,.85)))
            rotate("Chest",9*sin(pi*t),0,4*sin(pi*t))
        elif kind=="missed_attack_recovery":
            slip=f(t,(0,.40),(.26,1),(.65,.39),(1,0))
            guard(t*.38,sharp,.72+.20*sin(pi*t))
            shift("Pelvis",.048*slip,-.031*slip,-.09-.075*slip)
            rotate("SpineLower",17*slip,8*slip,-16*slip)
            rotate("Chest",9*slip,-7*slip,7*slip)
            rotate("Head",-11*slip,4*slip,-8*slip)
        else:
            guard(t,sharp,1)

    for name,data in json.loads(CATALOG.read_text())["attacks"].items():
        clip(name,data["duration"],lambda t:move(t,data))
    for mode in ("unarmed","claw"):
        for name,duration in [("combat_enter",.25),("combat_idle",1.73 if mode=="claw" else 1.90),
                              ("combat_exit",.31),("combo_recovery",.27),("missed_attack_recovery",.34)]:
            clip(f"{mode}_{name}",duration,lambda t:transition(t,mode=="claw",name))
    for direction,times in TOGGLES.items():
        for context,duration in zip(("idle","moving","combat"),times):
            clip(f"claws_{direction}_{context}",duration,lambda t:toggle(t,direction=="extend",context))
