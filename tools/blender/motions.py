"""Original pose library, with two-link planting baked into the gait clips."""
from math import cos, sin, pi, sqrt, radians
from mathutils import Vector, Euler, Quaternion
import bpy

FPS = 60
SIDES = (("L", 1), ("R", -1))

def ease(t):
    t=max(0,min(1,t))
    return t*t*(3-2*t)

def envelope(t, keys):
    """Interpolate pose accents with continuous velocity through monotone keys."""
    def tangent(i):
        if i==0 or i==len(keys)-1:
            return 0
        (a,v),(b,w),(c,x)=keys[i-1:i+2]
        before=(w-v)/(b-a)
        after=(x-w)/(c-b)
        if before*after<=0:
            return 0
        return 2*before*after/(before+after)

    for i,((a,v),(b,w)) in enumerate(zip(keys,keys[1:])):
        if t<=b:
            u=max(0,(t-a)/(b-a))
            left=(1+2*u)*(1-u)**2*v+u*(1-u)**2*(b-a)*tangent(i)
            right=u*u*(3-2*u)*w-u*u*(1-u)*(b-a)*tangent(i+1)
            return left+right
    return keys[-1][1]

def author(rig, specs, library="player"):
    bones=rig.pose.bones
    animated=[b for b in bones if not b.name.startswith(("Claw","CTRL_","POLE_"))]
    for b in bones:
        b.rotation_mode="QUATERNION"

    def rotate(name,x=0,y=0,z=0):
        b=bones[name]
        r=b.bone.matrix_local.to_quaternion()
        b.rotation_quaternion=r.inverted() @ Euler(tuple(radians(v) for v in (x,y,z))).to_quaternion() @ r

    def shift(name,x,y,z):
        b=bones[name]
        b.location=b.bone.matrix_local.to_quaternion().inverted() @ Vector((x,y,z))

    def aim(b,direction):
        parent=b.parent
        basis=(parent.matrix @ parent.bone.matrix_local.inverted() @ b.bone.matrix_local
               if parent else b.bone.matrix_local).to_quaternion()
        current=basis @ Vector((0,1,0))
        b.rotation_quaternion=basis.inverted() @ current.rotation_difference(direction.normalized()) @ basis

    def solve(first,second,end,target,pole,end_direction=None,*,wrist_limit=None,blade=False,extension=0,impact_reach=.84):
        bpy.context.view_layer.update()
        a,b,c=(bones[n] for n in (first,second,end))
        origin=a.head.copy()
        goal=Vector(target)-origin
        reach=a.length+b.length
        distance=max(.025,min(goal.length,reach-.001))
        direction=goal.normalized()
        desired=Vector(end_direction).normalized() if wrist_limit is not None else None
        if extension:
            align=max(0,.52-direction.dot(desired))*extension
            direction=(direction+desired*align).normalized()
            distance=max(distance,reach*(.52+(impact_reach-.52)*extension))
        bend=Vector(pole)
        bend=(bend-direction*bend.dot(direction)).normalized()
        if desired is not None:
            # Keep the authored elbow side as a pole. Let it swivel towards
            # a forearm that can carry the hand's aim without folding the wrist.
            guide=direction*desired.dot(direction)-desired
            bend=(bend+guide*(.69+.25*extension)).normalized()
        along=(a.length*a.length+distance*distance-b.length*b.length)/(2*distance)
        joint=along*direction+sqrt(max(0,a.length*a.length-along*along))*bend
        aim(a,joint)
        bpy.context.view_layer.update()
        forearm=(origin+direction*distance-b.head).normalized()
        aim(b,forearm)
        if end_direction is not None:
            bpy.context.view_layer.update()
            if wrist_limit is None:
                aim(c,Vector(end_direction))
                return
            basis=(b.matrix @ b.bone.matrix_local.inverted() @ c.bone.matrix_local).to_quaternion()
            hand_axis=Vector((0,1,0))
            neutral=(basis @ hand_axis).rotation_difference(forearm) @ basis
            tool_axis=hand_axis
            if blade:
                socket=bones["Claw1_"+end[-1]]
                socket_in_hand=c.bone.matrix_local.to_quaternion().inverted() @ socket.bone.matrix_local.to_quaternion()
                tool_axis=socket_in_hand @ Vector((0,.244,.031)).normalized()
            correction=(neutral @ tool_axis).rotation_difference(desired)
            if correction.w<0:
                correction.negate()
            limited=Quaternion().slerp(correction,min(1,radians(wrist_limit)/max(.001,correction.angle)))
            c.rotation_quaternion=basis.inverted() @ limited @ neutral

    def legs(feet):
        for side,s in SIDES:
            (x,y,z),pitch=feet[side]
            solve("Thigh_"+side,"Shin_"+side,"Foot_"+side,(x,y,z),(s*.36,-1,0),
                  (.013*s,-cos(radians(pitch)),sin(radians(pitch))-.33))

    def rest_feet(spread=0,y=0):
        return {side:((s*(.196+spread),.02+y,.091),0) for side,s in SIDES}

    def idle(t, guard=0, variant=0):
        w=t*2*pi
        breath=sin(w-.72)
        transfer=.006*sin(w)+.002*sin(2*w+.42)
        settle=envelope(t,[(0,0),(.16,0),(.32,1),(.55,.82),(.78,0),(1,0)])
        look=variant*envelope(t,[(0,0),(.20,0),(.44,1),(.61,1),(.86,0),(1,0)])
        shift("Pelvis",.011+transfer,.010+.007*guard,-.014-.026*guard+.0015*sin(w))
        rotate("Pelvis",1+4*guard,1.3*sin(w),-2.5*guard)
        rotate("SpineLower",.9*breath,-.8*sin(w-.22),1.4*guard)
        rotate("SpineUpper",.7*breath,-1.1*sin(w-.56),1.1*sin(w-.71))
        rotate("Chest",1.6*breath,-.75*sin(w-.7),-2.5*guard+2*look)
        rotate("Neck",-1.2*breath,.7*sin(w-.9),1.2*look+.9*settle)
        rotate("Head",-1.2*breath+2*guard,1.1*sin(w-.96),.67*sin(w-.78)+12*look-1.4*settle)
        feet={}
        for side,sign in SIDES:
            stagger=.017 if side=="L" else -.023
            feet[side]=((sign*(.181+.037*guard),.024+stagger+.045*sign*guard,.092),0)
            rotate("Clavicle_"+side,sign*.9*breath,1.6*sign,sign*.7*sin(w-.60))
            rotate("UpperArm_"+side,(-31+6*sign)*guard+1.1*sin(w+.61*sign)+sign*1.4,sign*(3+7*guard),sign*7*guard)
            rotate("Forearm_"+side,(-55+10*sign)*guard-7-1.1*sin(w-.68+.53*sign)-2*settle*(side=="L"),sign*3*guard,0)
            rotate("Hand_"+side,2.1*sin(w-1.10+sign*.65),sign*3*guard,-sign*3)
        legs(feet)

    def gait(t, run=False, amount=1, direction=(0,-1), turn=0):
        phase=t%1
        w=2*pi*phase
        repeat=(phase*2)%1
        # The stance leg extends as the body crosses its planted foot. Drop on
        # contact and at toe-off, where the ankle is farther from the pelvis.
        gait_heights = ([(0,-.072),(.22,-.096),(.56,-.052),(.79,-.017),(1,-.072)] if run
                       else [(0,-.057),(.17,-.064),(.51,-.015),(.74,-.010),(1,-.057)])
        height=envelope(repeat,gait_heights)
        load=envelope(repeat,[(0,.16),(.23,1),(.54,.72),(.90,.20),(1,.16)])
        transfer=cos(w-.90)
        effort=amount
        roll=effort*(.38 if run else 1.0)
        shift("Pelvis",effort*(.004 if run else .021)*transfer,
              amount*(-.013+.011*sin(2*w-.28)), -.014+amount*(height+.014))
        rotate("Pelvis",(12 if run else 2)*effort,effort*2.7*transfer,
               roll*(3.7 if run else 6.0)*sin(w+.65)+turn*.23)
        rotate("SpineLower",(7 if run else 3)*effort+2*load*effort,effort*1.6*cos(w-.27),-roll*2*sin(w+.21))
        rotate("SpineUpper",effort*1.7*sin(2*w-.28),-effort*1.9*cos(w-.50),-roll*1.8*sin(w-.11))
        rotate("Chest",(5 if run else 1)*effort,-effort*3.1*cos(w-.85),
               -roll*3.6*sin(w-.42)+turn*.19)
        rotate("Neck",-(8 if run else 3)*effort+effort*1.8*cos(2*w-.86),
               effort*1.3*cos(w-.99),roll*1.6*sin(w-.59))
        rotate("Head",-(13 if run else 4)*effort-effort*1.7*cos(2*w-1.20),
               effort*1.1*cos(w-1.32),roll*1.2*sin(w-.85)+turn*.18)
        feet={}
        length=(1.03 if run else .87)*amount
        contact=.43 if run else .56
        for side,sign in SIDES:
            p=(phase+(0 if sign==1 else .5))%1
            if p<contact:
                u=p/contact
                stride=(.5-u)*length
                pitch=envelope(u,[(0,15),(.20,0),(.64,0),(1,-32 if run else -28)])*amount
                clearance=0
            else:
                u=(p-contact)/(1-contact)
                stride=envelope(u,[(0,-.50),(.14,-.53),(.47,-.13),(.82,.43),(1,.50)])*length
                clearance=(.151 if run else .108)*envelope(u,[(0,0),(.21,.68),(.48,1),(.80,.35),(1,0)])*amount
                pitch=envelope(u,[(0,-32 if run else -28),(.19,-40 if run else -31),(.49,-10),(.82,18),(1,15)])*amount
            rocker=abs(sin(radians(pitch)))*(.098 if pitch<0 else .046)
            x,y=direction
            feet[side]=((sign*(.169+.008*cos(2*pi*p))+x*stride,
                          .012+y*stride,.091+clearance+rocker),pitch)
            # Swing in the sagittal plane, with the elbow following the
            # shoulder and the closed hand following the forearm.
            swing=sign*cos(w+.21)
            reach=(33 if run else 13)*swing
            rotate("Clavicle_"+side,-reach*.14,sign*1.1*sin(w+.2),sign*1.2*effort)
            rotate("UpperArm_"+side,effort*(reach-(4 if run else 2)),sign*effort*(1.0 if run else 2.7),sign*effort*(2.0 if run else 3.0+1.6*cos(w-.54)))
            flex=(12 if run else 8)*sign*cos(w-.52)
            rotate("Forearm_"+side,effort*(-(67 if run else 13)+flex),sign*effort*1.4,sign*effort*2.0)
            rotate("Hand_"+side,effort*(6 if run else 4)*sign*cos(w-1.0),effort*1.1*sign*sin(w-.90),0)
        legs(feet)

    def air(t, mode):
        if mode=="takeoff":
            compression=envelope(t,[(0,.04),(.22,.57),(.46,1),(.69,.35),(.89,-.22),(1,-.20)])
            tuck=0.0
            reach=envelope(t,[(0,0),(.45,-.43),(.72,.32),(.94,.93),(1,.80)])
            cushion=0.0
        elif mode.startswith("land"):
            strength=1.26 if mode=="land_hard" else .64
            compression=strength*envelope(t,[(0,.10),(.23,1),(.53,.57),(.78,.08),(.90,-.05),(1,0)])
            tuck=0.0
            reach=envelope(t,[(0,.63),(.24,.22),(.54,-.54),(.87,.10),(1,0)])
            cushion=sin(pi*t)**2
        else:
            rising=mode=="airborne"
            compression=envelope(t,[(0,-.14),(.41,.44),(1,.37)]) if rising else envelope(t,[(0,.34),(.57,.16),(1,.10)])
            tuck=envelope(t,[(0,.18),(.54,1),(1,.77)]) if rising else envelope(t,[(0,.69),(.46,.43),(1,.16)])
            reach=envelope(t,[(0,.79),(.47,.37),(1,.18)]) if rising else envelope(t,[(0,.19),(.69,.66),(1,.51)])
            cushion=0.0
        shift("Pelvis",.024*compression,.064*compression,-.134*compression+.023*tuck-.011)
        rotate("Pelvis",11*compression,6*compression,5*tuck)
        rotate("SpineLower",19*compression,-5*compression,-3.6*tuck)
        rotate("SpineUpper",10*compression,3.8*cushion,-1.6*tuck)
        rotate("Chest",6*compression-8*reach,-5*cushion,5.6*tuck)
        rotate("Neck",-9*compression+4*reach)
        rotate("Head",-13*compression-6*reach,3.5*tuck,3.3*cushion)
        feet={}
        for side,sign in SIDES:
            lead=.103 if sign==1 else .055
            echo=envelope(t,[(0,.1),(.24,.17),(.63,1),(1,.72)])
            height=(.16 if sign==1 else .096+.025*echo)*tuck
            toes=(18 if sign==1 else 33)*tuck
            if mode=="takeoff" and compression<0:
                height+=-.10*compression
                toes+=29*compression
            feet[side]=((sign*(.194+.032*compression),.018-sign*(lead*tuck+.035*cushion),
                          .091+height),toes)
            rotate("Clavicle_"+side,-10*reach,sign*(6*reach+7*cushion),0)
            rotate("UpperArm_"+side,-(39+5*sign)*reach+10*cushion-8*sign*tuck,sign*8*compression,
                   sign*(6+10*abs(reach)+7*cushion))
            rotate("Forearm_"+side,-22*compression-27*max(0,reach)-9*sign*tuck)
            rotate("Hand_"+side,17*reach-17*cushion,sign*12*reach,0)
        legs(feet)

    def attack(t,side,kind):
        s=1 if side=="L" else -1
        if kind=="heavy":
            wind=envelope(t,[(0,0),(.29,1),(.48,.12),(.56,0),(1,0)])
            strike=envelope(t,[(0,0),(.30,0),(.50,1),(.65,.86),(.89,.19),(1,0)])
        elif kind=="thrust":
            wind=envelope(t,[(0,0),(.24,1),(.41,.14),(.48,0),(1,0)])
            strike=envelope(t,[(0,0),(.29,0),(.44,1),(.63,.91),(.87,.10),(1,0)])
        else:
            wind=envelope(t,[(0,0),(.25,1),(.48,0),(1,0)])
            strike=envelope(t,[(0,0),(.26,0),(.47,1),(.60,.82),(.85,.15),(1,0)])
        drive=strike*(1.21 if kind=="heavy" else 1)
        coil=1.25 if kind=="heavy" else .69 if kind=="thrust" else 1
        weight=envelope(t,[(0,0),(.16,-.45),(.28,-.85),(.44,1),(.60,.82),(.83,.20),(1,0)])
        shoulder=envelope(t,[(0,0),(.27,-.82),(.49,.95),(.59,1),(.80,.34),(1,0)])
        head_echo=envelope(t,[(0,0),(.29,.70),(.46,.18),(.61,-.95),(.83,-.27),(1,0)])
        preload=envelope(t,[(0,0),(.21,.76),(.35,1),(.68,.75),(1,0)])
        lead=envelope(t,[(0,0),(.13,.25),(.30,1),(.72,1),(.90,.27),(1,0)])
        heel=envelope(t,[(0,0),(.29,0),(.46,1),(.66,.83),(.89,0),(1,0)])
        shift("Pelvis",-s*(.047*weight),-.135*weight,-.042-.076*preload*coil+.032*drive)
        rotate("Pelvis",7*drive,-5*s*weight,s*(-23*weight))
        rotate("SpineLower",10*drive,4*s*drive,-s*12*shoulder)
        rotate("SpineUpper",6*drive,6*s*drive,-12*s*shoulder)
        rotate("Chest",5*drive,7*s*drive,-14*s*shoulder)
        rotate("Neck",-5*drive,2*s*head_echo,4*s*head_echo)
        rotate("Head",-10*drive,-7*s*head_echo,-13*s*head_echo)
        feet={}
        for key,sign in SIDES:
            if key==side:
                feet[key]=((sign*(.199+.044*lead),.018+.099*lead,.091+.046*sin(pi*lead)**2+.035*heel),-21*heel)
            else:
                feet[key]=((sign*(.199+.032*lead),.018-.118*lead,.091+.037*sin(pi*lead)**2),0)
        legs(feet)
        slash=kind in ("slash","diagonal","double")
        for arm,sign in SIDES:
            if arm==side or kind=="double":
                px=sign*(.39+.10*wind)-s*(.32 if slash else .15)*drive
                py=-.11+.18*wind-(.41 if slash else .54)*drive
                pz=.68+.22*wind+(.30 if not slash else .17)*strike
                if kind=="diagonal":
                    pz+=.23*wind-.28*strike
                if kind=="double":
                    px=sign*(.39+.18*wind-.21*strike)
                if kind=="thrust":
                    px=sign*(.39-.12*wind-.23*strike)
                    py=-.07-.14*wind-.64*strike
                    pz=.75+.23*wind+.30*strike
                rotate("Clavicle_"+arm,13*shoulder,sign*8*shoulder,sign*(-16*shoulder))
                solve("UpperArm_"+arm,"Forearm_"+arm,"Hand_"+arm,(px,py,pz),
                      (sign,.13,-.65),(-s*(.31+.25*shoulder) if slash else -.12*s,-1,-.39 if kind=="diagonal" else .11 if kind=="thrust" else -.15+.16*shoulder))
            else:
                rotate("Clavicle_"+arm,-8*shoulder,sign*5*shoulder,0)
                rotate("UpperArm_"+arm,-18+33*shoulder,sign*7*preload,sign*(8+9*preload))
                rotate("Forearm_"+arm,-32-32*wind+10*head_echo)
                rotate("Hand_"+arm,10*head_echo,sign*8*preload,0)

    def toggle(t, retract):
        q=1-t if retract else t
        e=sin(pi*q)**1.3
        idle(t*.14, .25+.25*q)
        for side,s in SIDES:
            rotate("UpperArm_"+side,4+12*e,0,s*(6+10*e))
            rotate("Forearm_"+side,-12-30*e,0,s*6*e)
            rotate("Hand_"+side,-24*e+8*q,s*18*e,s*8*e)

    def reaction(t,strength,side=0,back=False):
        push=envelope(t,[(0,0),(.11,1),(.25,.91),(.44,.55),(.78,-.13),(1,0)])*strength
        follow=envelope(t,[(0,0),(.16,.42),(.35,1),(.57,.64),(.84,-.19),(1,0)])*strength
        arms=envelope(t,[(0,0),(.15,.16),(.38,1),(.63,.49),(.87,-.16),(1,0)])*strength
        brace=envelope(t,[(0,0),(.32,.23),(.57,1),(.78,.72),(1,0)])*strength
        direction=-1 if back else 1
        shift("Pelvis",side*.104*follow,.12*follow*direction,-.027-.131*brace)
        rotate("Pelvis",-15*follow*direction,side*16*follow,side*12*follow)
        rotate("SpineLower",-19*direction*follow,side*17*push,-side*10*follow)
        rotate("SpineUpper",-15*direction*push,side*12*push,-side*15*push)
        rotate("Chest",-9*direction*push,side*15*push,-side*10*push)
        rotate("Neck",-8*direction*follow,-side*7*push,side*11*follow)
        rotate("Head",-17*direction*follow,side*10*follow,side*15*follow)
        for arm,sign in SIDES:
            rotate("Clavicle_"+arm,17*arms,sign*9*arms,0)
            rotate("UpperArm_"+arm,32*arms*direction,side*10*follow,sign*(27+6*sign*side)*arms)
            rotate("Forearm_"+arm,-37*arms,sign*8*arms,sign*9*follow)
            rotate("Hand_"+arm,20*follow,sign*7*arms)
        legs(rest_feet(.028*brace))

    def fall(t,back=False,getup=False):
        u=(1-t if getup else t)
        tilt=ease(u)
        sign=-1 if back else 1
        shift("Pelvis",.04*sin(pi*u),.10*tilt*sign,-.44*tilt-.07*sin(pi*u))
        rotate("Pelvis",sign*83*tilt)
        rotate("SpineLower",-sign*23*sin(pi*u))
        rotate("Chest",-sign*12*sin(pi*u))
        rotate("Head",-sign*14*sin(pi*u))
        for side,s in SIDES:
            rotate("Thigh_"+side,-sign*(31+9*s)*sin(pi*u))
            rotate("Shin_"+side,sign*43*sin(pi*u))
            rotate("UpperArm_"+side,-32*sin(pi*u),0,s*(17*tilt+21*sin(pi*u)))
            rotate("Forearm_"+side,-55*sin(pi*u))

    def recover(t, back):
        # Keep the lying silhouette until the near-side hand can take weight.
        fall(t,back,True)
        lying=[(b.location.copy(),b.rotation_quaternion.copy()) for b in animated]
        blend=ease((t-.10)/.30)
        if blend<=0:
            return
        for b in animated:
            b.location=(0,0,0)
            b.rotation_quaternion=Quaternion()
        load=envelope(t,[(0,1),(.26,1),(.49,.86),(.69,.47),(1,0)])
        support=envelope(t,[(0,0),(.25,.87),(.40,1),(.57,.61),(.78,0),(1,0)])
        side="R" if back else "L"
        sign=-1 if back else 1
        shift("Pelvis",sign*.064*load,.097*load,-.344*load)
        rotate("Pelvis",21*load,sign*10*support,sign*13*support)
        rotate("SpineLower",24*load,sign*11*support)
        rotate("Chest",10*load,sign*7*support,sign*5*support)
        rotate("Head",-26*load,-sign*8*support)
        legs({k:((s*(.196+.046*load),.02+(s*sign)*.15*load,.091),4*load) for k,s in SIDES})
        for arm,s in SIDES:
            rotate("UpperArm_"+arm,-13*load,0,s*13*load)
            rotate("Forearm_"+arm,-23*load)
        if support>0:
            solve("UpperArm_"+side,"Forearm_"+side,"Hand_"+side,
                  (sign*(.39-.08*support),-.04-.16*support,.66-.51*support),
                  (sign,.14,.08),(0,-.85,-.22))
        for b,(position,rotation) in zip(animated,lying):
            b.location=position.lerp(b.location,blend)
            b.rotation_quaternion=rotation.slerp(b.rotation_quaternion,blend)

    def mix_poses(before,after,weight):
        before()
        source=[(b.location.copy(),b.rotation_quaternion.copy()) for b in animated]
        after()
        for b,(position,rotation) in zip(animated,source):
            b.location=position.lerp(b.location,weight)
            b.rotation_quaternion=rotation.slerp(b.rotation_quaternion,weight)

    def clip(name,seconds,pose):
        frames=round(seconds*FPS)
        action=bpy.data.actions.new(name)
        rig.animation_data_create()
        rig.animation_data.action=action
        previous={}
        for frame in sorted(set(range(0,frames+1))|{frames}):
            for b in animated:
                b.location=(0,0,0)
                b.rotation_quaternion=Quaternion()
            pose(frame/frames)
            for b in animated:
                q=b.rotation_quaternion.copy()
                if b.name in previous:
                    q.make_compatible(previous[b.name])
                b.rotation_quaternion=q
                previous[b.name]=q
                b.keyframe_insert("rotation_quaternion",frame=frame,group=b.name)
                if b.name=="Pelvis":
                    b.keyframe_insert("location",frame=frame,group=b.name)
        rig.animation_data.action=None
        track=rig.animation_data.nla_tracks.new()
        track.name=name
        strip=track.strips.new(name,0,action)
        track.mute=True

    if library=="quad":
        from quad_motion import author_sprint
        author_sprint(clip,rotate,shift,solve,legs,envelope,gait,mix_poses,air)
        bpy.context.scene.frame_set(0)
        return

    if library=="idle":
        clip("idle_neutral",2.4,lambda t:idle(t))
        clip("idle_variation_01",2.8,lambda t:idle(t,0,1))
        clip("idle_variation_02",2.6,lambda t:idle(t,.18,-1))
        bpy.context.scene.frame_set(0)
        return

    if library=="npc":
        from npc_motions import author_npc
        author_npc(clip,rotate,shift,solve,legs,envelope,idle,gait,fall,recover,mix_poses)
        bpy.context.scene.frame_set(0)
        return

    for name,length,guard,v in [
        ("idle_neutral",2.4,0,0),("idle_combat_fists",1.8,1,0),("idle_combat_claws",2.1,.58,0),
        ("idle_variation_01",2.8,0,1),("idle_variation_02",2.6,.18,-1)]:
        clip(name,length,lambda t:idle(t,guard,v))
    clip("walk_cycle",.72,lambda t:gait(t))
    clip("run_cycle",.72,lambda t:gait(t,True))
    for mode in ("walk","run"):
        run=mode=="run"
        clip(mode+"_start",.36 if run else .40,lambda t:gait(t*.52,run,ease(t)))
        clip(mode+"_stop",.42,lambda t:gait(.50+t*.54,run,1-ease(t)))
    clip("turn_left",.44,lambda t:gait(t*.75,False,sin(pi*t),(-.42,-.8),-78*sin(pi*t)))
    clip("turn_right",.44,lambda t:gait(t*.75,False,sin(pi*t),(.42,-.8),78*sin(pi*t)))
    clip("pivot_180",.60,lambda t:gait(t,False,sin(pi*t),(.64,.29),123*sin(pi*t)))
    clip("strafe_left",.72,lambda t:gait(t,False,.70,(-1,0)))
    clip("strafe_right",.72,lambda t:gait(t,False,.70,(1,0)))
    clip("walk_backward",.72,lambda t:gait(t,False,.74,(0,1)))
    for name,seconds,pose_duration in [
        ("takeoff",.20,.20),("airborne",.53,.39),("fall",.80,.36),
        ("land_soft",.25,.25),("land_hard",.39,.39)]:
        clip("jump_"+name,seconds,lambda t:air(min(1,t*seconds/pose_duration),name))
    for name,seconds,side,kind in [
        ("punch_left",.53,"L","jab"),("punch_right",.56,"R","jab"),("punch_heavy",.76,"R","heavy"),
        ("claws_slash_left",.60,"L","slash"),("claws_slash_right",.59,"R","slash"),
        ("claws_slash_diagonal",.70,"L","diagonal"),("claws_double_slash",.73,"L","double"),
        ("claws_thrust",.67,"R","thrust")]:
        clip(name,seconds,lambda t:attack(t,side,kind))
    clip("punch_alternating",1.10,lambda t:attack((t*2)%1,"L" if t<.5 else "R","jab"))
    clip("punch_recovery",.36,lambda t:idle(.24*(1-t),.4*(1-t)))
    clip("claws_recovery",.41,lambda t:toggle(.31+.69*t,False))
    clip("claws_extend",.33,lambda t:toggle(t,False))
    clip("claws_retract",.33,lambda t:toggle(t,True))
    for name,length,intensity,side,back in [
        ("hit_react_light",.34,.40,0,False),("hit_react_medium",.46,.69,0,False),
        ("hit_react_heavy",.64,1.08,0,False),("hit_react_left",.49,.77,-1,False),
        ("hit_react_right",.49,.77,1,False),("hit_react_front",.43,.67,0,False),
        ("hit_react_back",.46,.70,0,True),("stumble",.67,.88,.43,False),
        ("ragdoll_transition",.21,1.20,.26,False)]:
        clip(name,length,lambda t:reaction(t,intensity,side,back))
    clip("fall_front",.68,lambda t:fall(t))
    clip("fall_back",.68,lambda t:fall(t,True))
    clip("get_up_front",1.0,lambda t:recover(t,False))
    clip("get_up_back",1.0,lambda t:recover(t,True))
    from combat_motions import author_combat
    author_combat(clip,rotate,shift,solve,legs,envelope)
    bpy.context.scene.frame_set(0)
