"""A low, asymmetrical gallop and its takeoff and landing on the existing rig."""
from math import sin, pi

SIDES = (("L", 1), ("R", -1))


def author_sprint(clip, rotate, shift, solve, legs, curve, gait, mix_poses, air):
    def gallop(t, flight=0.0):
        t %= 1.0
        roll = sin(t*2*pi)
        load = curve(t, [(0,1),(.18,.48),(.34,-.21),(.48,.62),(.66,1),(.82,.45),(1,1)])
        bound = curve(t, [(0,-.52),(.18,-.21),(.29,.83),(.42,.49),(.64,-.42),(.76,.90),(1,-.52)])
        shift("Pelvis",.022*roll,-.020+.068*load,-.211+.065*bound+.025*flight)
        rotate("Pelvis",53+10*load-19*flight,-4*roll,5*roll)
        rotate("SpineLower",16+8*load,4*roll,-6*roll)
        rotate("SpineUpper",12-9*bound,5*roll,4*roll)
        rotate("Chest",9-8*bound,-7*roll,4*roll)
        rotate("Neck",-36-5*load,2*roll,3*roll)
        rotate("Head",-52+7*bound,-6*roll,-4*roll)

        def stride(p, duty, distance):
            if p<duty:
                u=p/duty
                return distance*(.5-u),0.0
            u=(p-duty)/(1-duty)
            advance=curve(u,[(0,-.5),(.18,-.53),(.47,-.15),(.79,.40),(1,.5)])
            lift=curve(u,[(0,0),(.20,.72),(.49,1),(.80,.48),(1,0)])
            return distance*advance,lift

        feet = {}
        for i,(side,sign) in enumerate(SIDES):
            p=(t+(.53,.65)[i])%1
            arc,lift=stride(p,.29,.69)
            push=curve(p,[(0,17),(.11,0),(.29,-30),(.52,-38),(.80,12),(1,17)])
            feet[side]=((sign*(.195+.015*roll),.23-arc+.07*flight,.091+.21*lift+max(0,-push)*.0015+.11*flight),push)
        legs(feet)
        for i,(side,sign) in enumerate(SIDES):
            p=(t+(.08,.24)[i])%1
            arc,lift=stride(p,.30,.57)
            wrist=(sign*(.263+.038*lift),-.515-arc-.093*flight,.107+.235*lift+.23*flight)
            rotate("Clavicle_"+side,-8*load,sign*(6*lift+2*flight),sign*4*roll)
            solve("UpperArm_"+side,"Forearm_"+side,"Hand_"+side,wrist,
                  (sign*.58,.64,.34),(sign*.12,-.66+.23*lift,-.71+.20*flight))

    def transition(t):
        lean=curve(t,[(0,0),(.17,.14),(.40,.47),(.68,.92),(1,1)])
        sweep=curve(t,[(0,.36),(.38,.45),(.71,.74),(1,.94)])
        mix_poses(lambda:gait(.50+t*.42,True),lambda:gallop(sweep),lean)
        gather=curve(t,[(0,0),(.17,.22),(.44,1),(.72,.60),(1,0)])
        rotate("Chest",18+29*gather,-5*gather,5*gather*(1-t))
        rotate("Head",-19-39*gather,3*gather,0)
        if gather>.01:
            for i,(side,sign) in enumerate(SIDES):
                lead=curve(t,[(0,0),(.27,.18),(.66,1 if i==0 else .60),(1,.98)])
                solve("UpperArm_"+side,"Forearm_"+side,"Hand_"+side,
                      (sign*(.306-.039*lead),-.37-.45*lead,.64-.525*lead),
                      (sign*.58,.64,.34),(sign*.12,-.57,-.72))

    def fast_biped(t):
        gait(t,True,1.06)
        wave=sin(t*2*pi)
        rotate("Chest",14,3*wave,7*wave)
        rotate("Head",-23,1.4*wave,-4*wave)

    clip("hero_quadruped_sprint",.72,gallop)
    clip("bipedal_sprint_loop",.72,fast_biped)
    clip("bipedal_to_feral_transition",.43,transition)
    clip("feral_to_bipedal_run",.27,lambda t:mix_poses(lambda:gallop(.11+t*.63),lambda:fast_biped(t*.59),t*t*(3-2*t)))
    clip("feral_sprint_stop",.35,lambda t:mix_poses(lambda:gallop(.69+t*.70),lambda:gait(.49+t*.37,False,1-t),t*t*(3-2*t)))
    clip("jump_run",.19,lambda t:mix_poses(lambda:gait(.20+t*.30,True),
                                           lambda:air(t,"takeoff"),curve(t,[(0,.05),(.48,.62),(1,1)])))
    clip("feral_jump_takeoff",.16,lambda t:gallop(.61+t*.18,t*t*.92))
    clip("feral_jump_airborne",.33,lambda t:gallop(.79+t*.16,curve(t,[(0,.92),(.5,1),(1,.81)])))
    clip("feral_jump_fall",.29,lambda t:gallop(.95+t*.17,.81-.66*t))
    clip("feral_jump_landing",.29,lambda t:gallop(.12+t*.36,.15*(1-t)))
