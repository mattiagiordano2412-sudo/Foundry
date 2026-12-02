"""A four-contact sprint for the existing player rig with no mesh replacement."""
from math import cos, sin, pi
from mathutils import Vector

def author_sprint(clip,rotate,shift,solve,legs,curve):
    def sprint(t):
        phase=t*2*pi
        rock=cos(2*phase-.42)
        transfer=sin(phase)
        shift("Pelvis",.029*transfer,.038*rock,-.237+.024*rock)
        rotate("Pelvis",35,-6*transfer,4*transfer)
        rotate("SpineLower",24+7*rock,6*transfer,-7*transfer)
        rotate("SpineUpper",13+5*rock,4*transfer,5*transfer)
        rotate("Chest",10-6*rock,-7*transfer,8*transfer)
        rotate("Neck",-31-6*rock,2*transfer,3*transfer)
        rotate("Head",-33+3*rock,-7*transfer,-4*transfer)

        def contact(p,duty,reach):
            if p<duty:
                u=p/duty
                return reach*(.5-u),0,0
            u=(p-duty)/(1-duty)
            stride=curve(u,[(0,-.5),(.27,-.28),(.73,.38),(1,.5)])
            return reach*stride,sin(pi*u)**1.25,u

        feet={}
        for side,sign in [("L",1),("R",-1)]:
            p=(t+(0 if sign==1 else .5))%1
            arc,lift,u=contact(p,.47,.68)
            feet[side]=((sign*(.21+.014*transfer),.24-arc,.089+.19*lift),-37*sin(pi*u) if lift else 20*curve(p/.47,[(0,1),(.4,0),(1,-1)]))
        legs(feet)
        for side,sign in [("L",1),("R",-1)]:
            p=(t+(.27 if sign==1 else .77))%1
            arc,lift,_=contact(p,.46,.54)
            wrist=Vector((sign*(.251+.03*lift),-.53-arc,.152+.191*lift))
            rotate("Clavicle_"+side,sign*6*transfer,sign*8*lift,sign*5*transfer)
            solve("UpperArm_"+side,"Forearm_"+side,"Hand_"+side,wrist,
                  (sign,.13,.30),(sign*.085,-.15-.44*lift,-.94+.49*lift))

    clip("hero_quadruped_sprint",.72,sprint)
