"""Optional IK posing handles for the editable .blend files."""
import bpy
from math import radians
from mathutils import Vector

def install(rig):
    for obj in bpy.context.selected_objects:
        obj.select_set(False)
    rig.select_set(True)
    bpy.context.view_layer.objects.active=rig
    bpy.ops.object.mode_set(mode="EDIT")
    edit=rig.data.edit_bones
    controls=[]
    for side,sign in (("L",1),("R",-1)):
        for end,pole in (("Foot",(.23*sign,-.56,.35)),("Hand",(.62*sign,.20,.83))):
            handle="CTRL_"+end+"_"+side
            hint="POLE_"+end+"_"+side
            for name,position in ((handle,edit[end+"_"+side].head.copy()),(hint,Vector(pole))):
                bone=edit.new(name)
                bone.head=position
                bone.tail=position+Vector((0,0,.115))
                bone.parent=edit["Root"]
                bone.use_deform=False
                controls.append(name)
    bpy.ops.object.mode_set(mode="OBJECT")
    handles=rig.data.collections.new("Pose controls")
    for name in controls:
        handles.assign(rig.data.bones[name])
        rig.data.bones[name].color.palette="THEME04" if name.startswith("CTRL") else "THEME03"
    for side, sign in (("L",1),("R",-1)):
        for end,joint in (("Foot","Shin"),("Hand","Forearm")):
            key=f"IK_{end}_{side}"
            rig[key]=0.0
            rig.id_properties_ui(key).update(min=0.0,max=1.0,description="0: baked and editable FK, 1: use the target and pole")
            bone=rig.pose.bones[joint+"_"+side]
            constraint=bone.constraints.new("IK")
            constraint.name="Editable two-bone IK"
            constraint.target=constraint.pole_target=rig
            constraint.subtarget=f"CTRL_{end}_{side}"
            constraint.pole_subtarget=f"POLE_{end}_{side}"
            constraint.chain_count=2
            constraint.use_stretch=False
            constraint.pole_angle=radians(-90*sign)
            bone.use_ik_limit_x=True
            bone.ik_min_x=radians(-150)
            bone.ik_max_x=radians(150)
            driver=constraint.driver_add("influence").driver
            driver.type="AVERAGE"
            variable=driver.variables.new()
            variable.name="ik_weight"
            variable.targets[0].id=rig
            variable.targets[0].data_path=f'["{key}"]'
    # Hide the handles by default to keep FK actions clear when opening the source.
    handles.is_visible=False
