extends RefCounted
## Original open-play technique profiles. The normal/AI tuning is unchanged.
const Delivery=preload("res://scripts/delivery_engine.gd")
const Tuning=preload("res://scripts/match_tuning.gd")
const SkillEffects=preload("res://scripts/player_skill_effects.gd")
const POWER_STYLE:="POWER"
const POWER_WINDUP_TICKS:=24
const POWER_MAX_SPEED:=30.8

# Use the actual career shot rating, not the old capped hard-shot bonus.
# A novice still gets a useful powerful strike; mastery never plateaus
# at the mid-career cap. Charge and imperfect contact reduce that ceiling.
static func progression_power_speed(charge:float,skill:float,weight:float)->float:
	var skill_ceiling:=lerpf(25.3,30.0,1.0-SkillEffects.weakness(skill))
	skill_ceiling+=0.8*SkillEffects.mastery(skill)
	return clampf(skill_ceiling*lerpf(0.91,1.0,clampf(charge,0.0,1.0))*clampf(weight,0.0,1.0),Tuning.SHOT_MIN,POWER_MAX_SPEED)

static func profile(style:String,power:float,skill:float,weight:float,distance:float,height:float,speed:float,loft:float,foot:int,contact_factor:float,damping:float)->Dictionary:
	var spin:=0.0
	var offset:=0.0
	var range_m:=clampf(distance,1.0,45.0)
	var signed_foot:=1.0 if foot==1 else -1.0
	match style:
		"PLASE","DIŞ":
			# Right foot: inside bends left, outside bends right. A left
			# foot naturally mirrors both. Counter-aim gives the visible
			# outward-then-inward arc, not a straight shot at the post.
			spin=(1.0 if style=="PLASE" else -1.0)*signed_foot*lerpf(6.5,9.0,power)
			speed*=0.86 if style=="PLASE" else 0.94
			var flight:=clampf(Delivery.air_seconds(range_m,maxf(speed*contact_factor,5.0),damping),0.32,1.65)
			loft=clampf(Delivery.loft_for_height(lerpf(0.85,1.55,power)-height,flight,damping),3.0,9.0)
			# Integrate the exact same free-flight step as the ball.
			# Rotate the launch ray inversely to accumulated displacement.
			var position:=Vector3(0,height,0)
			var velocity:=Vector3(0,loft,-speed*contact_factor)
			var curl:=spin
			const DT:=1.0/60.0
			for tick in range(ceili(flight/DT)):
				velocity=Delivery.flight_step(velocity,curl,DT,damping,true)
				position+=velocity*DT
				curl=move_toward(curl,0.0,DT*1.8)
				if position.y<Tuning.BALL_RADIUS: break
			var displacement:=Vector3(position.x,0,position.z)
			if displacement.length()>0.1:
				offset=clampf(displacement.normalized().signed_angle_to(Vector3.FORWARD,Vector3.UP),-deg_to_rad(19.0),deg_to_rad(19.0))
		"AŞIRT":
			# A chip must already be descending at the target; distance
			# sets horizontal speed, charge changes the height/flight time.
			var time:=clampf(1.32+range_m*0.016+power*0.28,1.35,2.30)
			time=clampf(time*SkillEffects.delivery_time_scale(skill),1.30,2.45)
			speed=clampf(Delivery.launch_for_distance(range_m,time,damping)/maxf(contact_factor,0.8),2.7,23.0)
			loft=clampf(Delivery.loft_for_height(0.60-height,time,damping),6.4,13.3)
		POWER_STYLE:
			# Additional speed is technique-specific. No global ball or
			# AI balance change. A long plant/backswing exposes the ball.
			speed=progression_power_speed(power,skill,weight)
			loft=clampf(0.55+power*0.70,0.55,1.25)
	return {"speed":speed,"lift":loft,"spin":spin,"offset":offset}
