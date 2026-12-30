"""Generate original, silent 8-count additive animation. No extracted game assets."""
import json, math
from pathlib import Path
FPS=20; FRAMES=81; PERIOD=4.0
def quaternion(axis, angle):
    half=angle/2
    s=math.sin(half)
    return [round(axis[0]*s,8),round(axis[1]*s,8),round(axis[2]*s,8),round(math.cos(half),8)]
def track(name, axis, function):
    return {"bone":name,"kind":"boneRotation","keyframes":[quaternion(axis,function((i/(FRAMES-1))*2*math.pi)) for i in range(FRAMES)]}
# Mirrored lateral step, alternating knee flexion, linked-arm silhouette,
# shared eight-count phase. Bone-local axes remain provisional until live calibration.
tracks=[
    track("skel_pelvis",(0,1,0),lambda p: .078*math.sin(2*p)),
    track("skel_spine2",(0,1,0),lambda p: -.06*math.sin(2*p)),
    track("skel_l_thigh",(0,1,0),lambda p: .13+.17*math.sin(2*p)),
    track("skel_r_thigh",(0,1,0),lambda p: -.13+.17*math.sin(2*p)),
    track("skel_l_calf",(1,0,0),lambda p: .22*max(0,math.sin(4*p))),
    track("skel_r_calf",(1,0,0),lambda p: .22*max(0,-math.sin(4*p))),
    track("skel_l_foot",(1,0,0),lambda p: -.09*max(0,math.sin(4*p))),
    track("skel_r_foot",(1,0,0),lambda p: -.09*max(0,-math.sin(4*p))),
    track("skel_l_upperarm",(0,0,1),lambda p: -.67+.10*math.sin(4*p)),
    track("skel_r_upperarm",(0,0,1),lambda p: .67-.10*math.sin(4*p)),
    track("skel_l_forearm",(0,0,1),lambda p: -.12+.035*math.sin(4*p)),
    track("skel_r_forearm",(0,0,1),lambda p: .12-.035*math.sin(4*p)),
]
spec={"dict":"hora_vice_city","fps":FPS,"clips":[{"name":"hora_opt_in","frames":FRAMES,"tracks":tracks}]}
Path(__file__).with_name("hora_vice_city.vanim.json").write_text(json.dumps(spec,indent=2)+"\n")
