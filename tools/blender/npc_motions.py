"""Authored beats and contact targets for the shared NPC rig."""
from math import sin, cos, pi
from mathutils import Vector

SIDES=(("L",1),("R",-1))
WALKING={
    "walk":(False,.90,(0,-1),0),
    "run":(True,.91,(0,-1),0),
    "sprint":(True,1.15,(0,-1),0),
    "backpedal":(False,.62,(0,1),0),
    "strafe_left":(False,.67,(-1,-.28),0),
    "strafe_right":(False,.67,(1,-.28),0),
    "patrol":(False,.70,(0,-1),5),
    "investigate":(False,.66,(0,-1),-13),
    "armed_walk":(False,.76,(0,-1),0),
    "armed_run":(True,.85,(0,-1),0),
    "brute_walk":(False,1.0,(0,-1),5),
    "runner_run":(True,1.16,(0,-1),-7),
    "hurt_walk":(False,.51,(0,-1),0),
    "flee":(True,1.12,(0,-1),9),
}

def author_npc(clip, rotate, shift, solve, legs, curve, idle, gait, fall, recover, mix_poses):
    def f(t,*keys):
        return curve(t,keys)

    def hands(targets):
        for side,sign in SIDES:
            target,direction=targets[side]
            solve("UpperArm_"+side,"Forearm_"+side,"Hand_"+side,target,
                  (sign,.08,-.57),direction)

    def stance(t, depth=.55, width=.04, lean=0.0, asym=1.0):
        weight=sin(t*2*pi)
        shift("Pelvis",.019*weight,.014*asym,-.023-.059*depth+.006*weight)
        rotate("Pelvis",4*depth,-6*asym,-8*asym)
        rotate("SpineLower",11*depth+lean,-2*weight,5*asym)
        rotate("SpineUpper",3*depth,4*weight,2*asym)
        rotate("Chest",5*depth-lean*.32,-3*weight,7*asym)
        rotate("Head",-7*depth-lean*.59,3*weight,-4*asym)
        legs({side:((sign*(.19+width),.018+sign*.09*asym,.091),0) for side,sign in SIDES})

    def guard(t, amount=1., broad=0., low=0.):
        stance(t*.67,.61*amount,.036+broad*.031,low*8)
        poses={}
        for side,sign in SIDES:
            poses[side]=((sign*(.265+broad*.14),-.11-.17*amount+.037*sign,
                          .73+(.254-low*.078)*amount+sign*.036), (sign*.08,-.86,-.38))
        hands(poses)

    def weapon(t,state, base=True):
        if base:
            stance(t*.42,.33,.041,1.3,-.56)
        if state=="draw":
            ready=f(t,(0,0),(.27,.12),(.54,.79),(.83,1),(1,.92))
            dip=sin(pi*t)**2
            kick=0
        elif state in ("lower","drop"):
            ready=f(t,(0,1),(.26,.87),(.58,.42),(1,.06))
            dip=0.0
            kick=0
        else:
            ready=.58 if state=="idle" else 1.0
            dip=f(t,(0,0),(.23,.76),(.59,1),(.81,.22),(1,0)) if state=="reload" else 0
            kick=f(t,(0,0),(.42,0),(.51,1),(.64,.53),(1,0)) if state=="fire" else 0
        rotate("SpineUpper",-7*kick+5*dip,5*kick,-4*dip)
        rotate("Chest",-9*kick+7*dip,2*dip,7*ready)
        rotate("Head",8*kick+10*dip,2*ready,-6*dip)
        poses={}
        # The right fist holds a stylized blaster. The left supports it or changes the magazine.
        poses["R"]=((-.35+.13*ready,-.10-.49*ready+.10*kick+.18*dip,.73+.38*ready+.11*kick-.13*dip),
                    (-.02,-.96+.12*dip,-.08+.54*kick-.40*dip))
        poses["L"]=((.34-.50*ready+.081*dip,-.09-.44*ready+.12*kick+.19*dip,.74+.31*ready-.26*dip+.11*kick),
                    (-.18,-.93,-.35))
        hands(poses)

    def walk(t,name):
        fast,amount,direction,turn=WALKING[name]
        gait(t,fast,amount,direction,turn*sin(2*pi*t))
        if name.startswith("armed"):
            weapon(t,"idle",False)
        if name in ("patrol","investigate","flee"):
            rotate("Head",-5 if name=="flee" else 8,4*sin(2*pi*t),14*sin(2*pi*t-.40))
        if name=="brute_walk":
            rotate("SpineLower",9,4*cos(2*pi*t),-5*sin(2*pi*t))
            rotate("Chest",11,-8*sin(2*pi*t),5*sin(2*pi*t))
            for side,sign in SIDES:
                rotate("UpperArm_"+side,-16+sign*20*cos(2*pi*t),sign*8,sign*10)
        if name=="runner_run":
            rotate("Chest",17,5*cos(2*pi*t),-10*sin(2*pi*t))
        if name=="hurt_walk":
            rotate("SpineLower",15,7*sin(2*pi*t),-7)
            rotate("Chest",6,4,-3)
            rotate("Head",-10,-6,9*sin(2*pi*t))
        if name=="flee":
            rotate("Chest",25,-5*sin(2*pi*t),4)
            rotate("Forearm_L",-64,5,16)
            rotate("Forearm_R",-46,-5,-11)

    def punch(t,side,kind):
        primary=1 if side=="L" else -1
        wind,hit,end,extension,kick={
            "jab":(.22,.44,.60,.63,.74),
            "hook":(.27,.49,.70,.48,1.17),
            "heavy":(.34,.58,.77,.71,1.71),
            "quick":(.19,.42,.59,.56,.63),
            "brute":(.34,.58,.81,.74,1.86),
        }[kind]
        coil=f(t,(0,.07),(wind,1),(hit,.15),(end,-.30),(1,0))
        thrust=f(t,(0,0),(wind,-.25),(hit,1),(end,.61),(1,.04))
        tail=f(t,(0,0),(hit,.13),(end,1),(1,.06))
        rounded=kind in ("hook","brute","heavy")
        twist= (-primary)*(31+19*rounded)*(thrust-.56*coil)
        shift("Pelvis",primary*(.031*coil-.048*thrust),-.068*thrust,
              -.033-.061*kick*max(coil,0)+.023*thrust)
        rotate("Pelvis",7*thrust-6*coil,primary*8*coil,twist*.46)
        rotate("SpineLower",12*thrust+7*coil,-primary*5*thrust,twist*.26)
        rotate("SpineUpper",7*thrust,-primary*11*tail,twist*.23)
        rotate("Chest",9*thrust,primary*8*coil,twist*.23)
        rotate("Head",-13*thrust,-primary*6*tail,-twist*.36)
        feet={}
        for arm,sign in SIDES:
            lead=sign!=primary
            set_step=f(t,(0,.24),(wind,1),(end,1),(.98,.35),(1,.24))
            feet[arm]=((sign*(.207+.032*rounded),.017+(-.138 if lead else .093)*kick*set_step,
                        .091+(.006 if lead else .038)*max(thrust,0)+.024*sin(pi*set_step)**2),
                       0 if lead else -24*max(thrust,0))
        legs(feet)
        drawx=.51 if rounded else .35
        drawy=.12 if rounded else -.02
        drawz=1.28 if kind=="brute" else .93 if rounded else .98
        targetx=f(t,(0,.28),(wind,drawx),(hit,.10),(end,-.26 if rounded else .13),(1,.31))
        targety=f(t,(0,-.22),(wind,drawy),(hit,-extension),(end,-.41),(1,-.25))
        targetz=f(t,(0,.97),(wind,drawz),(hit,1.00),(end,.77 if kind=="brute" else .95),(1,1.0))
        other="R" if primary==1 else "L"
        hands({side:((primary*targetx,targety,targetz),(-primary*.15,-.94,-.13-.45*tail*rounded)),
               other:((-primary*(.30+.13*tail),-.22+.053*tail,1.01-.18*tail+.044*coil),
                      (primary*.08,-.76,-.58))})

    def social(t,state):
        accent=sin(pi*t)**2
        w=sin(2*pi*t)
        if state in ("combat_enter","combat_idle","idle_alert","attack_recovery"):
            amount={"combat_enter":f(t,(0,.10),(.63,.93),(1,1)),"combat_idle":1,
                    "idle_alert":.51,"attack_recovery":.84-.38*accent}[state]
            guard(t,amount)
            return
        if state in ("panic","fear","hesitation","surrender","hands_up","taunt","celebrate","confused","look_around"):
            stance(t,.54,.04,5 if state in ("fear","panic","hesitation") else -3)
            if state in ("surrender","hands_up"):
                h=1 if state=="hands_up" else f(t,(0,.16),(.27,.37),(.66,1),(1,1))
                hands({side:((sign*(.32+.17*h),-.18, .77+.66*h),
                              (sign*.18,-.33,.95)) for side,sign in SIDES})
                rotate("Head",-6+5*w,7*w,8)
            elif state in ("taunt","celebrate"):
                hands({"R":((-.40-.11*accent,-.28,1.01+.23*accent),(-.21,-.61,.78)),
                       "L":((.44,-.15,.88+.36*accent if state=="celebrate" else .87),(.31,-.51,.59))})
                rotate("Chest",-9*accent,9*w,-15*accent)
                rotate("Head",-9*accent,0,17*accent)
            else:
                h=.35+accent*(.63 if state=="panic" else .29)
                hands({side:((sign*(.34+.09*h),-.10-.16*h,.77+.38*h+.05*sign),
                              (sign*.16,-.54,.21)) for side,sign in SIDES})
                rotate("Head",10*accent,7*w,(-23 if state=="confused" else 28)*w)
            return
        if state in ("block","dodge_left","dodge_right","dodge_back"):
            stance(t,.44+accent*.54,.044,(-13 if state=="dodge_back" else 12)*accent)
            lateral=(1 if state.endswith("left") else -1 if state.endswith("right") else 0)
            shift("Pelvis",lateral*.13*accent,.13*accent if state=="dodge_back" else .015,-.09-.105*accent)
            rotate("Chest",12 if state=="block" else 7,lateral*25*accent,0)
            legs({side:((sign*.238+lateral*.09*accent,.018+sign*.058+.075*accent*(state=="dodge_back"),
                         .091+.034*accent*(sign==lateral)),0) for side,sign in SIDES})
            hands({side:((sign*(.26+.083*accent),-.24-.07*accent,1.02+.26*accent),
                          (sign*.17,-.37,.91)) for side,sign in SIDES})

    def localized(t,zone,side=1,hold=False):
        rise=f(t,(0,.13),(.23,1),(.47,.68),(.73,.38),(1,0))
        shield=f(t,(0,.16),(.25,.33),(.62,1),(1,1 if hold else .12))
        if hold:
            rise=.30+.07*sin(2*pi*t)
            shield=.94
        drop={"head":.033,"shoulder":.071,"arm":.054,"torso":.138,"leg":.145}[zone]
        stance(t,.71,.043,0,side)
        shift("Pelvis",side*.053*rise,.069*rise,-.028-drop*rise)
        rotate("Pelvis",13*rise,side*9*rise,-side*11*rise)
        rotate("SpineLower",26*rise if zone=="torso" else 8*rise,side*12*rise,13*side*rise)
        rotate("Chest",(-17 if zone=="head" else 6)*rise,side*18*rise,side*20*rise)
        rotate("Head",-20*rise if zone=="head" else 10*rise,-side*13*rise,-side*13*rise)
        poses={}
        for limb,sign in SIDES:
            current=Vector((sign*.36,-.22,.86))
            if sign!=side:
                target={"shoulder":(side*.13,-.25,1.11),"arm":(side*.15,-.26,.91),
                        "torso":(-.025,-.28,.96),"leg":(sign*.26,-.27,.73),"head":(sign*.22,-.27,1.31)}[zone]
                current=current.lerp(Vector(target),shield*.82)
            else:
                current.y += .10*rise
                current.z -= .085*rise
            poses[limb]=(current,(-sign*.10,-.66,-.48))
        hands(poses)
        leg=zone=="leg"
        legs({limb:((sign*.227,.015+sign*side*(.17*rise if leg else .057),
                     .091+(.095 if leg and sign==side else 0)*rise),
                    -15*rise if leg and sign==side else 0) for limb,sign in SIDES})

    def lose_balance(t,kind):
        accent=f(t,(0,.0),(.24,.74),(.49,1),(.78,.68),(1,.12))
        direction=1 if kind=="stagger" else -1
        gait(t*1.25,False,.48+.44*accent,(.58*direction,.40),direction*9*accent)
        shift("Pelvis",direction*.125*accent,.088*accent,-.085-.107*accent)
        rotate("SpineLower",23*accent,12*direction*accent,0)
        rotate("Chest",-22*accent,21*direction*accent,17*direction*accent)
        hands({side:((sign*(.38+.19*accent),-.13+.20*accent,.84+.24*accent),
                      (sign*.65,-.57,-.25)) for side,sign in SIDES})

    def low(t,kind):
        settle=f(t,(0,.0),(.28,.69),(.64,1),(1,1))
        if kind in ("collapse","sit_hurt"):
            shift("Pelvis",.057*settle,.29*settle,-.45*settle)
            rotate("Pelvis",25*settle,8*settle,-9*settle)
            rotate("SpineLower",19*settle,4*settle,9*settle)
            rotate("Head",12*settle,0,8*settle)
            legs({"L":((.25,-.46*settle,.091),16*settle),"R":((-.20,-.61*settle,.091),9*settle)})
            hands({"L":((.36,.21*settle,.63-.42*settle),(.2,.25,-.91)),
                   "R":((-.25,-.24*settle,.73-.32*settle),(-.2,-.89,-.27))})
        else:
            shift("Pelvis",.027*settle,.09*settle,-.25*settle)
            rotate("SpineLower",14*settle,0,7*settle)
            rotate("Head",-7*settle,2,7*settle)
            legs({"L":((.23,-.21*settle,.091),0),"R":((-.24,.26*settle,.091),-44*settle)})
            hands({"L":((.27,-.28*settle,.75-.18*settle),(0,-.6,-.7)),
                   "R":((-.29,.06,.65-.20*settle),(-.1,-.4,-.9))})

    def add(name,duration,pose):
        clip("npc_"+name,duration,pose)

    def neutral(t,style):
        weight=sin(2*pi*t)
        breath=sin(t*2*pi-.63)
        scan=f(t,(0,0),(.17,0),(.31,1),(.49,1),(.68,-.46),(.82,-.46),(1,0))
        depth,width,lean,asym,look={
            "brawler":(.26,.021,1.2,.51,3),"brute":(.39,.072,-3,-.24,2),
            "runner":(.40,.004,6,.83,4),"guard":(.17,.032,.6,-.26,13),
            "gunner":(.20,.016,-.9,-.72,7),"coward":(.48,.006,5,-.32,20),
        }[style]
        if style=="brawler":
            idle(t)
        stance(t,depth,width,lean,asym)
        rotate("Chest",3*depth+1.6*breath,-1.7*weight,4*asym+.13*look*scan)
        rotate("Neck",-1.6*breath,1.3*sin(2*pi*t-1.04),.21*look*scan)
        rotate("Head",-lean*.46-.8*breath,1.4*sin(2*pi*t-1.28),look*scan)
        arms={"brawler":(.390,.72,.10),"brute":(.444,.70,.09),"runner":(.344,.82,.22),
              "guard":(.375,.73,.11),"gunner":(.360,.74,.12),"coward":(.331,.81,.19)}
        width,height,reach=arms[style]
        hands({side:((sign*(width+.009*weight),-reach+.056*sign*asym,
                      height+.034*sign*asym+.007*sin(2*pi*t-sign*.54)),
                     (sign*.11,-.39-.22*depth,-.83)) for side,sign in SIDES})

    add("idle",2.53,lambda t:neutral(t,"brawler"))
    for style,duration in (("brute",3.1),("runner",1.84),("guard",2.84),("gunner",2.68),("coward",2.19)):
        add("idle_"+style,duration,lambda t:neutral(t,style))
    for name in WALKING:
        add(name,.72,lambda t:walk(t,name))
    add("turn",.48,lambda t:gait(t*.5,False,.53*sin(pi*t),(.50,-.8),35*sin(pi*t)))
    for name,duration in {"idle_alert":1.7,"combat_enter":.32,"combat_idle":1.8,"block":.47,
                          "dodge_left":.48,"dodge_right":.48,"dodge_back":.50,"attack_recovery":.33,
                          "fear":.59,"panic":.60,"surrender":.82,"hands_up":1.66,"hesitation":.57,
                          "taunt":.75,"celebrate":.97,"confused":.81,"look_around":1.21}.items():
        add(name,duration,lambda t:social(t,name))
    for name,duration,side,kind in [("punch_left",.57,"L","jab"),("punch_right",.59,"R","jab"),
            ("hook",.71,"R","hook"),("heavy_attack",.86,"L","heavy"),
            ("brute_smash",.98,"R","brute"),("runner_strike",.47,"L","quick")]:
        add(name,duration,lambda t:punch(t,side,kind))
    def combo(t):
        first=lambda: punch(min(1,t/.53),"L","quick")
        second=lambda: punch(max(0,(t-.41)/.59),"R","hook")
        if t<.41:
            first()
        elif t>.53:
            second()
        else:
            mix_poses(first,second,f(t,(.41,0),(.53,1)))

    add("combo",.98,combo)
    for name,duration in {"weapon_draw":.55,"weapon_idle":1.16,"aim":.29,"fire":.44,
                          "reload":.97,"weapon_lower":.43,"weapon_drop":.50}.items():
        add(name,duration,lambda t:weapon(t,name.removeprefix("weapon_")))
    for name,duration,zone,side,hold in [
        ("hit_shoulder_left",.53,"shoulder",1,False),("hit_shoulder_right",.54,"shoulder",-1,False),
        ("hit_arm_left",.48,"arm",1,False),("hit_arm_right",.49,"arm",-1,False),
        ("hit_torso",.61,"torso",1,False),("hit_leg_left",.63,"leg",1,False),
        ("hit_leg_right",.65,"leg",-1,False),("hit_head",.57,"head",1,False),
        ("hold_shoulder",1.14,"shoulder",1,True),("hold_arm",1.07,"arm",1,True),
        ("hold_torso",1.19,"torso",1,True)]:
        add(name,duration,lambda t:localized(t,zone,side,hold))
    for name,duration in [("stagger",.71),("stumble",.76),("lose_balance",.61)]:
        add(name,duration,lambda t:lose_balance(t,name))
    add("fall_forward",.67,lambda t:fall(t))
    add("fall_backward",.73,lambda t:fall(t,True))
    add("fall_sideways",.71,lambda t:(fall(t),rotate("Pelvis",22*t,68*t,12*t)))
    for name,duration in [("collapse",.97),("kneel",.86),("sit_hurt",1.16)]:
        add(name,duration,lambda t:low(t,name))
    add("get_up_front",1.13,lambda t:recover(t,False))
    add("get_up_back",1.28,lambda t:recover(t,True))
    add("get_up_slow",1.69,lambda t:recover(f(t,(0,0),(.23,.15),(.66,.65),(1,1)),False))
