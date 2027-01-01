extends RefCounted
## Bench-only, real elapsed wall-time governor. Keep the requested rate and
## all fixed ticks; slow the scheduling rate when the device cannot deliver
## them. A 4× request at 15 fps with 8 ticks/frame was only ~2× in reality.
const WINDOW_US:=1000000
const MAX_GAP_US:=1500000
const GOOD_WINDOWS:=8
const BAD_WINDOWS:=2
var requested:=1
var effective:=1
var begin_us:=0
var last_us:=0
var frames:=0
var ticks:=0
var simulated_s:=0.0
var script_us:=0
var good:=0
var bad:=0
var cooldown:=0
var last_fps:=0.0
var last_throughput:=0.0
var switches:=0

func reset(rate:int,at_us:int)->void:
	requested=clampi(rate,1,4)
	effective=requested
	good=0
	bad=0
	cooldown=0
	last_fps=0.0
	last_throughput=0.0
	switches=0
	_reset_window(at_us)

func _reset_window(at_us:int)->void:
	begin_us=at_us
	last_us=at_us
	frames=0
	ticks=0
	simulated_s=0.0
	script_us=0

func record_tick(delta:float,elapsed_us:int)->void:
	if requested<=1: return
	ticks+=1
	simulated_s+=delta
	script_us+=maxi(0,elapsed_us)

func frame(now_us:int,ticks_per_second:int)->int:
	if requested<=1: return 1
	if now_us<last_us or now_us-last_us>MAX_GAP_US:
		_reset_window(now_us)
		good=0
		bad=0
		return effective
	last_us=now_us
	frames+=1
	var duration:=now_us-begin_us
	if duration<WINDOW_US: return effective
	var seconds:=float(duration)/1000000.0
	last_fps=float(frames)/seconds
	last_throughput=simulated_s/seconds
	var busy:=float(script_us)/duration
	var tick_cost:=float(script_us)/maxi(1,ticks)
	# If workload is so high that 4× is not actually being delivered, allow
	# 3× or 2× to avoid starving rendering. A requested 4× isn't a guarantee.
	var overloaded:=last_throughput<float(effective)*0.84 or (last_fps<24.0 and busy>0.55)
	bad=bad+1 if overloaded else 0
	var faster:=effective+1
	var headroom:=last_fps>=48.0 and last_throughput>=float(effective)*0.94 and tick_cost*float(faster)*float(ticks_per_second)/maxi(1,effective)<480000.0
	good=good+1 if headroom else 0
	cooldown=maxi(0,cooldown-1)
	var next:=effective
	if bad>=BAD_WINDOWS and effective>1 and cooldown==0:
		# Do not select an arbitrary lower rate: use the measured achievable
		# sim rate, and leave a modest margin to draw responsive frames.
		var achieved:=maxi(1,floori(last_throughput+0.18))
		next=maxi(1,mini(effective-1,achieved))
	elif good>=GOOD_WINDOWS and effective<requested and cooldown==0:
		next=faster
	if next!=effective:
		effective=next
		switches+=1
		good=0
		bad=0
		cooldown=4
	_reset_window(now_us)
	return effective
