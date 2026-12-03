"""Combat poses for the existing cartoon rig. Targets are in metres, Blender -Y forward."""
import json
from math import cos, sin, pi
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
 "diagonal":  ((.50,.025,1.48),(.17,-.59,.929),(-.31,-.39,.56)),
 "twin":      ((.63,.045,1.19),(.20,-.61,.93),(-.075,-.45,.59)),
 "shear":     ((-.14,-.29,1.05),(.26,-.59,1.00),(.66,-.16,.94)),
 "reverse":   ((-.29,-.31,.76),(.34,-.61,.91),(.61,-.14,1.13)),
 "spin":      ((.29,-.15,.88),(.61,-.23,1.02),(.54,.18,.90)),
 "rake":      ((.53,.09,1.48),(.26,-.66,.974),(.09,-.58,.65)),
 "pounce":    ((.55,.05,.79),(.34,-.69,1.08),(-.05,-.46,.86)),
 "dive":      ((.48,.06,1.40),(.29,-.50,.84),(-.29,-.41,.54)),
 "finish":    ((.59,.10,1.13),(.15,-.60,1.01),(-.32,-.38,.72)),
 "kick":      ((.30,-.10,.88),(.27,-.28,.97),(.20,-.26,.86)),
 "kick_high": ((.34,-.16,.94),(.22,-.27,1.09),(.30,-.22,.81)),
 "rising":    ((.42,.09,.55),(.12,-.57,.96),(-.17,-.37,1.54)),
 "hammer":    ((.47,.10,1.52),(.18,-.63,1.02),(-.08,-.54,.71)),
 "cleave":    ((.65,.10,1.33),(.21,-.65,1.12),(-.24,-.56,.54)),
 "riposte":   ((-.24,-.27,.71),(.38,-.64,1.00),(.66,-.16,1.33)),
 "shoulder_drive": ((.30,-.20,.69),(.18,-.72,.92),(-.12,-.56,.81)),
 "feral_rake":((.53,-.01,.60),(.22,-.67,.88),(-.34,-.41,.63)),
 "feral_pounce":((.49,.06,.68),(.29,-.61,.94),(-.08,-.49,.69)),
 "air_hammer":((.36,-.14,1.45),(.16,-.51,1.04),(-.12,-.55,.61)),
 "air_rake":  ((.52,-.04,1.36),(.26,-.53,.85),(-.18,-.45,.49)),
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
 "kick":(.080,24,.083,.05),"kick_high":(.092,43,.058,.06),
 "rising":(.164,53,.086,.152),"hammer":(.152,61,.111,.16),
 "cleave":(.155,35,.10,.138),"riposte":(.098,-76,.073,.12),
 "shoulder_drive":(.113,48,.129,.15),"feral_rake":(.104,73,.121,.15),
 "feral_pounce":(.149,28,.125,.18),"air_hammer":(.082,48,.05,.27),"air_rake":(.09,41,.048,.253),
}
TOGGLES={"extend":(.46,.43,.40),"retract":(.38,.36,.35)}
SIDES=(("L",1),("R",-1))
CLAW_AIMS={
    "sweep":    ((.74,-.31,-.27),(-.32,-1,-.12),(-.69,-.88,-.43)),
    "diagonal": ((.68,-.46,.25),(-.32,-.87,-.57),(-.46,-.72,-.72)),
    "twin":     ((.62,-.51,.21),(.13,-1,-.28),(.20,-.61,-.77)),
    "shear":    ((.13,-.86,-.38),(.76,-.79,.04),(.96,-.41,-.22)),
    "reverse":  ((.04,-.87,-.54),(.71,-.82,.16),(.96,-.47,.15)),
    "spin":     ((.78,-.31,-.17),(.97,-.36,-.10),(.82,-.49,-.28)),
    "rake":     ((.55,-.49,.33),(.21,-.91,-.44),(.22,-.62,-.78)),
    "pounce":   ((.57,-.39,-.27),(.16,-1,-.15),(-.46,-.86,-.31)),
    "dive":     ((.70,-.31,-.34),(.11,-.70,-.71),(-.39,-.71,-.75)),
    "finish":   ((.71,-.31,.11),(-.18,-.97,-.29),(-.45,-.76,-.56)),
    "cleave":   ((.62,-.48,.23),(.22,-.93,-.42),(-.17,-.58,-.81)),
    "riposte":  ((.05,-.89,-.42),(.76,-.72,.06),(.96,-.41,.27)),
    "feral_rake":((.68,-.46,-.08),(-.34,-.94,.04),(-.65,-.75,-.42)),
    "feral_pounce":((.62,-.68,-.12),(.23,-.94,-.32),(.18,-.56,-.80)),
    "air_rake": ((.61,-.51,.22),(.19,-.84,-.56),(-.37,-.57,-.72)),
}
STRAIGHT_PUNCHES={"jab","cross","double","heavy","charge"}

