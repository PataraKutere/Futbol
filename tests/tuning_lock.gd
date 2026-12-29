extends SceneTree
const T=preload("res://scripts/match_tuning.gd")
const Ball=preload("res://scripts/football.gd")
const BASE_SHA256:="a0484e2a77995e921305859236d666045b2bce19d6a74fdbe68ec55e2770417b"
var failures:=0
var checks:=0
func _initialize()->void:
	check(T.PROFILE_ID=="0.12.14-reference","reference ID")
	check(FileAccess.get_sha256("res://scripts/match_tuning.gd")==BASE_SHA256,"tuning content locked; intentional balance needs an explicit profile revision")
	for d in [0.0,5.0,12.0,20.0,42.0,55.0]:
		for q in [0.80,1.0,1.3]:
			var arriving:=lerpf(5.5,11.0,smoothstep(12.0,42.0,d))
			var expected:=clampf(sqrt(4.6*d+arriving*arriving)*clampf(q,0.90,1.15),7.0,23.0)
			check(is_equal_approx(T.pass_speed(d,q),expected),"pass baseline")
	for power in [0.0,0.5,1.0]:
		for q in [0.8,1.0,1.2]:
			check(is_equal_approx(T.shot_speed(power,q),clampf(lerpf(17.0,28.5,power)*q,12,29)),"shot baseline")
	check(T.keeper_depth(Vector3(0,0,50),-1.0)==48.85,"keeper steps forward near goal")
	check(is_equal_approx(T.keeper_depth(Vector3(0,0,0),-1.0),50.5),"keeper baseline deep position")
	check(T.KEEPER_REACT_TIME==0.30 and T.KEEPER_SAVE_TIME==0.38 and T.KEEPER_DIVE_EXTENSION==0.18,"keeper reaction window")
	check(Ball.RADIUS==0.11 and Ball.MASS==0.43 and Ball.GROUND_DRAG==1.35 and Ball.AIR_DRAG==0.012 and Ball.MAX_SPEED==31.0,"rigid body baseline")
	print("TUNING_LOCK ",checks-failures,"/",checks)
	quit(0 if failures==0 else 1)
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(label)
