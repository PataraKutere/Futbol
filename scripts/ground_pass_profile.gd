extends RefCounted
## 0.12.37 measured rolling-pass profile. The 0.12.14 reference remains locked.
## A ground pass starts rolling rather than sliding; shots, crosses and keeper
## distribution retain their original impulse and angular velocity.
const PROFILE_ID:="0.12.37-ground-pass"
const ROLL_CONSTANT:=1.35
const ROLL_LINEAR:=0.18
const MAX_SPEED:=23.0
const MIN_SPEED:=7.0

static func travel(speed:float, elapsed:float)->float:
 var v:=maxf(0.0,speed)
 var stop:=log(1.0+v*ROLL_LINEAR/ROLL_CONSTANT)/ROLL_LINEAR
 var t:=minf(maxf(0.0,elapsed),stop)
 var scale:float=(1.0-exp(-ROLL_LINEAR*t))/ROLL_LINEAR
 return maxf(0.0,(v+ROLL_CONSTANT/ROLL_LINEAR)*scale-ROLL_CONSTANT/ROLL_LINEAR*t)

static func time_for(distance:float,speed:float)->float:
 var target:=maxf(0.0,distance)
 if target<=0.01: return 0.0
 var v:=maxf(0.0,speed)
 var hi:=log(1.0+v*ROLL_LINEAR/ROLL_CONSTANT)/ROLL_LINEAR
 if travel(v,hi)<target: return 5.0
 var lo:=0.0
 # Only the initial bound needs a log. Midpoints are already before
 # stopping time, so reuse the same exact distance equation without
 # recomputing the stop bound for every interceptor/lead iteration.
 var coeff:=ROLL_CONSTANT/ROLL_LINEAR
 for i in range(12):
  var mid:float=(hi+lo)*0.5
  var scale:float=(1.0-exp(-ROLL_LINEAR*mid))/ROLL_LINEAR
  var traveled:float=maxf(0.0,(v+coeff)*scale-coeff*mid)
  if traveled<target: lo=mid
  else: hi=mid
 return (hi+lo)*0.5

static func speed_for(distance:float, quality:float=1.0)->float:
 var d:=maxf(distance,0.0)
 # Pass pace rather than a single maximum: short balls must remain controllable.
 var t:=clampf(0.28+d*0.052,0.35,2.7)
 var scale:float=(1.0-exp(-ROLL_LINEAR*t))/ROLL_LINEAR
 var requested:=((d+ROLL_CONSTANT/ROLL_LINEAR*t)/scale-ROLL_CONSTANT/ROLL_LINEAR)
 return clampf(requested*clampf(quality,0.90,1.15),MIN_SPEED,MAX_SPEED)

static func boot_contact(athlete:Vector3,facing:Vector3,athlete_velocity:Vector3,ball:Vector3,velocity:Vector3,dt:float)->bool:
 # A boot can reach toward the arriving ball, but not grab it from >1 m.
 # The actual previous physics-tick segment is admitted only if the ball
 # is still close; no future sweep and no physical position correction.
 var offset:=Vector3(ball.x-athlete.x,0,ball.z-athlete.z)
 if offset.length()>1.18: return false
 var axis:Vector3=(Vector3(facing.x,0,facing.z)*0.25+offset.normalized()*0.75).normalized()
 var boot:=axis*0.36
 var relative:=velocity-athlete_velocity
 var prev:=offset-Vector3(relative.x,0,relative.z)*clampf(dt,0.0,1.0/60.0)
 var nearest:=Geometry3D.get_closest_point_to_segment(boot,prev,offset)
 return nearest.distance_to(boot)<=0.60 and offset.distance_to(boot)<=0.80

static func edge_speed(distance:float,arrival:float)->float:
 # Solve v^2 = u^2 + 2*a*d using mean-speed rolling drag. This cap is
 # activated only for outward passes ending close to a pitch boundary.
 var launch:=sqrt(arrival*arrival+2.0*ROLL_CONSTANT*distance)
 for iteration in range(3):
  var decel:=ROLL_CONSTANT+ROLL_LINEAR*(arrival+launch)*0.5
  launch=sqrt(arrival*arrival+2.0*decel*distance)
 return launch
