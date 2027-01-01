extends RefCounted
## Frame pacing policy. Explicitly opt-in, no physics, save writes or FPS changes.
const WINDOW_US:=2000000
const COOLDOWN_US:=10000000
var target_fps:int
var baseline_msaa:bool
var level:=0
var switches:=0
var elapsed_us:=0
var total_us:=0
var frames:=0
var late_frames:=0
var bad_windows:=0
var good_windows:=0
var severe_windows:=0

func _init(cap:int=60,msaa:bool=false)->void:
	target_fps=cap if cap in [60,90,120] else 60
	baseline_msaa=msaa

func reset_window()->void:
	elapsed_us=0
	total_us=0
	frames=0
	late_frames=0
	bad_windows=0
	good_windows=0
	severe_windows=0

func sample(us:int)->bool:
	# Ignore background/resume intervals; callers also reset on focus changes.
	if us<=0 or us>1000000:
		reset_window()
		return false
	elapsed_us+=us
	total_us+=us
	frames+=1
	var budget:=1000000.0/target_fps
	if us>budget*1.20: late_frames+=1
	if total_us<WINDOW_US: return false
	var late:=float(late_frames)/frames
	var pacing:=float(total_us)/frames/budget
	var bad:=late>0.20 and pacing>1.12
	var good:=late<0.025 and pacing<=1.04
	bad_windows=bad_windows+1 if bad else 0
	good_windows=good_windows+1 if good else 0
	severe_windows=severe_windows+1 if late>0.50 and pacing>1.42 else 0
	total_us=0
	frames=0
	late_frames=0
	if elapsed_us<COOLDOWN_US: return false
	var normal_limit:=2 if baseline_msaa else 1
	var max_level:=normal_limit+1 if severe_windows>=3 else normal_limit
	var next:=level
	if bad_windows>=3 and level<max_level: next=mini(max_level,level+1)
	elif good_windows>=8: next=maxi(0,level-1)
	if next==level: return false
	level=next
	switches+=1
	reset_window()
	return true

func apply(viewport:Viewport)->void:
	viewport.msaa_3d=Viewport.MSAA_2X if baseline_msaa and level==0 else Viewport.MSAA_DISABLED
	var normal_limit:=2 if baseline_msaa else 1
	viewport.scaling_3d_scale=0.72 if level>normal_limit else (0.85 if level==normal_limit else 1.0)

func restore(viewport:Viewport)->void:
	level=0
	apply(viewport)
