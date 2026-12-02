"""A four-contact sprint for the existing player rig with no mesh replacement."""
from math import sin, pi
from mathutils import Vector

def author_sprint(clip,rotate,shift,solve,legs,curve):
    def sprint(t):
        phase=t*2*pi
        beat=(t*2+.54)%1
        transfer=sin(phase)
        load=curve(beat,[(0,.62),(.16,1),(.42,.78),(.58,.41),(.76,-.28),(1,.62)])
        lift=curve(beat,[(0,.02),(.19,-.68),(.50,-.64),(.66,.27),(.80,.73),(1,.02)])
        # Tilt from the pelvis before the reach. An upright pelvis keeps the
        # shoulders above the arm's maximum span, even with IK at full stretch.
        shift("Pelvis",.022*transfer,-.014+.025*load,-.219+.023*lift)
        rotate("Pelvis",56+5*load,-4*transfer,4*transfer)
        rotate("SpineLower",15+6*load,4*transfer,-5*transfer)
        rotate("SpineUpper",11-4*lift,6*transfer,6*transfer)
        rotate("Chest",8-6*lift,-8*transfer,5*transfer)
        rotate("Neck",-34-4*load,2*transfer,3*transfer)
        rotate("Head",-49+4*lift,-5*transfer,-4*transfer)

        def contact(p,duty,reach,forelimb=False):
            if p<duty:
                u=p/duty
                stride=curve(u,[(0,.5),(.18,.39),(.63,-.31),(1,-.5)]) if forelimb else .5-u
                return reach*stride,0,0
            u=(p-duty)/(1-duty)
            stride=curve(u,[(0,-.5),(.16,-.54),(.47,-.22),(.78,.38),(1,.5)])
            clearance=curve(u,[(0,0),(.19,.62),(.43,1),(.73,.67),(1,0)])
            return reach*stride,clearance,u

        feet={}
        for side,sign in [("L",1),("R",-1)]:
            p=(t+(0 if sign==1 else .5))%1
            arc,clearance,u=contact(p,.46,.70)
            pitch=curve(u,[(0,-31),(.28,-42),(.69,6),(1,16)]) if p>=.46 else curve(p/.46,[(0,16),(.30,0),(.70,-5),(1,-31)])
            feet[side]=((sign*(.199+.015*transfer),.245-arc,.091+.18*clearance+max(0,-pitch)*.002),pitch)
        legs(feet)
        for side,sign in [("L",1),("R",-1)]:
            p=(t+(.27 if sign==1 else .77))%1
            arc,clearance,_=contact(p,.44,.43,True)
            landing=curve(p/.44,[(0,1),(.26,0),(.73,0),(1,.34)]) if p<.44 else .34+.34*clearance
            wrist=Vector((sign*(.247+.034*clearance),-.509-arc,.109+.211*clearance+.014*landing))
            rotate("Clavicle_"+side,sign*5*transfer-5*load,sign*8*clearance,sign*4*transfer)
            solve("UpperArm_"+side,"Forearm_"+side,"Hand_"+side,wrist,
                  (sign*.51,.64,.28),(sign*.115,-.69+.38*clearance,-.68-.14*landing))

    clip("hero_quadruped_sprint",.72,sprint)
