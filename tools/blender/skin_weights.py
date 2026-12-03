"""Assign ownership before spreading weights within each articulated body part."""
import numpy as np

from character_volumes import character_regions, merge, smoothstep


def point_weights(positions, edges, specs, names, *, player=False):
    x, y, z = positions.T
    torso, arms, legs, head = character_regions(x, y, z, player=player)
    core = merge(merge(torso, legs[0], .094), legs[1], .094)
    arm_masks = []
    leg_masks = []
    hip_width = .038+.121*smoothstep(.35,.565,z)
    arm_span = .036+.048*smoothstep(.912,1.075,z)
    for index, arm in enumerate(arms):
        side = 1 if index == 0 else -1
        arm_masks.append(smoothstep(-arm_span, arm_span, np.minimum(core, head)-arm) *
                         smoothstep(.08, .24, x*side) * (1-smoothstep(1.13, 1.24, z)))
        leg_masks.append((1-smoothstep(.421,.713,z))*smoothstep(0,hip_width,x*side))
    total_arms = np.clip(arm_masks[0]+arm_masks[1], 0, 1)
    leg_masks = [mask*(1-total_arms) for mask in leg_masks]
    torso_mask = 1-total_arms-leg_masks[0]-leg_masks[1]

    # Normalize within each family, then mix their shares at the real joints.
    # An arm and the flank can sit very close in rest without sharing bones.
    scores = np.zeros((len(positions), len(names)))
    for index, name in enumerate(names):
        start, end, _, _ = specs[name]
        start, end = np.array(start), np.array(end)
        axis = end-start
        along = np.clip((positions-start)@axis/(axis@axis), .05, .95)
        distance = np.linalg.norm(positions-start-along[:, None]*axis, axis=1)
        sigma = .089 if name in ("Pelvis","SpineLower","SpineUpper","Chest","Neck","Head") else .073
        scores[:, index] = np.exp(-(distance/sigma)**2)
        if name == "Head":
            scores[:, index] *= smoothstep(1.150, 1.252, z)*2.5
        elif name == "Neck":
            scores[:, index] *= smoothstep(1.029, 1.19, z)*(1-smoothstep(1.23,1.32,z))
        elif name.startswith("Clavicle"):
            scores[:, index] *= smoothstep(.93,1.10,z)
        elif name.startswith("Forearm"):
            scores[:, index] *= 1-smoothstep(.86,.99,z)
        elif name.startswith("Hand"):
            scores[:, index] *= 1-smoothstep(.72,.86,z)

    weights = np.zeros_like(scores)
    families = [
        (("Pelvis","SpineLower","SpineUpper","Chest","Neck","Head"), torso_mask),
    ]
    for index, side in enumerate(("L", "R")):
        families.extend([
            (tuple(part+"_"+side for part in ("Clavicle","UpperArm","Forearm","Hand")), arm_masks[index]),
            (tuple(part+"_"+side for part in ("Thigh","Shin","Foot")), leg_masks[index]),
        ])
    strict_head = z>1.281
    for family, ownership in families:
        indices = [names.index(name) for name in family]
        values = scores[:,indices]
        weights[:,indices] = ownership[:,None]*values/np.maximum(values.sum(axis=1,keepdims=True),1e-50)
    head_index = names.index("Head")
    weights[strict_head] = 0
    weights[strict_head, head_index] = 1

    source = np.r_[edges[:,0],edges[:,1]]
    destination = np.r_[edges[:,1],edges[:,0]]
    count = np.bincount(destination,minlength=len(positions))[:,None]
    allowed = np.ones_like(weights)
    for family, ownership in families:
        indices = [names.index(name) for name in family]
        allowed[:,indices] = smoothstep(0,.028,ownership)[:,None]
    for _ in range(10):
        nearby = np.zeros_like(weights)
        np.add.at(nearby,destination,weights[source])
        weights = (.56*weights+.44*nearby/np.maximum(count,1))*allowed
        weights /= np.maximum(weights.sum(axis=1,keepdims=True),1e-50)
        weights[strict_head] = 0
        weights[strict_head,head_index] = 1
    return weights


def refine_arm_weights(positions, weights, specs, names):
    """Blend the protagonist’s elbow and palm weights along the limb axes."""
    for side, sign in (("L", 1), ("R", -1)):
        upper, lower, hand = (names.index(part+"_"+side) for part in ("UpperArm", "Forearm", "Hand"))
        shoulder, elbow = map(np.array, specs["UpperArm_"+side][:2])
        wrist = np.array(specs["Hand_"+side][0])
        arm_axis = (wrist-shoulder) / np.linalg.norm(wrist-shoulder)
        forearm_axis = (wrist-elbow) / np.linalg.norm(wrist-elbow)
        elbow_distance = (positions-elbow) @ arm_axis
        wrist_distance = (positions-wrist) @ forearm_axis
        ownership = weights[:, upper]+weights[:, lower]+weights[:, hand]
        local = smoothstep(.60,.97,ownership)*smoothstep(.21,.32,sign*positions[:, 0])
        local *= 1-smoothstep(.909,.987,positions[:, 2])
        arm = smoothstep(-.093,.082,elbow_distance)
        fist = smoothstep(-.041,.037,wrist_distance)
        for index, share in ((upper,1-arm), (lower,arm*(1-fist)), (hand,arm*fist)):
            weights[:, index] += local*(ownership*share-weights[:, index])
