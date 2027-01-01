extends RefCounted
# A presser can approach a genuinely exposed side of the rolling ball
# without running through the carrier. This is a positioning option, never
# a claim, collision, foul, tackle start, or event count.
static func station(defender:Vector3,carrier:Vector3,carrier_velocity:Vector3,carrier_facing:Vector3,ball:Vector3,ball_velocity:Vector3)->Vector3:
 var origin:=Vector3(defender.x,0,defender.z)
 var body:=Vector3(carrier.x,0,carrier.z)
 var rolling:=Vector3(ball.x,0,ball.z)
 var gap:=rolling.distance_to(origin)
 if ball.y>0.35 or gap<0.85 or gap>3.1: return Vector3.INF
 var facing:=Vector3(carrier_facing.x,0,carrier_facing.z).normalized()
 if (origin-body).normalized().dot(facing)<-0.28: return Vector3.INF
 var future_body:=body+Vector3(carrier_velocity.x,0,carrier_velocity.z)*0.12
 var future_ball:=rolling+(Vector3(ball_velocity.x,0,ball_velocity.z)*0.12).limit_length(1.0)
 var approach:=(future_ball-origin).normalized()
 if approach.length_squared()<0.5: return Vector3.INF
 # Stop a reaching foot away from the ball instead of aiming the defender
 # capsule at the attacker's centre.
 var lateral:=facing.cross(Vector3.UP).normalized()
 var flank:=signf((origin-future_body).dot(lateral))
 if absf(flank)<0.5: return Vector3.INF
 var point:=future_ball+lateral*flank*0.52
 if absf(point.x)>33.6 or absf(point.z)>51.5: return Vector3.INF
 if point.distance_to(future_body)<0.72: return Vector3.INF
 if Geometry3D.get_closest_point_to_segment(body,origin,point).distance_to(body)<0.72: return Vector3.INF
 if Geometry3D.get_closest_point_to_segment(future_body,origin,point).distance_to(future_body)<0.72: return Vector3.INF
 return point