def author_combat(clip, rotate, shift, solve, legs, curve):
    def f(t,*keys):
        return curve(t,keys)

    def guard_feet(p):
        legs({side:((sign*(.193+.036*p),.018+sign*.080*p,.092),0) for side,sign in SIDES})

    def guard(t, sharp, strength=1):
        # The compact fists and outward claws use different centres of gravity.
        w=sin(2*pi*t)
        p=strength
        root_weight=.012*w+.004*cos(4*pi*t-.24)
        shift("Pelvis",(root_weight+.016)*p,.015*p,-.014-(.054 if sharp else .037)*p+.006*w*p)
        rotate("Pelvis",4*p,-7*p+1.6*w*p,-(9 if sharp else 16)*p)
        rotate("SpineLower",(9 if sharp else 6)*p,5*p,(11 if sharp else 14)*p)
        rotate("SpineUpper",5*p,-4*w*p,-5*p)
        rotate("Chest",(10 if sharp else 2)*p,2.3*w*p,(3 if sharp else 9)*p)
        rotate("Neck",-9*p,0,-3*p)
        rotate("Head",-8*p,1.5*sin(2*pi*t-1.10)*p,3*p)
        guard_feet(p)
        for side,sign in SIDES:
            lag=sin(2*pi*t-(.64 if side=="L" else 1.28))
            wrist=(sign*(.435 if sharp else .267),(-.21 if sharp else -.30)+.031*sign,
                   (.755 if sharp else 1.015)+.041*sign+.012*lag)
            rest=(sign*.375,-.033,.708)
            target=Vector(rest).lerp(Vector(wrist),p)
            solve("UpperArm_"+side,"Forearm_"+side,"Hand_"+side,target,
                  (sign,.30,-.60),(sign*.24,-.58,-.78) if sharp else (sign*.05,-.90,-.27),
                  wrist_limit=33 if sharp else 25,blade=sharp)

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
        grounded=data["context"]=="ground"
        heavy=data.get("intent")=="heavy" and grounded
        ready=max(.064,impact[1]-(.079 if heavy else .105))
        load=f(t,(0,.16),(ready,1),(peak,.38),(full,.58),(1,.18))
        twist=f(t,(0,-.12),(ready,-.73),(impact[1],.46),(peak,.88),(full,1),(1,.14))
        settle_keys=[(0,0),(ready,-.55 if heavy else -.38)]
        if grounded:
            settle_keys.append((impact[1],.58))
        settle=f(t,*settle_keys,(peak,1),(full,.72 if heavy else .61),(1,.10))
        chase=f(t,(0,0),(ready,0),(peak,.22),(full,1),(1,.09))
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
        rush=0.0
        if data["context"]=="sprint":
            rush=f(t,(0,1),(.18,.78),(peak,.15),(full,.0),(1,.0))
            pose_lift=-.16*rush+.036*chase
        if data["context"]=="air":
            pose_lift=.12
        if kind in ("uppercut","rising"):
            pose_lift=-.065*load+.11*chase
        signed=primary
        # Send the forward drive through the hips first. A smaller fold at the
        # waist keeps the shoulders over the support and leaves room for the elbow.
        brace=f(t,(0,0),(ready,.65),(peak,1),(full,.82),(1,.10))
        torso_pitch={"jab":.72,"double":.73,"hook":.55,"uppercut":-.37,"overhand":1.15,
                     "heavy":1.14,"charge":1.18,"air":1.08,"sweep":.61,"diagonal":.83,
                     "reverse":.52,"spin":.09,"dive":1.24}.get(kind,1.0)
        core_follow=torso_pitch*settle
        hip_twist=.064 if grounded else .046
        hip_load=.029 if grounded else .025
        shift("Pelvis",signed*(-hip_twist*twist+hip_load*load+.027*transfer),-.023-lunge*settle*(1.15 if heavy else 1),
              -.022-drop*load*(.75 if grounded else .89)+pose_lift-.009*chase)
        rotate("Pelvis",9*core_follow-7*load+3.5*brace+44*rush, signed*9*twist,-signed*yaw*.46*twist)
        rotate("SpineLower",10*core_follow+7*load,signed*5*settle,-signed*yaw*.23*twist)
        rotate("SpineUpper",4*core_follow, signed*8*twist,-signed*yaw*.18*twist)
        rotate("Chest",8*core_follow-6*load+29*rush, signed*9*settle,-signed*yaw*.19*twist)
        rotate("Neck",-8*settle,signed*5*chase,signed*yaw*.13*chase)
        look=f(t,(0,0),(ready,.23),(peak,.75),(full,1),(1,.21))
        rotate("Head",-8*core_follow+9*chase-63*rush,-signed*9*look,signed*yaw*.28*look)
        feet={}
        drive=f(t,(0,.15),(ready,.42),(impact[1],1),(end,1),(1,.21))
        for side,sign in SIDES:
            lead=sign!=primary
            # The lead foot leaves the floor during preparation, lands
            # before contact, and lifts again on the return to guard.
            lead_step=f(t,(0,0),(ready,1),(impact[1],0),(end,0),(.5*(end+1),.70),(1,0))
            lift=(lead_step*.072 if lead else sin(pi*drive)**2*.012)
            if transfer and not lead:
                lift+=.035*sin(pi*transfer)**2
            pitch=0
            if lead:
                fore=-.16*drive
            else:
                fore=.11*drive
                pitch=-25*max(settle,0)
                lift+=.038*max(settle,0)
            if kind in ("charge","pounce") or data["context"]=="sprint":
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
            if sign==primary and data.get("limb")=="foot":
                snap=f(t,(0,0),(ready,.19),(impact[1],.72),(peak,1),(end,.77),(full,.32),(1,0))
                chamber=f(t,(0,0),(ready,1),(peak,0),(end,.23),(1,0))
                feet[side]=((sign*(.201+.13*chamber-.055*snap),.018-.70*snap-.18*chamber,
                            .091+(.80 if kind=="kick_high" else .58)*snap+.28*chamber),34*snap)
        legs(feet)
        for side,sign in SIDES:
            hand=0 if sign==1 else 1
            timing=None if data.get("limb")=="foot" else next((x for x in data["impacts"] if x[0] in (hand,2)),None)
            if timing:
                a=(timing[1]+timing[2])*.5
                prepare=max(.064,timing[1]-(.075 if heavy else .103))
                follow=min(.87,timing[2]+.105)
                rest=(.40 if sharp else .31,-.21,.86)
                if kind in ("hook","sweep","diagonal"):
                    rest=(rest[0]+.09,rest[1]+.045,rest[2]+.051)
                elif kind in ("shear","reverse"):
                    rest=(.20,-.27,.99)
                outside=wind
                if kind in ("double","finish") and hand!=data["hand"]:
                    outside=(wind[0]+.02,wind[1]+.05,wind[2]-.07)
                if data["context"]=="sprint":
                    rest=(.31,-.42,.40+hand*.11)
                # Break the straight interpolation into a withdrawal, a quick
                # release and an offset return arc. Keep the hitting pose inside
                # the same catalog window used by the runtime sweep.
                strike_y=strike[1]-(.040 if kind in STRAIGHT_PUNCHES else .021 if not sharp else 0)
                contact=(strike[0],strike_y,strike[2])
                launch=tuple(outside[i]+(contact[i]-outside[i])*(.57 if heavy else .66) for i in range(3))
                recover=min(.96,follow+.076)
                return_arc=(tail[0]+(.067 if sharp else .058),tail[1]+.090,tail[2]+(.029 if sharp else .055))
                values=[]
                for axis in range(3):
                    path=[(0,rest[axis]),(prepare,outside[axis])]
                    # A thrust accelerates along the line of the punch. The
                    # claw arcs keep their continuous turn into the contact.
                    if not sharp and data["context"] not in ("run","sprint"):
                        path.append((timing[1],launch[axis]))
                    path.extend([(a,contact[axis]),(follow,tail[axis]),(recover,return_arc[axis]),
                                 (1,rest[axis]+(tail[axis]-rest[axis])*.10)])
                    values.append(curve(t,path))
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
                reach=f(t,(0,0),(prepare,.05),(timing[1],.82),(a,1),(timing[2],.80),(follow,.41),(1,0))
                if sharp:
                    wind_axis,impact_axis,tail_axis=CLAW_AIMS[kind]
                    start_axis=(.27,-.63,-.72)
                    guard_axis=(.24,-.58,-.76)
                    direction=tuple(f(t,(0,start_axis[i]),(prepare,wind_axis[i]),(a,impact_axis[i]),
                                      (follow,tail_axis[i]),(1,guard_axis[i]))*(sign if i==0 else 1)
                                    for i in range(3))
                    if kind=="spin":
                        reach=max(reach,.72*rim)
                else:
                    punch_x=-.60 if kind=="hook" else -.16
                    punch_z=.76 if kind in ("uppercut","rising") else -.52 if kind in ("overhand","air","hammer","air_hammer") else -.08
                    direction=(sign*f(t,(0,.08),(prepare,.44),(a,punch_x),(follow,punch_x),(1,.10)),
                               -.94,f(t,(0,-.33),(prepare,-.13),(a,punch_z),(follow,punch_z),(1,-.39)))
                solve("UpperArm_"+side,"Forearm_"+side,"Hand_"+side,
                      (sign*values[0],values[1],values[2]),(sign,.22,-.42),direction,
                      wrist_limit=31 if sharp else 24-8*reach,blade=sharp,extension=reach,
                      impact_reach=.92 if kind in STRAIGHT_PUNCHES else .84)
            else:
                # The free arm balances the turn and catches up after the torso.
                opening=(.068 if sharp else .038)*chase
                wrist=(sign*((.36 if sharp else .31)+.055*chase+opening),-.24+.085*chase-.023*load-.09*rush,
                       (.951 if sharp else 1.00)-.149*chase+.028*load+.024*look-.43*rush)
                rotate("Clavicle_"+side,-7*settle,sign*5*chase,sign*6*chase)
                solve("UpperArm_"+side,"Forearm_"+side,"Hand_"+side,wrist,(sign,.14,-.72),
                      (sign*.31,-.58,-.75),wrist_limit=29 if sharp else 24,blade=sharp)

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
            guard(t*.23,opening,.26+.36*grip+(.18 if fight else 0)+.16*flare)
        rotate("SpineUpper",5*grip,-3*flare,3*curl)
        rotate("Chest",7*grip-4*flare,4*flare,(-5 if fight else 3)*curl)
        rotate("Head",-6*grip-3*flare,3*curl,-2*flare)
        for side,sign in SIDES:
            lead=1.0 if side=="L" else .84
            flick=curl if side=="L" else .82*curl+.10*sin(pi*t)
            wrist=(sign*(.369-.038*grip+.092*flare*lead),
                   -.041-.185*grip-.112*flare+.018*sign,
                   .707+.127*grip+.071*flare+.021*flick)
            tip=(sign*(.14+.24*flare+.09*flick),-.39-.41*grip-.44*flare,-.87+.27*grip+.29*flick)
            rotate("Clavicle_"+side,-4*grip,sign*5*flare,sign*6*flare)
            solve("UpperArm_"+side,"Forearm_"+side,"Hand_"+side,wrist,(sign,.19,-.60),tip,
                  wrist_limit=34,blade=True)

    def transition(t, sharp, kind):
        if kind=="combat_enter":
            guard(t*.24,sharp,f(t,(0,.16),(.38,.96),(1,1)))
        elif kind=="combat_exit":
            guard(t*.27,sharp,f(t,(0,1),(.42,.64),(1,.05)))
        elif kind=="combo_recovery":
            guard(t*.40,sharp,f(t,(0,.90),(.33,.66),(.66,.93),(1,.85)))
            rotate("Chest",9*sin(pi*t),0,4*sin(pi*t))
        elif kind=="missed_attack_recovery":
            slip=f(t,(0,.42),(.19,1),(.51,.68),(.78,.15),(1,0))
            p=.69+.16*sin(pi*t)
            guard(t*.38,sharp,p)
            shift("Pelvis",.018+.046*slip,-.032*slip,-.036-.054*slip)
            rotate("SpineLower",13*slip,7*slip,-12*slip)
            rotate("Chest",7*slip,-6*slip,6*slip)
            rotate("Head",-8*slip,4*slip,-6*slip)
            guard_feet(p)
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
