extends Node3D

const Player = preload("res://scripts/player.gd")
const Profile = preload("res://scripts/profile.gd")
const Career = preload("res://scripts/career.gd")
const League = preload("res://scripts/league.gd")
const Controls = preload("res://scripts/controls.gd")
const Football = preload("res://scripts/football.gd")
const Delivery=preload("res://scripts/delivery_engine.gd")
const Tuning=preload("res://scripts/match_tuning.gd")
const Balance=preload("res://scripts/match_balance.gd")
const TeamAI=preload("res://scripts/team_tactical_ai.gd")
const TacticalEvolution=preload("res://scripts/match_tactical_evolution.gd")
const MatchReplay=preload("res://scripts/match_replay.gd")
const PlayerMatchAnalysis=preload("res://scripts/player_match_analysis.gd")
var player_match_analysis:Dictionary=PlayerMatchAnalysis.fresh()
var analysis_team_partial:=false
var analysis_team_names:Array[String]=["MAV","KIR"]
# Small observation-only counters for actual awarded decisions, not the
# diagnostic logger (normally disabled on phone). Never feed simulation.
var analysis_team_events:Dictionary={"throw_awarded":[0,0],"corner_awarded":[0,0],"foul_awarded":[0,0],"offside_calls":[0,0],"penalties":[0,0]}
var match_replay:Node3D
const KeeperBalance=preload("res://scripts/keeper_balance.gd")
const Discipline=preload("res://scripts/match_discipline.gd")
const CentralShotGeometry=preload("res://scripts/central_shot_geometry.gd")
const BoundaryBalance=preload("res://scripts/boundary_balance.gd")
const FirstTouch=preload("res://scripts/first_touch_balance.gd")
const ContactFeel=preload("res://scripts/player_contact_feel.gd")
const SkillEffects=preload("res://scripts/player_skill_effects.gd")
const PassAssist=preload("res://scripts/pass_assist_020.gd")
const FirstTouchLab=preload("res://scripts/first_touch_lab.gd")
const MatchDuration=preload("res://scripts/match_duration.gd")
const ControlPreferences=preload("res://scripts/control_preferences.gd")
const StadiumAtmosphere=preload("res://scripts/stadium_atmosphere.gd")
const StadiumCameraClearance=preload("res://scripts/stadium_camera_clearance.gd")
const FieldCameraComposition=preload("res://scripts/field_camera_composition.gd")
var atmosphere_mode:String="day"
var stadium_atmosphere:Node3D
# Scene variants may use the original neutral bowl. The career match scene
# always leaves this enabled; no career data or gameplay setting is changed.
@export var stadium_venue_profiles_enabled:=true
var match_duration_seconds:int=MatchDuration.DEFAULT_SECONDS
var experimental_first_touch:=false
const Landing=preload("res://scripts/landing_indicator.gd")
const SetPieceTarget=preload("res://scripts/set_piece_target.gd")
const SetPieceRuns=preload("res://scripts/set_piece_runs.gd")
const AISetPiece=preload("res://scripts/ai_set_piece.gd")
const ClubKits=preload("res://scripts/club_kits.gd")
const SceneLoading=preload("res://scripts/scene_loading.gd")
const ShotTechnique=preload("res://scripts/shot_technique.gd")
const HALF_X := 34.0
const HALF_Z := 52.5
var players: Array[CharacterBody3D] = []
# Stable 22 slots remain intact for saves. Only active roster participates
# in all physical, tactical, rule and restart selection paths.
var active_roster:Array[CharacterBody3D]=[]
# Preserve global slot order in the two reusable live side lists. Unlike
# a spatial or tick cache, these contain only references: position,
# velocity and capabilities are fresh for every individual query.
var active_side_zero:Array[CharacterBody3D]=[]
var active_side_one:Array[CharacterBody3D]=[]
var discipline_yellow_totals:Array[int]=[0,0]
var discipline_red_totals:Array[int]=[0,0]
var user_dismissed:=false
var match_abandoned_by_discipline:=false

# Enabled only in the separate LAN scene. Career never enters this path.
var lan_mode:=false
var lan_remote_player:CharacterBody3D
var lan_duration_seconds:=240
var lan_team_ids:Array[String]=["",""]
var lan_team_colors:Array[Color]=[Color("#244eae"),Color("#ac353b")]
func manual_actor(p:CharacterBody3D)->bool:
	return p==user or (lan_mode and is_instance_valid(lan_remote_player) and p==lan_remote_player)

func rebuild_active_roster()->void:
	active_roster.clear()
	active_side_zero.clear()
	active_side_one.clear()
	for p in players:
		if is_instance_valid(p) and not p.discipline_dismissed:
			active_roster.append(p)
			if p.team==0: active_side_zero.append(p)
			else: active_side_one.append(p)

func side_roster(team:int)->Array[CharacterBody3D]:
	return active_side_zero if team==0 else active_side_one

func active_team_count(team:int)->int:
	if team not in [0,1]: return 0
	return side_roster(team).size()

func team_keeper(team:int)->CharacterBody3D:
	if team not in [0,1]: return null
	for p in side_roster(team):
		if p.is_keeper: return p
	return null

func appoint_replacement_keeper(team:int)->CharacterBody3D:
	var current:=team_keeper(team)
	if is_instance_valid(current): return current
	var replacement:CharacterBody3D
	var best:=INF
	var goal:=Vector3(0,0,52.5 if team==0 else -52.5)
	for p in active_roster:
		if p.team!=team: continue
		var dist:=flat(p.position-goal).length_squared()
		if dist<best:
			best=dist
			replacement=p
	if is_instance_valid(replacement):
		replacement.set_match_keeper(true)
		keeper_contact_latched[team]=false
		keeper_contact_index[team]=0
	return replacement

func dismiss_player(p:CharacterBody3D)->void:
	if not is_instance_valid(p) or p.discipline_dismissed: return
	var keeper:bool=p.is_keeper
	p.set_match_dismissed(true)
	active_roster.erase(p)
	if p.team==0: active_side_zero.erase(p)
	else: active_side_one.erase(p)
	flagged.erase(p)
	if carrier==p: carrier=null
	if intended_receiver==p: intended_receiver=null
	if release_player==p: release_player=null
	if last_kicker==p: last_kicker=null
	if assisted_player==p: assisted_player=null
	ai_targets.clear()
	tactical_marks.clear()
	tactical_runs.clear()
	tactical_help.clear()
	tactical_help_tick=-100
	tactical_plan_tick=-100
	central_shot_deferrals.erase(p)
	if not pending_kick.is_empty() and (pending_kick.actor==p or pending_kick.receiver==p): cancel_kick_windup()
	if touch_settle_owner==p: touch_settle_owner=null
	if slide_target==p: slide_target=null
	if loose_pass_runner==p: loose_pass_runner=null
	if is_instance_valid(set_piece_runs): set_piece_runs.clear()
	if p==user:
		user_dismissed=true
		on_field=false
		controls.clear_input()
		controls.mode=1
		previous_mode=-1
	if keeper:
		p.set_match_keeper(false)
		appoint_replacement_keeper(p.team)
	if active_team_count(p.team)<Discipline.MINIMUM_PLAYERS:
		match_abandoned_by_discipline=true
		if rate!=1 and not on_field: bench_speed(1)
		if is_instance_valid(speed_button): speed_button.hide()
		finished=true
		controls.status="Maç tatil edildi • Takım 7 oyuncunun altında"
		ball.freeze=true
		sounds.set_stoppage(true)

func apply_match_card(offender:CharacterBody3D,classification:String)->String:
	if not is_instance_valid(offender) or not offender in active_roster or offender.discipline_dismissed or classification==Discipline.NONE: return Discipline.NONE
	var card:=Discipline.resulting_card(classification,offender.discipline_yellows)
	if card in [Discipline.YELLOW,Discipline.SECOND_YELLOW]:
		offender.discipline_yellows+=1
		discipline_yellow_totals[offender.team]+=1
		if offender==user and career_match:
			career_stats["yellow_cards"]=int(career_stats.get("yellow_cards",0))+1
	if card in [Discipline.RED,Discipline.SECOND_YELLOW]:
		offender.discipline_direct_red=card==Discipline.RED
		discipline_red_totals[offender.team]+=1
		if offender==user and career_match:
			career_stats["red_cards"]=int(career_stats.get("red_cards",0))+1
		dismiss_player(offender)
	return card

func discipline_snapshot()->Dictionary:
	return {"schema":1,"yellow_totals":discipline_yellow_totals.duplicate(),"red_totals":discipline_red_totals.duplicate(),
		"user_dismissed":user_dismissed,"slots":players.map(func(p): return {"yellow":p.discipline_yellows,"dismissed":p.discipline_dismissed,"direct_red":p.discipline_direct_red,"keeper":p.is_keeper})}

func restore_discipline(raw:Variant)->void:
	if not raw is Dictionary or raw.get("schema",0)!=1 or not raw.get("slots",[]) is Array or raw.slots.size()!=players.size():
		rebuild_active_roster()
		return
	for i in range(players.size()):
		var p:=players[i]
		var a:Variant=raw.slots[i]
		var cleaned:=Discipline.clean_state(a)
		p.discipline_yellows=cleaned.yellow
		p.discipline_direct_red=cleaned.direct_red
		p.set_match_dismissed(cleaned.dismissed)
		p.set_match_keeper(bool(a.get("keeper",p.match_original_keeper)) if a is Dictionary else p.match_original_keeper)
		if p.discipline_dismissed: p.set_match_keeper(false)
	rebuild_active_roster()
	# Preserve a single active goalkeeper per team, repair invalid old or
	# malformed state without reactivating a sent-off athlete.
	for team in [0,1]:
		var found:=false
		for p in active_roster:
			if p.team==team and p.is_keeper:
				if found: p.set_match_keeper(false)
				else: found=true
		if not found: appoint_replacement_keeper(team)
		var actual_y:=0
		var actual_r:=0
		for p in players:
			if p.team==team:
				actual_y+=p.discipline_yellows
				if p.discipline_dismissed: actual_r+=1
		var y:Variant=raw.get("yellow_totals",[])
		var r:Variant=raw.get("red_totals",[])
		discipline_yellow_totals[team]=maxi(actual_y,clampi(int(y[team]),0,44)) if y is Array and y.size()==2 else actual_y
		discipline_red_totals[team]=maxi(actual_r,clampi(int(r[team]),0,11)) if r is Array and r.size()==2 else actual_r
	user_dismissed=user.discipline_dismissed
	if user_dismissed:
		on_field=false
		controls.clear_input()
		controls.mode=1

func reset_match_discipline()->void:
	for p in players:
		p.discipline_yellows=0
		p.discipline_direct_red=false
		p.set_match_dismissed(false)
		p.set_match_keeper(p.match_original_keeper)
	discipline_yellow_totals.assign([0,0])
	discipline_red_totals.assign([0,0])
	user_dismissed=false
	match_abandoned_by_discipline=false
	if not career_match: on_field=true
	rebuild_active_roster()

var user: CharacterBody3D
var ball: RigidBody3D
var landing_indicator:Node3D
var set_piece_guide:Node3D
var set_piece_runs:Node3D
var player_marker:Sprite3D
var marker_tween:Tween
var camera: Camera3D
var controls: Control
var half_briefing: PanelContainer
var score := [0,0]
var clock := 0.0
var cooldown := 0.0
var notice := "Test maçı • 11'e 11"
var notice_time := 4.0
var last_touch := 0
var finished := false
var claim_lock:=0.0
var jam_time:=0.0
var carrier: CharacterBody3D:
	set(value):
		if value!=carrier:
			if is_instance_valid(carrier): carrier.lost_control()
			claim_lock=0.28 if value!=null else 0.0
			carrier=value
var touch_delay := 0.0
var sounds:=preload("res://scripts/sfx.gd").new()
var turf_feedback:=preload("res://scripts/turf_contact_feedback.gd").new()
var impact:=0.0
var shot_charge := 0.0
var intended_receiver: CharacterBody3D
var release_player: CharacterBody3D
var receive_window := 0.0
var ground_pass_active:=false
const GroundPass=preload("res://scripts/ground_pass_profile.gd")
const PassIntercept=preload("res://scripts/pass_interception.gd")
const TOUCH_SETTLE_TIME:=0.18
var touch_settle_owner:CharacterBody3D
var touch_settle_left:=0.0
var manual_keeper_save_left:=0.0
var manual_keeper_save_axis:=0.0
var queued_action := ""
var queued_time := 0.0
var queued_power := 0.5
var queued_pass_assist:=ControlPreferences.ASSIST_OFF
var queued_direction := Vector3.ZERO
# Cosmetic live-event metadata only; never used by physics, AI or career scoring.
var shot_summary:Dictionary={}
var active_shot:Dictionary={}
var shot_serial:=0
var shot_post_contact:=false
# Actual relative rig measurements for central-shot contact; optional claim logging.
var central_shot_probe_rows:Array[Dictionary]=[]
var central_shot_probe_previous:Dictionary={}
var central_shot_probe_ball:=Vector3.ZERO
var central_shot_probe_serial:=-1
var central_shot_probe_current:Dictionary={}
var central_shot_deferrals:Dictionary={}
const CENTRAL_SHOT_WAIT:=0.075

func defer_central_shot_claim(defender:CharacterBody3D)->bool:
	if active_shot.is_empty() or carrier!=null or defender.team==int(active_shot.team) or defender.is_keeper or defender==user or defender.slide_time>0.0 or not CentralShotGeometry.near_central(ball.position,int(active_shot.team)): return false
	if flat(ball.linear_velocity).length()<CentralShotGeometry.MIN_SPEED: return false
	var sample:Dictionary=central_shot_probe_current.get(defender,{})
	if not sample.get("boot_projected_65ms",false) or float(sample.get("boot_approach",0.0))<=3.0: return false
	if not central_shot_deferrals.has(defender):
		central_shot_deferrals[defender]=clock+CENTRAL_SHOT_WAIT
		diag_inc("central_shot_waits",defender.team)
	return clock<=float(central_shot_deferrals[defender])

# Only adjust a return headed at a nearby opponent. Retain speed, loft
# and the separating half-plane of the real collision normal.
func safer_rebound(outgoing:Vector3,normal:Vector3,team:int)->Vector3:
	var planar:=flat(outgoing)
	var speed:=planar.length()
	if speed<2: return outgoing
	var direction:=planar/speed
	var danger:=false
	for opponent in active_roster:
		if opponent.team==team: continue
		var gap:=flat(opponent.position-ball.position)
		var along:=gap.dot(direction)
		if along>0 and along<minf(5.0,speed*0.55) and (gap-direction*along).length_squared()<0.75:
			danger=true
			break
	if not danger: return outgoing
	var best:=direction
	var best_score:=-INF
	for angle in [0.0,-0.38,0.38,-0.68,0.68]:
		var candidate:=direction.rotated(Vector3.UP,angle)
		if candidate.dot(flat(normal))<0: continue
		var score_value:=absf(candidate.x)*0.42-absf(angle)*0.38
		if absf(ball.position.x)>2: score_value+=candidate.x*signf(ball.position.x)*0.20
		for opponent in active_roster:
			if opponent.team==team: continue
			var gap:=flat(opponent.position-ball.position)
			var along:=gap.dot(candidate)
			if along>0 and along<minf(5.0,speed*0.55):
				score_value-=maxf(0,1.15-(gap-candidate*along).length())
		if score_value>best_score:
			best_score=score_value
			best=candidate
	return best*speed+Vector3.UP*outgoing.y

func try_central_shot_contact()->bool:
	if active_shot.is_empty() or carrier!=null or not CentralShotGeometry.near_central(ball.position,int(active_shot.team)) or flat(ball.linear_velocity).length()<CentralShotGeometry.MIN_SPEED: return false
	for defender in central_shot_deferrals:
		if clock>float(central_shot_deferrals[defender]) or defender.is_keeper or defender==user or defender.slide_time>0.0: continue
		var sample:Dictionary=central_shot_probe_current.get(defender,{})
		if not sample.get("boot_actual_sweep",false): continue
		var incoming:=ball.linear_velocity
		var outgoing:=CentralShotGeometry.reflected_shot(incoming,sample.boot_velocity,defender.velocity,sample.boot_normal)
		if outgoing.distance_squared_to(incoming)<0.04: continue
		outgoing=safer_rebound(outgoing,sample.boot_normal,defender.team)
		defender.block_contact(ball.position)
		if diagnostics_enabled:
			trace_log().event(clock,"central_boot_deflection",ball.position,incoming,defender.team,{"player":defender.jersey_number,"requested_v":BoundaryTrace.v3(outgoing)})
		ball.strike(flat(outgoing),flat(outgoing).length(),outgoing.y)
		last_touch=defender.team
		intended_receiver=null
		receive_window=0.0
		pass_awaited=false
		ground_pass_active=false
		touch_delay=0.22
		diag_inc("central_shot_deflections",defender.team)
		publish_shot_result("blocked")
		central_shot_deferrals.clear()
		return true
	return false

func sample_central_shot_probe(delta:float)->void:
	# No ankle transforms or tracking allocation while the mechanic is
	# dormant. A one-step maximum travel margin captures the previous
	# relative geometry just before a shot enters the qualifying zone.
	if active_shot.is_empty() or carrier!=null:
		if central_shot_probe_serial!=-1:
			central_shot_probe_current.clear()
			central_shot_deferrals.clear()
			central_shot_probe_previous.clear()
			central_shot_probe_serial=-1
		return
	if not diagnostics_enabled:
		var margin:=Football.MAX_SPEED*delta+0.15
		var side:float=-1.0 if int(active_shot.team)==0 else 1.0
		var depth:=ball.position.z*side
		if depth<31.0-margin or depth>=43.0+margin or absf(ball.position.x)>=18.0+margin or ball.position.y>CentralShotGeometry.MAX_HEIGHT+margin or flat(ball.linear_velocity).length()<CentralShotGeometry.MIN_SPEED-1.0:
			if central_shot_probe_serial!=-1:
				central_shot_probe_current.clear()
				central_shot_deferrals.clear()
				central_shot_probe_previous.clear()
				central_shot_probe_serial=-1
			return
	central_shot_probe_current.clear()
	var serial:=int(active_shot.serial)
	if serial!=central_shot_probe_serial:
		central_shot_deferrals.clear()
	var current:Dictionary={}
	for q in active_roster:
		if q.team==int(active_shot.team) or q.is_keeper or q.slide_time>0.0: continue
		if flat(q.position-ball.position).length_squared()>9.0: continue
		var boots:=CentralShotGeometry.boot_centers(q)
		current[q]={"position":q.position,"boots":boots}
		if central_shot_probe_serial!=serial or not central_shot_probe_previous.has(q): continue
		var prior:Dictionary=central_shot_probe_previous[q]
		var result:=CentralShotGeometry.inspect(ball.position,central_shot_probe_ball,ball.linear_velocity,q.position,prior.position,boots,prior.boots,delta)
		central_shot_probe_current[q]=result
	central_shot_probe_previous=current
	central_shot_probe_ball=ball.position
	central_shot_probe_serial=serial

func record_central_shot_claim(previous:CharacterBody3D)->void:
	if not diagnostics_enabled or active_shot.is_empty() or previous!=null or carrier==null or carrier.team==int(active_shot.team) or carrier.is_keeper: return
	if central_shot_probe_rows.size()>=96: return
	var row:Dictionary=central_shot_probe_current.get(carrier,{}).duplicate(true)
	row["shot_serial"]=int(active_shot.serial)
	row["clock"]=clock
	row["player"]=carrier.jersey_number
	row["team"]=carrier.team
	row["ball"]=BoundaryTrace.v3(ball.position)
	row["planar_speed"]=flat(ball.linear_velocity).length()
	row["central"]=CentralShotGeometry.near_central(ball.position,int(active_shot.team))
	central_shot_probe_rows.append(row)
var critical_atmosphere:=0.0
var wear_update_at:=0.0
var match_shots: Array[int]=[0,0]
var last_long_shot:Array[float]=[-100.0,-100.0]
var match_passes: Array[int]=[0,0]
var match_pass_completed: Array[int]=[0,0]
var last_pass_side := -1
var keeper_contact_latched:Array[bool]=[false,false]
var keeper_contact_index:Array[int]=[0,0]
var diagnostics_enabled:=false
# Only allocated when diagnostics are explicitly enabled by a test/report.
const BoundaryTrace=preload("res://scripts/boundary_trace.gd")
var boundary_trace:BoundaryTrace
func trace_log()->BoundaryTrace:
	if boundary_trace==null: boundary_trace=BoundaryTrace.new()
	return boundary_trace

func boundary_trace_report()->Dictionary:
	if not diagnostics_enabled: return {}
	return trace_log().report(clock,finished,ball.position,ball.linear_velocity,last_touch)
var referee_events:Array[Dictionary]=[]
var referee_dropped:=0
func referee_event(event:Dictionary)->void:
	if event.get("event")=="restart" and event.get("kind")=="Penaltı" and int(event.get("team",-1)) in [0,1]:
		analysis_team_events.penalties[int(event.team)]+=1
	if not diagnostics_enabled: return
	if referee_events.size()>=256:
		referee_dropped+=1
		return
	referee_events.append(event)

func referee_report()->Dictionary:
	return {"schema":1,"cards_supported":true,"yellow_cards":discipline_yellow_totals.duplicate(),"red_cards":discipline_red_totals.duplicate(),
		"events":referee_events.duplicate(true),"dropped":referee_dropped,
		"note":"Actual foul geometry determines cards. Team totals include second-yellow dismissals; no quotas." }

var diagnostic_counts:Dictionary={
	"competitive_side_route_frames":[0,0],"emergency_clearances":[0,0],
	"foul_actual_impact":[0,0],
	"ai_challenge_stand":[0,0],"ai_challenge_slide":[0,0],"ai_challenge_clean":[0,0],"ai_challenge_foul":[0,0],"ai_challenge_whiff":[0,0],"ai_challenge_unsafe_launch":[0,0],"ai_challenge_contested":[0,0],"user_challenge_contested":[0,0],
	"touchline_cross":[0,0],"goal_line_cross":[0,0],"throw_awarded":[0,0],"corner_awarded":[0,0],"goal_kick_awarded":[0,0],
	"goals":[0,0],"keeper_attempts":[0,0],"keeper_misses":[0,0],"keeper_parries":[0,0],"keeper_collections":[0,0],"near_touchline_frames":0,"near_goal_line_frames":0,"min_touchline_gap":34.0,"min_goal_line_gap":52.5,
	"foul_offender":[0,0],"foul_awarded":[0,0],"foul_unclassified":[0,0],"foul_late_slide":[0,0],"foul_rear_standing":[0,0],"foul_reckless_rear":[0,0],
	"offside_flagged_kicks":[0,0],"offside_flagged_players":[0,0],"offside_calls":[0,0],
	"ai_air_shots":[0,0],"ai_volleys":[0,0],"ai_header_shots":[0,0],"ai_wall_returns":[0,0],"ai_wall_completions":[0,0],"ai_support_calls":[0,0],"ai_counter_regains":[0,0],"ai_counter_passes":[0,0],"ai_context_progressive":[0,0],"ai_context_recycle":[0,0],"ai_short_passes":[0,0],
	"ai_lane_checks":[0,0],"ai_open_lanes":[0,0],"ai_blocked_lanes":[0,0],"ai_progressive":[0,0],"ai_distribution":[0,0],"ai_fallback":[0,0],
	"ai_pass_attempts":[0,0],"ai_pass_completed":[0,0],"user_pass_attempts":[0,0],"user_pass_completed":[0,0],
	"event_depth_run_candidates":[0,0],"event_depth_run_starts":[0,0],"event_depth_run_frames":[0,0],"event_depth_run_near_frames":[0,0],"event_depth_run_beyond_frames":[0,0],"wide_switches":[0,0],"wide_switch_opportunities":[0,0],"receiver_intended":[0,0],"receiver_other":[0,0],"receiver_intercepted":[0,0],"receiver_self":[0,0],"receiver_timeout":[0,0],"first_touch_clean":[0,0],"first_touch_pressured":[0,0],"first_touch_contested_fast":[0,0],"aerial_receive_frames":0,"wide_outlets":[0,0],"wide_crosses":[0,0],"open_play_cutbacks":[0,0],"box_run_assignments":[0,0],"coordinated_rotation_assignments":[0,0],"ai_aerial_passes":[0,0],"ai_requested_crosses":[0,0],"boundary_clearances":[0,0],"boundary_blocks":[0,0],"keeper_angled_parries":[0,0],"central_shot_waits":[0,0],"central_shot_deflections":[0,0]
}
func diag_inc(key:String,team:int=-1,amount:int=1)->void:
	if team in [0,1] and analysis_team_events.has(key):
		analysis_team_events[key][team]+=amount
	if not diagnostics_enabled: return
	if team>=0:
		diagnostic_counts[key][team]+=amount
	else:
		diagnostic_counts[key]+=amount

var pass_awaited := false
var last_pass_distance:=0.0
var last_shot_deviation_deg:=-1.0
var ai_active_count:=0
var ai_tick_lod_count:=0
var pressured_pending:=false
var tactic_profiles:Array[String]=["BALANCED","BALANCED"]
const TACTICS:Dictionary={
	"BALANCED":{"width":1.0,"tempo":1.0,"screen":5.0,"mark":0.35,"depth":0.0,"risk":1.0},
	"PRESS":{"width":0.96,"tempo":0.84,"screen":3.3,"mark":0.47,"depth":3.8,"risk":0.90},
	"LOW_BLOCK":{"width":0.94,"tempo":1.10,"screen":6.4,"mark":0.24,"depth":-5.2,"risk":1.10},
	"WIDE":{"width":1.17,"tempo":0.94,"screen":5.2,"mark":0.30,"depth":0.2,"risk":0.85},
	"SHORT_PASS":{"width":0.94,"tempo":0.82,"screen":4.8,"mark":0.35,"depth":1.0,"risk":1.25},
	"COUNTER":{"width":1.05,"tempo":0.90,"screen":6.2,"mark":0.30,"depth":-2.8,"risk":0.92}
}
var ai_targets:Dictionary={}
var tactical_marks:Dictionary={}
var tactical_runs:Dictionary={}
var tactical_help:Dictionary={}
var tactical_help_tick:=-100
var tactical_plan_tick:=-100
var tactical_presser:CharacterBody3D
var tactical_screen:CharacterBody3D
# All transient strategy state is separate from ball ownership and the save.
# Teams cannot trigger a counter merely by exchanging the ball with themselves.
var tactical_control_team:=-1
var tactical_transition_until:Array[float]=[-1.0,-1.0]
var tactical_wall:Dictionary={}
const RotationAI=preload("res://scripts/attacking_rotation.gd")
var tactical_rotation:Dictionary={}
var tactical_rotation_carrier:CharacterBody3D
var tactical_rotation_until:=0.0
var tactical_rotation_used:=false
var tactical_screen_plan:Dictionary={}
var tactical_screen_tick:=-100
var tactical_call:CharacterBody3D
var tactical_call_carrier:CharacterBody3D
var tactical_call_until:=0.0
var tactical_call_tick:=-100
var tactical_outlet_tick:=-100

# Career matches evolve their actual role shape; the isolated neutral
# training/reference match remains a repeatable comparison fixture.
var formation_evolution_enabled:=false
var formation_evolution:Array[TacticalEvolution]=[TacticalEvolution.new(),TacticalEvolution.new()]

func update_formation_evolution()->void:
	if not formation_evolution_enabled: return
	var minute:=regulation_clock()/float(maxi(1,match_duration_seconds))*90.0
	for team in range(2):
		var margin:int=int(score[team])-int(score[1-team])
		if formation_evolution[team].update(ai_tick,tactic_profiles[team],tactic_profiles[1-team],margin,minute,tactical_fitness[team]):
			# Recalculate cached shape only when the confirmed plan changes.
			ai_targets.clear()
			tactical_marks.clear()
			tactical_runs.clear()
			tactical_plan_tick=-100
			tactical_help.clear()
			tactical_help_tick=-100

var tactical_fitness:Array[float]=[1.0,1.0]
var tactical_fitness_tick:=-100
var contextual_outlet_tick:=-100

func refresh_tactical_fitness(force:bool=false)->void:
	if not force and ai_tick-tactical_fitness_tick<12: return
	tactical_fitness_tick=ai_tick
	var sums:=[0.0,0.0]
	var counts:=[0,0]
	for athlete in active_roster:
		if athlete.is_keeper: continue
		sums[athlete.team]+=athlete.stamina
		counts[athlete.team]+=1
	for team in range(2):
		tactical_fitness[team]=sums[team]/maxi(1,counts[team])

func tactical_policy(team:int)->Dictionary:
	var base:Dictionary=TACTICS.get(tactic_profiles[team],TACTICS.BALANCED)
	var margin:int=int(score[team])-int(score[1-team])
	var elapsed:=regulation_clock()/float(match_duration_seconds)
	# Existing non-career neutral training policy remains deterministic.
	if not tactical_enabled(team): return TeamAI.policy(base,margin,elapsed)
	var result:=TeamAI.rival_policy(base,tactic_profiles[team],tactic_profiles[1-team],margin,elapsed,tactical_fitness[team])
	return formation_evolution[team].apply(result) if formation_evolution_enabled else result
var ai_tick:=0
var ai_previous_carrier:CharacterBody3D
var ai_previous_receiver:CharacterBody3D

func material(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	return m

func box(p: Vector3, s: Vector3, c: Color, solid: bool = false) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = s
	m.mesh = mesh
	m.position = p
	m.material_override = material(c)
	add_child(m)
	if solid:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var bounds := BoxShape3D.new()
		bounds.size = s
		shape.shape = bounds
		if absf(p.z)>52.0: body.add_to_group("goal_frame")
		body.position = p
		body.add_child(shape)
		add_child(body)
	return m

func line(a: Vector3, b: Vector3, width: float = 0.08) -> void:
	var mid := (a+b)*0.5
	var m := box(mid,Vector3(width,0.008,a.distance_to(b)),Color("#e4f0e3"))
	m.rotation.y = atan2(b.x-a.x,b.z-a.z)

func rectangle(x: float,z: float,w: float,h: float) -> void:
	var a := Vector3(x,0.018,z)
	var b := Vector3(x+w,0.018,z)
	var c := Vector3(x+w,0.018,z+h)
	var d := Vector3(x,0.018,z+h)
	line(a,b)
	line(b,c)
	line(c,d)
	line(d,a)

var presentation_goal_nets:Array[Node3D]=[]

func pitch() -> void:
	var seat_batches: Dictionary={}
	var round_posts:Array[Transform3D]=[]
	var surround:=box(Vector3(0,-0.15,0),Vector3(80,0.3,120),Color("#265f39"),true)
	surround.name="PitchRunoff"
	# Applied after pitch batching: the original single collider and same mesh.
	surround.set_meta("pitch_runoff",true)
	for side in [-1,1]:
		for j in range(12):
			box(Vector3(side*36,0.52,j*8.5-46.75),Vector3(0.12,1.04,8.4),Color("135370") if j%2 else Color("128069"))
	add_child(preload("res://scripts/stadium_ads.gd").create())
	# Mowing bands are filtered color on the original unbroken field mesh.
	# Separate coplanar boxes caused depth seams against the runoff surface.
	# Regulation lines and spots are filtered in the shared turf shader.
	for d in [-1,1]:
		for x in [-34,34]:
			box(Vector3(x,0.77,d*52.5),Vector3(0.035,1.54,0.035),Color.WHITE)
			box(Vector3(x+0.2,1.4,d*52.5),Vector3(0.4,0.27,0.025),Color.ORANGE)
		for j in range(30):
			box(Vector3(d*37,0.54,j*3.5-50.75),Vector3(0.12,1.08,3.44),Color("#15394a") if j%3 else Color("#38ae94"))
		var z:float=d*52.5
		for x in [-3.66,3.66]:
			# Keep the original goal collision box; render a real round
			# painted steel tube instead of the flat rectangular prism.
			var old_post:=box(Vector3(x,1.22,z),Vector3(0.12,2.44,0.12),Color.WHITE,true)
			remove_child(old_post)
			old_post.queue_free()
			round_posts.append(Transform3D(Basis.from_scale(Vector3(1,2.44,1)),Vector3(x,1.22,z)))
			box(Vector3(x,2.44,z+d),Vector3(0.06,0.06,2),Color.WHITE)
		var old_bar:=box(Vector3(0,2.44,z),Vector3(7.44,0.12,0.12),Color.WHITE,true)
		remove_child(old_bar)
		old_bar.queue_free()
		round_posts.append(Transform3D(Basis(Vector3.FORWARD,PI*0.5).scaled_local(Vector3(1,7.44,1)),Vector3(0,2.44,z)))
		var goal_net:=preload("res://scripts/goal_net.gd").create(d)
		presentation_goal_nets.append(goal_net)
		add_child(goal_net)
		for i in range(5):
			var row_x: float=d*(39+i*1.8)
			var row_y: float=i*0.66
			box(Vector3(row_x,row_y,0),Vector3(1.8,0.64,108),Color("#485158"))
			for block_index in range(9):
				for seat_index in range(14):
					var seat_z: float=-51.0+block_index*12.0+seat_index*0.72
					var tint:Color=stadium_atmosphere.seat_tint(block_index,i,seat_index,true)
					if not seat_batches.has(tint):
						seat_batches[tint]=[]
					seat_batches[tint].append(Transform3D(Basis.from_scale(Vector3(0.51,0.13,0.50)),Vector3(row_x,row_y+0.43,seat_z)))
					seat_batches[tint].append(Transform3D(Basis.from_scale(Vector3(0.10,0.34,0.50)),Vector3(row_x+d*0.24,row_y+0.63,seat_z)))
		# Grandstand roof, discrete access aisles, and floodlight columns (visual only).
		box(Vector3(d*44.0,6.65,0),Vector3(10.0,0.22,112.0),Color("#303e4b"))
		for z_support in [-48,-24,0,24,48]:
			box(Vector3(d*48.4,3.4,z_support),Vector3(0.33,6.8,0.33),Color("#6f7e89"))
		for z_light in [-43,43]:
			box(Vector3(d*48.8,8.5,z_light),Vector3(0.35,17,0.35),Color("#818b96"))
			box(Vector3(d*48.8,16.4,z_light),Vector3(0.4,1.2,4.4),Color("#273949"))
			for j in range(5):
				box(Vector3(d*48.56,16.4,z_light-1.6+j*0.8),Vector3(0.13,0.8,0.63),Color("#e6e8cd"))

	# Complete the visual bowl behind both goals. Existing seat/color batches
	# absorb these distant simple boxes; no collision or additional gameplay area.
	for end in [-1,1]:
		box(Vector3(0,-0.35,end*61),Vector3(78,0.65,10),Color("#485158"))
		for row in range(5):
			var row_z:float=end*(57.2+row*1.8)
			var row_y:float=row*0.66
			box(Vector3(0,row_y,row_z),Vector3(78,0.64,1.8),Color("#485158"))
			for block in range(8):
				for seat in range(8):
					var seat_x:float=-36.4+block*9.7+seat*0.82
					var tint:Color=stadium_atmosphere.seat_tint(block,row,seat)
					if not seat_batches.has(tint):
						seat_batches[tint]=[]
					# End seats are farther from the broadcast camera: one box
					# instead of the close-side two-piece individual seating.
					seat_batches[tint].append(Transform3D(Basis.from_scale(Vector3(0.54,0.31,0.56)),Vector3(seat_x,row_y+0.48,row_z)))
		box(Vector3(0,6.65,end*61),Vector3(78,0.22,10),Color("#303e4b"))
		box(Vector3(0,4.4,end*66),Vector3(78,4.3,0.25),Color("#273949"))
		for support in [-36,-18,0,18,36]:
			box(Vector3(support,3.4,end*65.6),Vector3(0.33,6.8,0.33),Color("#6f7e89"))

	# Six rounded posts in one inexpensive instanced mesh, same exact
	# existing physics bodies. No separate per-post shadow/draw call.
	var goal_frame_visual:=MultiMeshInstance3D.new()
	goal_frame_visual.name="RoundGoalFrame"
	var goal_mesh:=CylinderMesh.new()
	goal_mesh.top_radius=0.06
	goal_mesh.bottom_radius=0.06
	goal_mesh.height=1.0
	goal_mesh.radial_segments=12
	goal_mesh.rings=1
	var goal_mm:=MultiMesh.new()
	goal_mm.transform_format=MultiMesh.TRANSFORM_3D
	goal_mm.mesh=goal_mesh
	goal_mm.instance_count=round_posts.size()
	for i in round_posts.size(): goal_mm.set_instance_transform(i,round_posts[i])
	goal_frame_visual.multimesh=goal_mm
	var painted_steel:=material(Color("#f1f2eb"))
	painted_steel.roughness=0.60
	painted_steel.metallic=0.12
	goal_frame_visual.material_override=painted_steel
	goal_frame_visual.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(goal_frame_visual)

	var seat_batch_index:=0
	for tint in seat_batches:
		var transforms: Array=seat_batches[tint]
		var batch:=MultiMeshInstance3D.new()
		batch.name="StandSeats%d" % seat_batch_index
		seat_batch_index+=1
		var instances:=MultiMesh.new()
		instances.transform_format=MultiMesh.TRANSFORM_3D
		instances.mesh=BoxMesh.new()
		instances.instance_count=transforms.size()
		for idx in transforms.size():
			instances.set_instance_transform(idx,transforms[idx])
		batch.multimesh=instances
		batch.material_override=material(tint)
		stadium_atmosphere.register_stand_material(batch.material_override,tint)
		batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(batch)

const TestMatchSetup=preload("res://scripts/test_match_setup.gd")
var test_match_config:Dictionary={}
var test_weather:="Açık"
var match_formations:Array[String]=[]
func _ready() -> void:
	if not lan_mode: test_match_config=TestMatchSetup.consume()
	match_rng.randomize()
	# Optional reproducible debug replay; normal matches still vary.
	if OS.is_debug_build() and OS.has_environment("FUTBOL_MATCH_SEED"):
		match_rng.seed=int(OS.get_environment("FUTBOL_MATCH_SEED"))
	for team in range(2):
		attack_width[team]=match_rng.randf_range(0.94,1.06)
		attack_tempo[team]=match_rng.randf_range(0.95,1.05)
	stadium_atmosphere=StadiumAtmosphere.new()
	stadium_atmosphere.name="StadiumAtmosphere"
	stadium_atmosphere.configure_venue(Career.session if stadium_venue_profiles_enabled and not lan_mode else {})
	add_child(stadium_atmosphere)
	apply_atmosphere(ControlPreferences.get_atmosphere())
	pitch()
	batch_pitch()
	var surround:=get_node("PitchRunoff") as MeshInstance3D
	var grass_surround:=ShaderMaterial.new()
	grass_surround.shader=preload("res://turf.gdshader")
	grass_surround.set_shader_parameter("grass",Color("#2a5934"))
	grass_surround.set_shader_parameter("runoff",true)
	grass_surround.set_shader_parameter("unified_pitch",true)
	grass_surround.set_shader_parameter("stripe_light",Color("#43894a"))
	grass_surround.set_shader_parameter("stripe_dark",Color("#33743d"))
	surround.material_override=grass_surround
	ball = Football.new()
	ball.name = "Ball"
	add_child(ball)
	landing_indicator=Landing.new()
	add_child(landing_indicator)
	set_piece_guide=SetPieceTarget.new()
	add_child(set_piece_guide)
	set_piece_runs=SetPieceRuns.new()
	add_child(set_piece_runs)
	add_child(sounds)
	add_child(turf_feedback)
	ball.max_contacts_reported=4
	ball.contact_monitor=true
	ball.body_entered.connect(func(body:Node):
		if body.is_in_group("goal_frame"):
			if player_match_analysis.pending=="shot": PlayerMatchAnalysis.post(player_match_analysis,ball.position)
			sounds.play("post")
			if diagnostics_enabled:
				trace_log().event(clock,"goal_frame_contact",ball.position,ball.linear_velocity,last_touch)
			if not active_shot.is_empty():
				shot_post_contact=true
				publish_shot_result("post",false)
	)
	referee=Player.new()
	referee.setup(0,Vector3(7,0,0),false,0)
	referee.collision_layer=0
	referee.collision_mask=1
	referee.official()
	add_child(referee)
	career_match=not lan_mode and test_match_config.is_empty() and not Career.session.is_empty()
	formation_evolution_enabled=career_match or not test_match_config.is_empty()
	var resume_data:Dictionary=Career.session.get("resume",{}) if career_match else {}
	analysis_team_partial=career_match and Career.session.has("resume")
	match_duration_seconds=lan_duration_seconds if lan_mode else MatchDuration.lock_seconds(ControlPreferences.get_match_minutes(),resume_data,career_match and Career.session.has("resume"))
	if not test_match_config.is_empty():
		match_duration_seconds=int(test_match_config.minutes)*60
		tactic_profiles[0]="BALANCED"
		tactic_profiles[1]=["SHORT_PASS","BALANCED","PRESS","COUNTER"][TestMatchSetup.DIFFICULTIES.find(test_match_config.difficulty)]
		test_weather=test_match_config.weather
		apply_test_weather()
	if career_match and match_duration_seconds!=MatchDuration.DEFAULT_SECONDS:
		career_stats["match_duration_seconds"]=match_duration_seconds
		career_stats["real_seconds"]=0.0
	experimental_first_touch=false if lan_mode else FirstTouchLab.consume(career_match)
	if experimental_first_touch: notice="Deneysel ilk dokunuş • Kayıtsız test maçı"
	match_kind="" if not career_match else str(Career.session.get("kind",""))
	var club_color:=Color.TRANSPARENT
	var enemy_color:=Color.TRANSPARENT
	var own_kit:Dictionary={}
	var enemy_kit:Dictionary={}
	if career_match:
		var opponent_key:=str(Career.session.get("opponent",""))
		tactic_profiles[1]=TeamAI.identity_for(opponent_key)
		var identity_key:=str(Career.session.get("country",Career.session.club)) if match_kind=="national" else str(Career.session.club)
		analysis_team_names=[ClubKits.Identity.short_for(identity_key,"MAV"),ClubKits.Identity.short_for(opponent_key,"KIR")]
		tactic_profiles[0]=TeamAI.identity_for(identity_key)
		club_color=Color(Career.session.get("self_color",Career.club(Career.session.club).color))
		var opponent:=League.opponent(str(Career.session.get("opponent","")))
		if Career.session.has("enemy_color") or not opponent.is_empty():
			enemy_color=Color(Career.session.get("enemy_color",opponent.get("color","#b43b49")))
			var clash:=ClubKits.alternative_needed(club_color,enemy_color)
			if clash:
				enemy_color=Color("#e4e0d0") if club_color.get_luminance()<0.55 else Color("#263349")
			enemy_kit=ClubKits.profile(opponent_key,enemy_color,clash)
		own_kit=ClubKits.profile(identity_key,club_color)
	elif lan_mode and lan_team_ids[0]!="" and lan_team_ids[1]!="":
		analysis_team_names=[ClubKits.Identity.short_for(lan_team_ids[0],"MAV"),ClubKits.Identity.short_for(lan_team_ids[1],"KIR")]
		club_color=ClubKits.Identity.color_for(lan_team_ids[0],Color("#244eae"))
		enemy_color=ClubKits.Identity.color_for(lan_team_ids[1],Color("#ac353b"))
		var clash:=ClubKits.alternative_needed(club_color,enemy_color)
		if clash: enemy_color=Color("#e4e0d0") if club_color.get_luminance()<0.55 else Color("#263349")
		own_kit=ClubKits.profile(lan_team_ids[0],club_color)
		enemy_kit=ClubKits.profile(lan_team_ids[1],enemy_color,clash)
		lan_team_colors.assign([club_color,enemy_color])
	if not test_match_config.is_empty():
		match_formations.assign([test_match_config.own_formation,test_match_config.enemy_formation])
	elif career_match:
		var saved_formations:Variant=resume_data.get("formation_layout",[])
		if saved_formations is Array and saved_formations.size()==2 and saved_formations[0] in TestMatchSetup.FORMATIONS and saved_formations[1] in TestMatchSetup.FORMATIONS:
			match_formations.assign(saved_formations)
		elif resume_data.is_empty():
			for t in range(2): match_formations.append({"COUNTER":"4-4-2","PRESS":"4-3-3","SHORT_PASS":"4-2-3-1"}.get(tactic_profiles[t],"4-3-3"))
	var profile:Dictionary=Profile.defaults() if lan_mode else (Career.effective_profile(Profile.current) if career_match else Profile.current)
	if not test_match_config.is_empty(): profile=TestMatchSetup.profile(test_match_config)
	var user_role:=str(profile.get("role","ST"))
	var user_formation:=match_formations[0] if match_formations.size()==2 else "4-3-3"
	var user_slot:=TestMatchSetup.slot_for(user_role,user_formation) if not test_match_config.is_empty() or user_role in Profile.EXTENDED_ROLES else Profile.slot(user_role)
	user_slot_index=user_slot
	var numbers:=[9,7,11,8,10,6,3,4,5,2,1]
	var desired:int=profile.get("number",numbers[user_slot])
	var conflict:int=numbers.find(desired)
	if conflict>=0:
		numbers[conflict]=numbers[user_slot]
	numbers[user_slot]=desired
	for side in range(2):
		var positions := [Vector2(0,1),Vector2(-21,5),Vector2(21,5),Vector2(-11,16),Vector2(11,16),Vector2(0,23),Vector2(-25,30),Vector2(-8,34),Vector2(8,34),Vector2(25,30),Vector2(0,50)]
		if side==1:
			positions[0]=Vector2(-6,2)
			positions[1]=Vector2(6,2)
			positions[2]=Vector2(-23,16)
			positions[3]=Vector2(-8,19)
			positions[4]=Vector2(8,19)
			positions[5]=Vector2(23,16)
		if match_formations.size()==2: positions=TestMatchSetup.formation(match_formations[side])
		if side==0 and user_role in Profile.EXTENDED_ROLES: positions=TestMatchSetup.with_user_role(positions,user_role,user_formation)
		for i in range(11):
			var p := Player.new()
			p.setup(side,Vector3(positions[i].x,0.02,positions[i].y*(1 if side==0 else -1)),i==10,numbers[i] if side==0 else [9,7,11,8,10,6,3,4,5,2,1][i],profile if side==0 and i==user_slot and not lan_mode else {},club_color if side==0 else enemy_color,own_kit if side==0 else enemy_kit)
			if lan_mode:
				# Equal, neutral attributes in a fair local exhibition; keep
				# the authored roster's distinct hair/face/kit geometry.
				p.identity={"first":ClubKits.Identity.short_for(lan_team_ids[side],"Mavi" if side==0 else "Kırmızı"),"last":"Takım","role":["ST","LW","RW","CM","CM","DM","LB","CB","CB","RB","GK"][i],"number":p.jersey_number}
				for key in Profile.STATS: p.identity[key]=60
			if side==1 and career_match and match_kind in ["starter","bench"] and Career.session.has("opponent_strength"):
				# Bounded opponent form affects real ability without changing art,
				# physics, the controlled profile, or non-career fixtures.
				var form_adjustment:=clampi(roundi((float(Career.session.opponent_strength)-60.0)*0.32),-3,4)
				for key in ["pass","shot","defense","dribble"]:
					p.identity[key]=60+form_adjustment
			if not test_match_config.is_empty() and not (side==0 and i==user_slot):
				var rating:int=int(test_match_config.own_gk if i==10 and side==0 else test_match_config.enemy_gk if i==10 else test_match_config.own_rating if side==0 else test_match_config.enemy_rating)
				if side==1: rating=clampi(rating+[-5,0,4,8][TestMatchSetup.DIFFICULTIES.find(test_match_config.difficulty)],40,99)
				p.identity.merge(TestMatchSetup.roster(TestMatchSetup.role_for(i,match_formations[side]),rating,side,i),true)
			elif career_match and not (side==0 and i==user_slot):
				var strength:=int(Career.session.get("opponent_strength",60)) if side==1 else League.effective_strength(Career.current.get("league",{}),str(Career.session.get("club","")),60)
				p.identity.merge(TestMatchSetup.roster(TestMatchSetup.role_for(i,match_formations[side] if match_formations.size()==2 else "4-3-3"),clampi(strength,45,90),side,i),true)
			if not lan_mode and str(p.identity.get("first","")).is_empty():
				var roster_club:=str(Career.session.get("club" if side==0 else "opponent","")) if career_match else ("Mavi" if side==0 else "Kırmızı")
				p.identity.merge(TestMatchSetup.roster_name(roster_club,side,i),true)
			if p.identity.has("dominant_foot"): p.kick_leg=0 if p.identity.dominant_foot=="left" else 1
			p.stamina_clock_scale=MatchDuration.reference_rate(match_duration_seconds)
			add_child(p)
			players.append(p)
			if side==0 and i==user_slot:
				user = p
	rebuild_active_roster()
	# 22 soft contact footprints share a single transparent draw batch.
	var shadow_batch:=preload("res://scripts/contact_shadow_batch.gd").new()
	shadow_batch.name="AthleteContactShadows"
	add_child(shadow_batch)
	shadow_batch.configure(players)
	# Original vector artwork; constant screen size avoids the giant blurry
	# marker in the close-up and the tiny glyph in broadcast view.
	var marker:=Sprite3D.new()
	marker.texture=preload("res://assets/hud/user_star.svg")
	marker.pixel_size=0.000255
	marker.fixed_size=true
	marker.no_depth_test=true
	marker.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	marker.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	marker.position.y=2.06
	user.add_child(marker)
	player_marker=marker
	camera = Camera3D.new()
	camera.fov = 62
	add_child(camera)
	camera.current = true
	var canvas := CanvasLayer.new()
	add_child(canvas)
	controls = Controls.new()
	controls.game=self
	canvas.add_child(controls)
	match_replay=MatchReplay.new()
	add_child(match_replay)
	reset_ball(Vector3(0,0.12,0.3))
	if career_match and match_kind=="bench":
		bench_start()
	if career_match:
		restore_match()
		if half and clock<=half_briefing_deadline(): show_half_briefing()
	StadiumCameraClearance.place(camera,user.position+Vector3(0,9.5,12.8),user.position+Vector3(0,0,-3.5))
	if controls.mode!=0 and restart=="": camera_step(0.0)

func apply_test_weather()->void:
	if test_weather=="Açık": return
	stadium_atmosphere.key_light.light_energy*=0.55 if test_weather=="Bulutlu" else 0.42
	stadium_atmosphere.environment.ambient_light_color=Color("#bdc9da")
	stadium_atmosphere.environment.fog_density=0.006 if test_weather=="Bulutlu" else 0.012
	stadium_atmosphere.sky_material.sky_top_color=Color("#687789")
	stadium_atmosphere.sky_material.sky_horizon_color=Color("#bac3cc")
	if test_weather=="Yağmurlu":
		var rain:=GPUParticles3D.new()
		rain.name="TestMatchRain"
		rain.amount=320
		rain.lifetime=1.4
		rain.position=Vector3(0,12,0)
		var process:=ParticleProcessMaterial.new()
		process.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX
		process.emission_box_extents=Vector3(34,3,52)
		process.direction=Vector3(0,-1,0)
		process.spread=5
		process.initial_velocity_min=10
		process.initial_velocity_max=13
		process.gravity=Vector3(0,-3,0)
		rain.process_material=process
		var mesh:=BoxMesh.new()
		mesh.size=Vector3(0.017,0.52,0.017)
		var material:=StandardMaterial3D.new()
		material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color=Color(0.63,0.77,0.91,0.55)
		material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		mesh.material=material
		rain.draw_pass_1=mesh
		add_child(rain)

func reset_ball(at: Vector3) -> void:
	loose_ground_picks.clear()
	loose_ground_pick_tick=-100
	period_last_release.clear()
	pending_advantage.clear()
	if is_instance_valid(carrier) and carrier.is_keeper: carrier.keeper_hands=false
	# A reset ends the preceding play. Save restoration reloads its own snapshot
	# after this call, so stale offside cannot survive a new loose-ball episode.
	flagged.clear()
	event_depth_runner=null
	event_depth_carrier=null
	event_depth_used=false
	event_depth_point=Vector3.INF
	cancel_skill_move("restart")
	skill_move_release_frame=-1
	analysis_finish("interrupted")
	clear_ai_challenge()
	if is_instance_valid(match_replay): match_replay.clear_history()
	finish_pass_observation("restart")
	route_receive_target=Vector3.INF
	route_receive_remaining=0.0
	aerial_route_active=false
	aerial_route_refresh_frame=-100
	aerial_contest_frame=-100
	aerial_contest_actor=null
	aerial_contest_point=Vector3.INF
	reset_tactical_play()
	chase_air_refresh=-1.0
	cancel_kick_windup()
	touch_settle_owner=null
	touch_settle_left=0.0
	aerial_cushioned=false
	redirect_ready=false
	if diagnostics_enabled and boundary_trace!=null:
		boundary_trace.reset(clock,ball.position,ball.linear_velocity,last_touch,"ball reset/restart before classified event")
	active_shot.clear()
	shot_post_contact=false
	keeper_contact_latched.assign([false,false])
	jam_time=0
	ball.position = at
	last_boundary_sample=at
	ball.linear_velocity = Vector3.ZERO
	ball.angular_velocity = Vector3.ZERO
	ball.sleeping = false
	ball.spin = 0.0
	request=0
	cross_request=false
	carrier = null
	intended_receiver=null
	release_player=null
	receive_window=0
	queued_action=""
	queued_time=0
	queued_direction=Vector3.ZERO
	queued_pass_assist=ControlPreferences.ASSIST_OFF
	pass_awaited=false
	ground_pass_active=false
	touch_delay = 0.0
	cooldown = 0.8

func flat(v: Vector3) -> Vector3:
	return Vector3(v.x,0,v.z)

func nearest(side: int) -> CharacterBody3D:
	var best: CharacterBody3D
	var distance := INF
	if side not in [0,1]: return null
	var ball_at:=ball.position
	for p in side_roster(side):
		if p.is_keeper: continue
		var d := flat(p.position-ball_at).length_squared()
		if d < distance:
			best = p
			distance = d
	return best

# AI-shot geometry uses the actual air-drag profile, gravity and bar height.
# Ground attempts remain available when the trajectory or body alignment
# cannot support a lifted strike; the frozen global tuning profile is intact.
func ai_shot_loft(p:CharacterBody3D,target:Vector3)->float:
	var path:=flat(target-ball.position)
	var distance:=path.length()
	if distance<7.0 or distance>24.0 or ball.position.y>0.35 or p.stamina<0.22 or path.normalized().dot(p.facing)<0.66:
		return Tuning.SHOT_AI_LOFT
	var keeper:=team_keeper(1-p.team)
	var side:float=-1.0 if p.team==0 else 1.0
	var advanced:float=52.5-keeper.position.z*side if is_instance_valid(keeper) else 0.0
	# Over an advancing keeper or from a balanced central shooting angle
	# aim above the low-save corridor, below the crossbar.
	if advanced<2.1 and (absf(p.position.x)>12.0 or distance>17.5 or clearance(p.position,p.team)<1.5):
		return Tuning.SHOT_AI_LOFT
	var flight:float=(exp(Football.AIR_DRAG*distance)-1.0)/(Football.AIR_DRAG*Tuning.SHOT_AI_POWER)
	var height:=lerpf(1.30,1.78,smoothstep(1.0,6.0,advanced))
	var lift:float=(height-ball.position.y)/flight+4.9*flight
	if lift<=2.4 or lift>Tuning.SHOT_LOFT_MAX: return Tuning.SHOT_AI_LOFT
	# No shot is lifted above the realistic target simply by clamping power.
	return lift

func schedule_ai_shot(p:CharacterBody3D,target:Vector3,event:String="")->bool:
	var lift:=ai_shot_loft(p,target)
	return schedule_kick(p,target,Tuning.SHOT_AI_POWER,lift,0.0,"shot",null,false,false,event,false,false,false,"YÜKSEK" if lift>2.4 else "")

# A position alone is not an offence. All callers have established an
# actual playable contact, and no pass completion/control impulse may precede
# the referee's whistle for that contact.
func offside_contact(p:CharacterBody3D,source:String)->bool:
	if not flagged.has(p): return false
	finish_pass_observation("offside")
	diag_inc("offside_calls",p.team)
	if career_match and p==user: career_stats.offsides+=1
	referee_event({"event":"offside","clock":clock,"offender":p.jersey_number,"team":p.team,"position":BoundaryTrace.v3(p.position),"contact_source":source})
	stop_play("Ofsayt",1-p.team,p.position)
	return true

func ai_volley_contact(p:CharacterBody3D)->bool:
	if not is_instance_valid(p) or manual_actor(p) or p.is_keeper or p.discipline_dismissed or not p in active_roster:
		return false
	if carrier!=null or ball.freeze or restart!="" or finished or cooldown>0.0 or touch_delay>0.12 or not pending_kick.is_empty() or p.slide_time>0.0 or p.slide_recovery>0.12 or p.header_time>0.0 or p.stamina<0.12:
		return false
	if p==release_player and touch_delay>0.0: return false
	var gap:=flat(ball.position-p.position)
	var height:=ball.position.y-p.position.y
	# The actual ball centre must be in front of the boot and descending
	# below hip height. A one-metre gap or torso-height ball is not a volley.
	var side:float=-1.0 if p.team==0 else 1.0
	return ball.linear_velocity.y< -0.08 and height>=0.52 and height<=0.87 and gap.length()>=0.12 and gap.length()<=0.65 and gap.normalized().dot(p.facing)>0.28 and ball.position.z*side>30.0 and absf(ball.position.x)<19.0 and p.facing.dot(flat(Vector3(0,0,side*52.5)-p.position).normalized())>0.38

func try_ai_volley(p:CharacterBody3D)->bool:
	if not ai_volley_contact(p): return false
	if offside_contact(p,"volley"): return true
	var side:float=-1.0 if p.team==0 else 1.0
	var keeper:=team_keeper(1-p.team)
	var target:=Vector3(-2.0 if not is_instance_valid(keeper) or keeper.position.x>=0 else 2.0,0,side*52.5)
	var distance:=flat(target-ball.position).length()
	if distance<1.0 or distance>25.0: return false
	var incoming:=flat(ball.linear_velocity-p.velocity).length()
	var speed:=clampf(20.0*p.skill("shot")+minf(3.5,incoming*0.12),17.0,26.0)
	var flight:float=(exp(Football.AIR_DRAG*distance)-1.0)/(Football.AIR_DRAG*speed)
	var lift:=clampf((1.32-ball.position.y)/flight+4.9*flight,0.7,6.4)
	return schedule_kick(p,target,speed,lift,0.0,"shot",null,false,false,"",false,false,false,"VOLE")

func ai_header_meeting(p:CharacterBody3D)->Vector3:
	if absf(ball.spin)>1.8: return Vector3.INF
	var speed:=flat(ball.linear_velocity).length()
	var direction:=flat(ball.linear_velocity).normalized()
	var elapsed:float=p.HEADER_DURATION-p.header_time if p.header_time>0.0 else 0.0
	var best:=Vector3.INF
	var best_cost:=INF
	for time in [0.10,0.16,0.22,0.28,0.34]:
		var t:float=time
		var phase:=elapsed+t
		if phase>=p.HEADER_DURATION: continue
		var jump:=maxf(0.0,p.JUMP_SPEED*phase-0.5*p.JUMP_GRAVITY*phase*phase)
		if jump<0.09: continue
		var ball_y:float=ball.position.y+ball.linear_velocity.y*t-4.9*t*t
		var head_y:float=p.position.y+1.69*p.rig.scale.y+jump
		var vertical:=absf(ball_y-head_y)
		if vertical>0.33: continue
		var travel:=FirstTouch.travel_distance(speed,ball.linear_velocity.y,ball.position.y,t,Football.GROUND_DRAG,Football.AIR_DRAG,Football.RADIUS)
		var point:Vector3=flat(ball.position)+direction*travel-p.facing*0.12
		var expected:=flat(p.position+p.velocity*t)
		var gap:=point.distance_to(expected)
		# Header approach acceleration is intentionally limited during the
		# ballistic jump. Reject intercepts outside a small reachable cone.
		if gap>0.45+3.2*t*t: continue
		var cost:=gap+vertical
		if cost<best_cost:
			best_cost=cost
			best=point
	return best

# Manual aerial technique is decided at actual foot/ball geometry, not
# by inventing possession or a button animation. Ordinary headers retain
# their original jump/contact gate when a boot cannot reach the ball.
func manual_air_shot_style(p:CharacterBody3D)->String:
	if not is_instance_valid(p) or p.is_keeper or p.discipline_dismissed or ball.freeze or carrier!=null or restart!="" or p.slide_time>0.0 or p.slide_recovery>0.12 or p.header_time>0.0: return ""
	var offset:=flat(ball.position-p.position)
	var height:float=ball.position.y-p.position.y
	var falling:float=ball.linear_velocity.y
	if height>=1.01 and height<=1.33 and offset.length()>=0.15 and offset.length()<=0.70 and falling<=-0.55 and p.stamina>=0.18:
		var goal:=flat(Vector3(0,0,-52.5 if p.team==0 else 52.5)-p.position).normalized()
		if offset.normalized().dot(p.facing)<=-0.35 and goal.dot(p.facing)<=-0.35: return "RÖVEŞATA"
	if height>0.16 and height<=0.50 and offset.length()<=0.84 and absf(falling)>=0.60 and offset.dot(p.facing)>=-0.02: return "YARIM VOLE"
	if height>0.53 and height<=1.13 and falling<0.0 and offset.length()<0.94: return "VOLE"
	return "KAFA" if can_request_header(p) else ""

func manual_air_shot_input(p:CharacterBody3D)->bool:
	return p==user and (queued_action=="ŞUT" or controls.actions.has("ŞUT"))

func can_request_header(p:CharacterBody3D) -> bool:
	return is_instance_valid(p) and not p.is_keeper and p.header_lock<=0.0 and p.slide_time<=0.0 and not ball.freeze and carrier==null and ball.position.y>0.92 and flat(p.position-ball.position).length()<5.5 and ball.linear_velocity.y<3.5

func resolve_header(p:CharacterBody3D) -> bool:
	if not p.header_ready() or ball.freeze or carrier!=null or cooldown>0.0:
		return false
	var head:Vector3=p.position+p.facing*p.header_reach()
	head.y=p.header_height()
	# Real contact radius, height and jump phase; missing the ball does nothing.
	var distance:float=head.distance_to(ball.position)
	if distance>0.39 or ball.position.y<1.38:
		return false
	var direction:Vector3=flat(p.header_direction).normalized()
	if direction.length_squared()<0.1:
		direction=p.facing
	var forward:float=-1.0 if p.team==0 else 1.0
	var shot:bool=p.position.z*forward>25.0 and absf(p.position.x)<19.0 and direction.z*forward>0.35
	# Offside is evaluated from the preceding release's snapshot before
	# awarding an actual header contact, not after the new snapshot.
	if offside_contact(p,"header"): return true
	var contact_quality:=clampf(1.0-distance/0.39,0.0,1.0)
	var impact_speed:float=lerpf(8.0,16.0,contact_quality)*p.skill("physical")+minf(2.0,flat(ball.linear_velocity).length()*0.08)
	pass_awaited=false
	ground_pass_active=false
	record_kick(p,"shot" if shot else "pass")
	snapshot(p)
	if shot:
		match_shots[p.team]+=1
		if p!=user: diag_inc("ai_header_shots",p.team)
	else:
		match_passes[p.team]+=1
		diag_inc("user_pass_attempts" if p==user else "ai_pass_attempts",p.team)
		pass_awaited=true
		last_pass_side=p.team
		last_pass_distance=impact_speed
	aerial_cushioned=false
	p.header_resolved=true
	if p.anim_bridge.active==p.AnimBridge.Action.HEADER: p.anim_bridge.contact()
	release_player=p
	intended_receiver=null
	receive_window=0.0
	keeper_contact_latched.assign([false,false])
	if diagnostics_enabled:
		trace_log().kick(clock,"shot" if shot else "pass",ball.position,ball.linear_velocity,p.team,p.jersey_number,ball.position,direction*impact_speed+Vector3.UP*lerpf(0.6,-1.5,contact_quality),-1,"header")
	ball.strike(direction,impact_speed,lerpf(0.6,-1.5,contact_quality),0.0)
	analysis_release(p,"shot" if shot else "pass",Vector3.INF)
	if shot:
		capture_shot(p,direction*impact_speed+Vector3.UP*lerpf(0.6,-1.5,contact_quality),0.0,"KAFA")
	last_touch=p.team
	touch_delay=0.28
	cooldown=0.25
	sounds.ball_contact("shot" if shot else "pass",ball.position,p.team,impact_speed)
	if is_instance_valid(set_piece_runs): set_piece_runs.finish_flight()
	if p==user:
		notice="Kafa vuruşu"
		notice_time=1.0
	return true

# One pending field kick: possession is not reserved. Opponents continue
# to challenge and the actual contact uses current state at release.
var pending_kick:Dictionary={}
var windup_releases:=0
var windup_cancels:=0
var windup_last_ticks:=0
var timed_release_style:=""
var timed_release_action:=""
var releasing_windup:=false

func cancel_kick_windup()->void:
	if pending_kick.is_empty(): return
	var actor:CharacterBody3D=pending_kick.get("actor")
	if is_instance_valid(actor): actor.cancel_kick_windup()
	pending_kick.clear()
	windup_cancels+=1

func kick_windup_valid(p:CharacterBody3D,kind:String,loose:bool=false)->bool:
	if not is_instance_valid(p) or not p in active_roster or restart!="" or ball.freeze or finished or (p==user and not on_field): return false
	if carrier!=p and not (loose and carrier==null): return false
	if p.slide_time>0 or p.header_time>0 or cooldown>0.0001: return false
	var reach:=1.40 if carrier==p else 1.10
	return flat(p.position-ball.position).length()<=reach and ball.position.y<=0.72

func kick_metrics(p:CharacterBody3D,event:String,count_ai:bool,called:bool,receiver:CharacterBody3D)->void:
	if count_ai: passes+=1
	if event=="long_shot":
		last_long_shot[p.team]=clock
	elif event!="":
		diag_inc(event,p.team)
		if event=="wide_switches": diag_inc("wide_outlets",p.team)
		if diagnostics_enabled: trace_log().tag(clock,event,ball.position,ball.linear_velocity,p.team)
	if called:
		request=0
		cross_request=false
		notice=("Orta sana geliyor" if event=="ai_requested_crosses" else "Pas sana geliyor") if receiver==user else "Takım arkadaşına pas"
		notice_time=1.1

func schedule_kick(p:CharacterBody3D,target:Vector3,strength:float,loft:float,curl:float=0.0,kind:String="pass",receiver:CharacterBody3D=null,cross:bool=false,ground_pass:bool=false,event:String="",count_ai:bool=false,called:bool=false,aimed_ground:bool=false,ai_style:String="",forecast_aerial:bool=false)->bool:
	if not pending_kick.is_empty(): return false
	# Actual first-time redirects, airborne volleys and keeper distribution
	# already have a physical contact now; delaying would miss that ball.
	aimed_ground=aimed_ground or (ground_pass and called and receiver==user)
	var style:String=queued_style if manual_actor(p) else ai_style
	var power_windup:bool=kind=="shot" and style==ShotTechnique.POWER_STYLE
	if power_windup and (carrier!=p or ball.position.y>0.55): return false
	var quick:bool=not power_windup and ((manual_actor(p) and redirect_ready and carrier==p) or p.is_keeper or (carrier==null and kind=="shot" and (ball.position.y>0.55 or (manual_actor(p) and manual_air_shot_style(p)=="YARIM VOLE"))))
	if quick:
		if kick(p,target,strength,loft,curl,kind,receiver,cross,ground_pass,aimed_ground,ai_style,forecast_aerial):
			kick_metrics(p,event,count_ai,called,receiver)
			return true
		return false
	var loose:bool=carrier==null
	if not kick_windup_valid(p,kind,loose): return false
	var action:String=str(active_pass_intent.get("action",queued_action)) if manual_actor(p) else ""
	# A non-predictive delayed delivery preserves its explicit pace ratio
	# against the SAME actor contact profile used during release. Predictive
	# deliveries solve their complete speed afresh at contact instead.
	var speed_ratio:=1.0
	if ground_pass and not aimed_ground and is_instance_valid(receiver):
		speed_ratio=strength/maxf(0.001,pass_speed_for_actor(p,target,action=="ARA PAS",action=="SERT PAS"))
	var ticks:int=ShotTechnique.POWER_WINDUP_TICKS if power_windup else (6 if kind=="shot" else (5 if cross or not ground_pass else 4))
	if p.identity.has("weak_foot") and p.has_method("set_contact_foot"): p.call("set_contact_foot",contact_foot(p))
	if not p.begin_kick_windup(clampf(strength/Tuning.KICK_MAX_SPEED,0,1),kind,style,cross,ticks): return false
	pending_kick={"actor":p,"target":target,"strength":strength,"loft":loft,"curl":curl,"kind":kind,"receiver":receiver,"receiver_start":receiver.position if is_instance_valid(receiver) else Vector3.ZERO,"had_receiver":is_instance_valid(receiver),"cross":cross,"ground":ground_pass,"speed_ratio":speed_ratio,"ticks":ticks,"style":style,"action":action,"loose":loose,"event":event,"count_ai":count_ai,"called":called,"aimed_ground":aimed_ground,"pass_intent":active_pass_intent.duplicate(true),"route_through":queued_action=="ARA PAS" if manual_actor(p) else (called and through_request)}
	if power_windup and p==user:
		notice="Güçlü şut hazırlanıyor"
		notice_time=0.40
	return true

func advance_kick_windup()->void:
	if pending_kick.is_empty(): return
	var p:CharacterBody3D=pending_kick.actor
	if not kick_windup_valid(p,pending_kick.kind,pending_kick.loose) or p.anim_bridge.windup_ticks<=0:
		cancel_kick_windup()
		return
	if not p.anim_bridge.advance_windup(): return
	var plan:=pending_kick
	pending_kick={}
	timed_release_style=plan.style
	timed_release_action=plan.action
	releasing_windup=true
	var receiver:CharacterBody3D=plan.receiver if is_instance_valid(plan.receiver) and plan.receiver in active_roster else null
	var target:Vector3=plan.target
	var strength:float=plan.strength
	if is_instance_valid(receiver) and not receive_eligible(receiver): receiver=null
	if plan.ground and plan.aimed_ground and is_instance_valid(receiver):
		# Recompute from the actual boot position and the receiver's live
		# velocity, with the same chosen recipient and never a new target.
		var resolved:=controlled_route(p,receiver,plan.action=="ARA PAS" if manual_actor(p) else bool(plan.route_through),plan.action=="SERT PAS",float(plan.pass_intent.get("charge",0.5)),plan.pass_intent.get("heading",Vector3.ZERO),bool(plan.pass_intent.get("target_lock",false)))
		target=resolved.point
		strength=resolved.speed
		if bool(plan.pass_intent.get("target_lock",false)) and not bool(resolved.feasible):
			# The original receiver may become unreachable during windup.
			# Release only into recoverable input-directed space; do not
			# promise possession or silently substitute another teammate.
			var charge:=float(plan.pass_intent.get("charge",0.5))
			var through:bool=plan.action=="ARA PAS"
			var driven:bool=plan.action=="SERT PAS"
			target=directed_space(flat(ball.position),plan.pass_intent.heading,Delivery.charge_range(charge,through,false))
			strength=space_pass_speed(p,target,through,driven,charge)
			receiver=null
			plan.pass_intent["reason"]="manual_space"
	elif plan.ground and plan.aimed_ground and bool(plan.get("had_receiver",false)) and not is_instance_valid(receiver) and bool(plan.pass_intent.get("target_lock",false)):
		var charge:=float(plan.pass_intent.get("charge",0.5))
		target=directed_space(flat(ball.position),plan.pass_intent.heading,Delivery.charge_range(charge,plan.action=="ARA PAS",false))
		strength=space_pass_speed(p,target,plan.action=="ARA PAS",plan.action=="SERT PAS",charge)
		plan.pass_intent["reason"]="manual_space"
	elif plan.ground and is_instance_valid(receiver):
		# Keep the planned sector/space intent while following only the
		# recipient's actual short movement since the decision.
		target+=flat(receiver.position-Vector3(plan.receiver_start)).limit_length(0.80)
		target.x=clampf(target.x,-33.0,33.0)
		target.z=clampf(target.z,-50.0,50.0)
		strength=clampf(pass_speed_for_actor(p,target,plan.action=="ARA PAS",plan.action=="SERT PAS")*float(plan.speed_ratio),GroundPass.MIN_SPEED,GroundPass.MAX_SPEED)
	if bool(plan.get("lob_route",false)):
		if not is_instance_valid(receiver): plan.erase("aerial_target")
		var lob_aim:=pass_aim(p,receiver,bool(plan.get("lob_through",plan.route_through)),true) if is_instance_valid(receiver) else target
		if not is_instance_valid(receiver) and bool(plan.pass_intent.get("manual",false)):
			var range_hint:=flat(target-ball.position).length()
			if bool(plan.get("had_receiver",false)) and bool(plan.pass_intent.get("target_lock",false)):
				range_hint=Delivery.charge_range(float(plan.pass_intent.get("charge",0.5)),bool(plan.get("lob_through",false)),true)
				plan.pass_intent["reason"]="manual_space"
			lob_aim=directed_space(flat(ball.position),plan.pass_intent.heading,range_hint)
		var lob:=lob_launch(p,lob_aim)
		if is_instance_valid(receiver) and bool(plan.pass_intent.get("target_lock",false)):
			var route:=locked_lob_route(p,receiver,bool(plan.get("lob_through",plan.route_through)))
			if route.feasible:
				lob_aim=route.point
				lob=route.launch
			else:
				receiver=null
				plan.erase("aerial_target")
				lob_aim=directed_space(flat(ball.position),plan.pass_intent.heading,Delivery.charge_range(float(plan.pass_intent.get("charge",0.5)),bool(plan.get("lob_through",false)),true))
				lob=lob_launch(p,lob_aim)
				plan.pass_intent["reason"]="manual_space"
		target=lob_aim
		strength=lob.speed
		plan.loft=lob.lift
		if is_instance_valid(receiver): plan["aerial_target"]=target
	if bool(plan.get("ai_wide_route",false)):
		# Same selected runner, but re-evaluate his attainable landing point
		# at the real foot contact. A late running direction can no longer
		# send the cross several metres behind a teammate.
		if is_instance_valid(receiver):
			var route:=wide_delivery_launch(p,receiver)
			if not route.is_empty():
				target=route.aim
				strength=route.speed
				plan.loft=route.lift
				plan["aerial_target"]=route.landing
			else:
				# No feasible new flight: release the initially accepted
				# physically valid route, without replacing the recipient.
				plan.erase("aerial_target")
		else:
			plan.erase("aerial_target")
			plan.pass_intent["no_auto_receiver"]=true
	if plan.has("release_ray"):
		target=ball.position+Vector3(plan.release_ray)*float(plan.release_range)
	elif plan.kind=="shot" and plan.has("shot_world_direction"):
		target=ball.position+Vector3(plan.shot_world_direction)*float(plan.shot_ray_length)
	active_pass_intent=plan.get("pass_intent",{})
	if plan.event=="boundary_clearances":
		# A defensive clearance deliberately has no named receiving player.
		# The old generic nearest-target fallback invented a teammate chasing
		# an intended pass toward the touchline. Let normal loose-ball AI
		# pursue the actual trajectory, without assigning artificial control.
		active_pass_intent["no_auto_receiver"]=true
		active_pass_intent["reason"]="defensive_clearance"
	if bool(active_pass_intent.get("manual",false)) and not plan.cross:
		var heading:Vector3=active_pass_intent.heading
		var alignment_floor:=float(active_pass_intent.get("min_alignment",MANUAL_PASS_CONE))
		if not inside_pass_cone(target,heading,alignment_floor):
			# The locked receiver crossed the selected corridor during
			# windup. Assisted passes have their own stricter angle bound.
			# Never silently substitute another receiver or rotate the pass.
			var reach:=flat(target-ball.position).length()
			target=directed_space(flat(ball.position),heading,reach)
			receiver=null
			active_pass_intent["reason"]="assist_cone_replan" if int(active_pass_intent.get("assist_level",0))>0 else "manual_cone_replan"
			if plan.ground: strength=space_pass_speed(p,target,plan.action=="ARA PAS",plan.action=="SERT PAS",float(active_pass_intent.get("charge",0.5)))
			elif bool(plan.get("lob_route",false)):
				var fallback_lob:=lob_launch(p,target)
				strength=fallback_lob.speed
				plan.loft=fallback_lob.lift
				plan.erase("aerial_target")
	if plan.has("locked_cross"):
		var lock:Dictionary=plan.locked_cross
		var heading:Vector3=lock.heading
		var cross_release:=locked_cross_plan(p,receiver,heading,lock.power,lock.technique)
		if cross_release.is_empty():
			cross_release=cross_plan(p,heading,lock.power,lock.technique)
			receiver=null
			plan.erase("aerial_target")
		else:
			plan["aerial_target"]=cross_release.target
		target=cross_release.aim
		strength=cross_release.power
		plan.loft=cross_release.lift
		plan.curl=cross_release.spin
	if plan.has("cross_assist"):
		# Direction-only assistance uses the queued camera heading and
		# same recipient. Validation may restore the original launch ray.
		var cross_release:=release_cross_assist(p,plan,receiver)
		target=cross_release.aim
		receiver=cross_release.receiver
		active_pass_intent=cross_release.intent
		if not is_instance_valid(receiver): plan.erase("aerial_target")
	if bool(plan.get("outside_route",false)):
		# Recalculate curved flight at actual contact and current team spacing,
		# after the ordinary manual-cone validation. Never rotate the target
		# behind the selected player's own input.
		if is_instance_valid(receiver):
			target=Vector3(plan.outside_target)+flat(receiver.position-Vector3(plan.receiver_start)).limit_length(0.80)
			if bool(active_pass_intent.get("manual",false)) and not inside_pass_cone(target,active_pass_intent.heading,MANUAL_PASS_CONE):
				target=directed_space(flat(ball.position),active_pass_intent.heading,flat(target-ball.position).length())
				receiver=null
		var route:=outside_pass_launch(p,target,float(active_pass_intent.get("charge",0.5)))
		target=route.aim
		strength=route.speed
		plan.loft=route.lift
		plan.curl=route.spin
		plan["aerial_target"]=target
	var success:=kick(p,target,strength,plan.loft,plan.curl,plan.kind,receiver,plan.cross,plan.ground,bool(plan.aimed_ground),str(plan.style) if not manual_actor(p) else "",plan.has("aerial_target"))
	active_pass_intent={}
	releasing_windup=false
	timed_release_style=""
	timed_release_action=""
	if success:
		windup_releases+=1
		windup_last_ticks=plan.ticks
		if plan.has("aim_deviation"): last_shot_deviation_deg=plan.aim_deviation
		kick_metrics(p,plan.event,plan.count_ai,plan.called,receiver)
	else:
		p.cancel_kick_windup()
		windup_cancels+=1

func kick(p: CharacterBody3D, target: Vector3, strength: float, loft: float, curl: float = 0.0, kind:String="pass", receiver:CharacterBody3D=null,cross:bool=false, ground_pass:bool=false,aimed_ground:bool=false,ai_style:String="",forecast_aerial:bool=false) -> bool:
	if not is_instance_valid(p) or p.discipline_dismissed: return false
	if is_instance_valid(receiver) and not receive_eligible(receiver): receiver=null
	var hands:bool=p.is_keeper and carrier==p and p.keeper_hands and kind=="pass"
	ground_pass=ground_pass and kind=="pass" and not hands and not cross and absf(curl)<0.001 and loft<=0.30 and ball.position.y<0.20
	var reach:=1.40 if carrier==p else 1.10
	var aerial_style:=manual_air_shot_style(p) if manual_actor(p) and kind=="shot" else ""
	var overhead:=aerial_style=="RÖVEŞATA" and (queued_style=="RÖVEŞATA" or ai_style=="RÖVEŞATA")
	var volley:=kind=="shot" and carrier==null and ball.linear_velocity.y<0 and flat(p.position-ball.position).length()<0.94 and (manual_actor(p) or (ai_style=="VOLE" and ai_volley_contact(p)))
	if not manual_actor(p) and ai_style=="VOLE" and not volley: return false
	var contact_height:=1.35 if overhead else (1.15 if volley or hands else 0.72)
	if cooldown > 0 or flat(p.position-ball.position).length() > reach or ball.position.y > contact_height:
		return false
	if is_instance_valid(carrier) and carrier != p and flat(p.position-ball.position).length()>0.60:
		return false
	if not releasing_windup: cancel_kick_windup()
	var d := flat(target-ball.position).normalized()
	if d.length_squared() < 0.1:
		d = p.facing
	var distribution:=""
	# The prepared boot, rather than a late lateral ball movement, owns
	# the inside/outside spin and weak-foot contact of special shots.
	var locked_foot:int=p.active_contact_foot if releasing_windup and kind=="shot" and timed_release_style in ["PLASE","DIŞ","AŞIRT",ShotTechnique.POWER_STYLE] else -1
	if not ground_pass and not hands:
		strength*=weak_contact_factor(p,locked_foot)
	if hands:
		var distance:=flat(target-ball.position).length()
		if distance<13:
			distribution="roll_short"
			strength=clampf(strength,8,14)
			loft=-1.8
		elif distance<27:
			distribution="throw_out"
			strength=clampf(strength,14,20)
			loft=clampf(4.9*distance/strength-0.6,2.3,6.5)
		else:
			distribution="drop_kick"
			strength=clampf(18+distance*0.16,22,28)
			loft=clampf(distance*0.20,6,10)
	var redirect:bool=p==user and queued_action in ["PAS","SERT PAS","ARA PAS"] and redirect_ready and carrier==user
	if redirect:
		var reverse:=smoothstep(0.7071,1.0,-d.dot(p.facing))
		var imbalance:=clampf(absf(p.turn_lean)/0.18,0.0,1.0)
		var penalty:=reverse*(0.12+0.08*imbalance)
		if not aimed_ground:
			strength*=1.0-penalty
			d=d.rotated(Vector3.UP,penalty*0.35*(1 if p.kick_leg==1 else -1))
	redirect_ready=false
	aerial_cushioned=false
	record_kick(p,kind)
	snapshot(p)
	intended_receiver=null
	release_player=p
	receive_window=0.0
	pass_awaited=false
	ground_pass_active=false
	route_receive_target=Vector3.INF
	route_receive_remaining=0.0
	aerial_route_active=false
	aerial_route_refresh_frame=-100
	aerial_contest_frame=-100
	aerial_contest_actor=null
	aerial_contest_point=Vector3.INF
	if kind=="pass":
		match_passes[p.team]+=1
		diag_inc("user_pass_attempts" if p==user else "ai_pass_attempts",p.team)
		var nearest_target:=INF
		for teammate in ([] if aimed_ground or bool(active_pass_intent.get("manual",false)) or bool(active_pass_intent.get("no_auto_receiver",false)) else active_roster):
			if teammate==p or teammate.team!=p.team or not receive_eligible(teammate):
				continue
			var predicted:=flat(teammate.position+teammate.velocity*0.35)
			var gap:=predicted.distance_squared_to(flat(target))
			if gap<nearest_target:
				nearest_target=gap
				intended_receiver=teammate
		if is_instance_valid(receiver) and receiver!=p and receiver.team==p.team:
			intended_receiver=receiver
		receive_window=clampf(GroundPass.time_for(flat(target-ball.position).length(),strength)+0.75,0.7,5.0) if ground_pass else clampf(flat(target-ball.position).length()/maxf(6.0,strength*0.72)+0.8,0.7,5.0)
		pass_awaited=true
		last_pass_side=p.team
		last_pass_distance=flat(target-ball.position).length()
		if (aimed_ground or bool(active_pass_intent.get("manual",false))) and ground_pass and is_instance_valid(receiver):
			route_receive_target=flat(target)
			route_receive_remaining=GroundPass.time_for(flat(target-ball.position).length(),strength)
	elif kind=="shot":
		match_shots[p.team]+=1
	keeper_contact_latched.assign([false,false])
	var kick_limit:=ShotTechnique.POWER_MAX_SPEED if kind=="shot" and (timed_release_style==ShotTechnique.POWER_STYLE or ai_style==ShotTechnique.POWER_STYLE or (manual_actor(p) and queued_style==ShotTechnique.POWER_STYLE)) else Tuning.KICK_MAX_SPEED
	if diagnostics_enabled:
		trace_log().kick(clock,kind,ball.position,ball.linear_velocity,p.team,p.jersey_number,target,d*clampf(strength,Tuning.KICK_MIN_SPEED,kick_limit)+Vector3.UP*loft,intended_receiver.jersey_number if is_instance_valid(intended_receiver) else -1)
	ground_pass_active=ground_pass
	chase_air_refresh=-1.0
	var released_velocity:Vector3=ball.strike(d,clampf(strength,Tuning.KICK_MIN_SPEED,kick_limit),loft,curl,ground_pass)
	var observed_target:=target
	if (forecast_aerial or (cross and manual_actor(p))) and is_instance_valid(intended_receiver):
		var flight:=SetPieceTarget.forecast(ball.position,released_velocity,ball.spin)
		if bool(flight.airborne) and float(flight.seconds)>0.0:
			observed_target=flat(Vector3(flight.endpoint))
			# Off-mode crosses retain their existing free receiver chase.
			# Both modes observe the same physical flight endpoint.
			receive_window=maxf(receive_window,float(flight.seconds)+0.75)
			if forecast_aerial:
				route_receive_target=observed_target
				route_receive_remaining=float(flight.seconds)
				aerial_route_active=true
	if kind=="pass":
		var heading:Vector3=active_pass_intent.get("heading",flat(target-ball.position).normalized())
		pass_intent_record(p,target,intended_receiver,heading,str(active_pass_intent.get("reason","fallback_nearest")),clampf(strength,Tuning.KICK_MIN_SPEED,Tuning.KICK_MAX_SPEED),str(active_pass_intent.get("action","PAS")),observed_target)
	analysis_release(p,kind,observed_target)
	# PhysicsServer publishes the actual impulse velocity on the next tick.
	# Preserve only the committed release for the whistle's same-tick check.
	period_last_release={"team":p.team,"kind":kind,"clock":clock,"frame":Engine.get_physics_frames(),"velocity":released_velocity,"target":observed_target}
	if kind=="shot":
		if p!=user and volley: diag_inc("ai_volleys",p.team)
		elif p!=user and (timed_release_style=="YÜKSEK" or ai_style=="YÜKSEK"): diag_inc("ai_air_shots",p.team)
		# The recorded vector is the exact requested impulse velocity after the same
		# engine speed/spin caps; no guessing from a power-slider percentage.
		capture_shot(p,released_velocity,ball.spin,ai_style if ai_style!="" else shot_style_for(p))
	var pose_style:String=timed_release_style if releasing_windup else (queued_style if p==user and not queued_action.is_empty() else ai_style)
	if hands:
		p.keeper_hands=false
		pose_style=distribution
	elif redirect:
		pose_style="one_touch_redirect"
	elif kind=="shot" and pose_style in ["","NORMAL"]:
		var lateral:float=d.dot(p.facing.cross(Vector3.UP))*(1 if p.kick_leg==1 else -1)
		if strength>=24.0*p.skill("shot"): pose_style="GÜÇ"
		elif lateral>0.40: pose_style="DIŞ"
		elif lateral< -0.20: pose_style="PLASE"
	if p.identity.has("weak_foot") and p.has_method("set_contact_foot"): p.call("set_contact_foot",locked_foot if locked_foot>=0 else contact_foot(p))
	p.begin_kick(clampf(strength/Tuning.KICK_MAX_SPEED,0,1),flat(p.position-ball.position).length(),kind,pose_style,cross,ball.position,d)
	sounds.ball_contact("shot" if kind=="shot" else "pass",ball.position,p.team,strength)
	if p==user: impact=1.0 if kind=="shot" else 0.42
	last_touch = p.team
	observe_tactical_kick(p,intended_receiver,kind,ground_pass)
	carrier = null
	touch_delay = 0.26
	cooldown = 0.22
	return true

const MANUAL_PASS_CONE:=0.8480480962 # cos(32 degrees)
var pass_intent_log:Array[Dictionary]=[]
var pass_observation:Dictionary={}
var last_pass_intent:Dictionary={}
var active_pass_intent:Dictionary={}

func finish_pass_observation(result:String)->void:
	if pass_observation.is_empty(): return
	var row:Dictionary=pass_observation
	row["result"]=result
	row["observed_seconds"]=maxf(0.0,clock-float(row.clock))
	print("PASS_OBS ",JSON.stringify(row))
	pass_observation={}

func sample_pass_observation()->void:
	if pass_observation.is_empty(): return
	var point:Vector3=pass_observation.point
	pass_observation["min_target_gap_m"]=minf(float(pass_observation.min_target_gap_m),flat(ball.position).distance_to(point))
	var receiver_id:int=pass_observation.chosen_id
	if receiver_id>=0 and receiver_id<players.size():
		pass_observation["min_receiver_gap_m"]=minf(float(pass_observation.min_receiver_gap_m),flat(ball.position-players[receiver_id].position).length())

func directed_space(origin:Vector3,heading:Vector3,reach:float)->Vector3:
	var ray:=flat(heading).normalized()
	# Restrict the ray, not each coordinate, so a clamp cannot rotate aim.
	if absf(ray.x)>0.001: reach=minf(reach,maxf(0.0,((32.5 if ray.x>0.0 else -32.5)-origin.x)/ray.x))
	if absf(ray.z)>0.001: reach=minf(reach,maxf(0.0,((51.0 if ray.z>0.0 else -51.0)-origin.z)/ray.z))
	return origin+ray*maxf(0.05,reach)

func inside_pass_cone(point:Vector3,heading:Vector3,min_alignment:float=MANUAL_PASS_CONE)->bool:
	var path:=flat(point-ball.position)
	return path.length_squared()>0.01 and path.normalized().dot(heading)>=min_alignment

func pass_intent_record(p:CharacterBody3D,target:Vector3,receiver:CharacterBody3D,heading:Vector3,reason:String,speed:float,action:String,observed_target:Vector3=Vector3.INF)->void:
	if heading.length_squared()<0.01: heading=flat(target-ball.position).normalized()
	var point:=flat(observed_target) if observed_target.is_finite() else flat(target)
	var alignment:=clampf(flat(target-ball.position).normalized().dot(heading),-1.0,1.0)
	var lead:=point.distance_to(flat(receiver.position)) if is_instance_valid(receiver) else 0.0
	last_pass_intent={"aim_dir_cam":BoundaryTrace.v3(heading),"chosen_id":players.find(receiver) if is_instance_valid(receiver) else -1,"lead_offset_m":lead,"launch_target":BoundaryTrace.v3(flat(target)),"override_reason":reason,"action":action,"angle_deg":rad_to_deg(acos(alignment)),"target":BoundaryTrace.v3(point),"launch_speed":speed,"clock":clock,"team":p.team,"user":p==user}
	# Legacy/off diagnostics stay identical. Opt-in assistance reports
	# the setting and angular bound used for this physical release only.
	if bool(active_pass_intent.get("target_lock",false)): last_pass_intent["target_lock"]=true
	if int(active_pass_intent.get("assist_level",0))>0:
		last_pass_intent["assist_level"]=int(active_pass_intent.assist_level)
		last_pass_intent["assist_cap_deg"]=PassAssist.angle_cap(int(active_pass_intent.assist_level))
	if diagnostics_enabled:
		finish_pass_observation("next_release")
		pass_observation=last_pass_intent.duplicate(true)
		pass_observation["point"]=point
		pass_observation["min_target_gap_m"]=flat(ball.position).distance_to(point)
		pass_observation["min_receiver_gap_m"]=flat(ball.position-receiver.position).length() if is_instance_valid(receiver) else -1.0
		print("PASS_INTENT ",JSON.stringify(last_pass_intent))
		pass_intent_log.append(last_pass_intent.duplicate(true))

func select_pass_receiver(p: CharacterBody3D, through: bool = false, intent: Vector3 = Vector3.ZERO,lob:bool=false,driven:bool=false,assist_context:Dictionary={}) -> CharacterBody3D:
	var aim_direction:Vector3=flat(intent).normalized() if flat(intent).length_squared()>0.0144 else p.facing
	var best:CharacterBody3D
	var best_score:float=-INF
	var pressure_gap:=clearance(p.position,p.team)
	var pressure:=1.0-smoothstep(1.2,4.0,pressure_gap)
	var manual:=manual_actor(p) and flat(intent).length_squared()>0.0144
	var assist_level:=int(assist_context.get("level",0))
	var charge:=float(assist_context.get("power",0.5))
	var auto_lock:=manual_actor(p) and assist_level==ControlPreferences.ASSIST_AUTO
	var assist_active:=manual and PassAssist.active(assist_level,intent,float(assist_context.get("power",0.5)),through,lob,driven)
	# Only an opt-in weak, deliberate direction evaluates these extra
	# contact-ready candidates. Legacy/AI scoring below is unchanged.
	var assist_candidates:Array[Dictionary]=[]
	var legacy_plan:Dictionary={}
	for other in active_roster:
		if other==p or other.team!=p.team or other.is_keeper or not receive_eligible(other):
			continue
		if auto_lock and likely_offside(other,p.team): continue
		var offset:=flat(other.position-p.position)
		if offset.length()<1.4:
			continue
		var direction:=offset.normalized()
		var alignment:=aim_direction.dot(direction)
		var lead_plan:Variant=null
		var target:Vector3
		var air_route:Dictionary={}
		if auto_lock and lob:
			air_route=locked_lob_route(p,other,through)
			if not air_route.feasible: continue
			target=air_route.point
		elif assist_active:
			lead_plan=pass_intercept_plan(p,other,through,driven,charge)
			target=lead_plan.point
		elif (manual or auto_lock) and not lob:
			lead_plan=controlled_route(p,other,through,driven,charge,aim_direction,auto_lock,pressure_gap)
			target=lead_plan.point
			# Never lock a ball which cannot reach the predicted runner.
			if auto_lock and not bool(lead_plan.feasible): continue
		else:
			target=pass_aim(p,other,through,lob,driven)
		if manual or auto_lock:
			# The receiver may be running across the joystick sector. Compare
			# the *future meeting point*, not his old body position.
			var future:=flat(target-ball.position)
			if future.length()<1.2: continue
			alignment=future.normalized().dot(aim_direction)
			if alignment<MANUAL_PASS_CONE: continue
		var risk:=0.0 if auto_lock and lob else passing_risk(p,target,through,false,driven,float(lead_plan.speed) if auto_lock and lead_plan!=null else -1.0)
		var reception_space:=minf(5.0,clearance(target,p.team))
		var margin:=float(lead_plan.time)-lane_intercept_time(other,target) if auto_lock and lead_plan!=null else receiver_margin(p,other,target)
		if auto_lock and lob:
			# Airborne deliveries must not use a ground-only interception
			# score: a defender cannot cut a ball above head height.
			risk=aerial_delivery_risk(p,air_route.flight)
			margin=float(air_route.time)-lane_intercept_time(other,target)
		# Passing assistance chooses the safe nearby outlet in the requested
		# direction. The ball still follows its original rigid-body trajectory.
		var value:=alignment*16.0-offset.length()*0.31+reception_space*1.15-risk*(17.0+pressure*10.0)+clampf(margin,-1.0,1.0)*3.0
		if not through and offset.length()<13.0 and risk<0.42 and alignment>0.30:
			value+=2.5+pressure*2.0
		value-=maxf(0.0,offset.length()-19.0)*0.18*(0.45+pressure)
		# Respect the indicated direction; only fall back to a neighboring outlet
		# when the requested corridor is physically interceptable.
		if alignment>=0.60:
			value+=8.0
		if alignment<0.0:
			value-=8.0
		if likely_offside(other,p.team):
			value-=12.0
		# A future target beyond the defensive line is a risky run, not an
		# offside offence; snapshot() still checks actual positions at contact.
		if manual and through and not likely_offside(other,p.team):
			var side:float=-1.0 if p.team==0 else 1.0
			if target.z*side>maxf(0.0,offside_line(p.team))+2.0: value-=1.0
		if auto_lock:
			# Power chooses range even at a neutral 0.5 charge; direction
			# dominates tactical bias, but an obviously blocked lane is costly.
			var desired_range:=lerpf(7.0 if lob else 4.0,38.0 if lob else (35.0 if through else 30.0),clampf(charge,0.0,1.0))
			var range_error:=absf(flat(target-ball.position).length()-desired_range)
			value=alignment*48.0-range_error*1.25-risk*27.0+minf(3.0,reception_space)*0.6+clampf(margin,-1.0,1.0)*2.0
			if through: value+=minf(3.0,flat(other.velocity).length())
		elif manual:
			value+=alignment*24.0
			# A near outlet already wins the safe-pass and distance terms.
			# When the player deliberately holds for a long delivery, make the
			# requested range strong enough to separate two *equally open*
			# collinear runners, without bypassing the direction/risk checks.
			if absf(charge-0.5)>0.01:
				var range_weight:=lerpf(18.0,42.0,smoothstep(0.50,1.0,charge))
				value-=Delivery.target_cost(ball.position,target,aim_direction,charge,through,lob)*range_weight
		if through:
			value+=direction.z*(-1.0 if p.team==0 else 1.0)*3.5+minf(3.0,flat(other.velocity).length())
		if value>best_score:
			best_score=value
			best=other
			if assist_active:
				legacy_plan={"point":target,"speed":lead_plan.speed,"alignment":alignment}
		if assist_active and alignment>=PassAssist.min_alignment(assist_level):
			var distance:=flat(target-ball.position).length()
			var live_margin:=float(lead_plan.time)-lane_intercept_time(other,target)
			var live_risk:=passing_risk(p,target,through,false,driven,float(lead_plan.speed))
			if PassAssist.admissible(assist_level,alignment,distance,live_risk,reception_space,live_margin,bool(lead_plan.feasible),not likely_offside(other,p.team)):
				assist_candidates.append({"receiver":other,"distance":distance,"angle":PassAssist.angle_of(alignment),"risk":live_risk,"score":PassAssist.score(assist_level,alignment,live_risk,reception_space,live_margin)})
	if not assist_active or not is_instance_valid(best) or assist_candidates.is_empty():
		return best
	# The original selected sector is authoritative. An alternate must
	# remain in the opted-in tighter cone, have similar range and materially
	# improve direction or actual lane safety. Never choose a remote body.
	var legacy_target:Vector3=legacy_plan.point
	var legacy_angle:=PassAssist.angle_of(float(legacy_plan.alignment))
	var legacy_distance:=flat(legacy_target-ball.position).length()
	var legacy_risk:=passing_risk(p,legacy_target,through,false,driven,float(legacy_plan.speed))
	var legacy_offside:=likely_offside(best,p.team)
	var assisted:CharacterBody3D
	var assisted_score:float=-INF
	for candidate in assist_candidates:
		if candidate.receiver!=best and not PassAssist.may_replace(assist_level,legacy_angle,legacy_distance,legacy_risk,legacy_offside,float(candidate.angle),float(candidate.distance),float(candidate.risk)):
			continue
		if float(candidate.score)>assisted_score:
			assisted_score=float(candidate.score)
			assisted=candidate.receiver
	if is_instance_valid(assisted):
		assist_context["applied"]=true
		return assisted
	return best

func pass_aim(p:CharacterBody3D, best:CharacterBody3D, through:bool,lob:bool=false,driven:bool=false) -> Vector3:
	if not is_instance_valid(best):
		return p.position+p.facing*10
	if lob:
		# The lofted pass uses its own published trajectory/duration. Preserve
		# its earlier aim while ground-only calibration is evaluated separately.
		var aim:=flat(best.position)
		for iteration in range(3):
			var flight:float=lob_launch(p,aim).seconds
			var lead:=flat(best.velocity)*flight*(0.95 if through else 0.55)
			aim=flat(best.position)+reachable_lead(best,lead,flight)
			aim.x=clampf(aim.x,-32.5,32.5)
			aim.z=clampf(aim.z,-51,51)
		return aim
	if manual_actor(p): return pass_intercept_plan(p,best,through,driven).point
	return ground_pass_aim(p,best,Vector3(0,0,-3.5 if p.team==0 else 3.5) if through else Vector3.ZERO,through,driven)

# Match prediction uses the same stamina/acceleration envelope as player.drive.
func receiving_run_speed(p:CharacterBody3D)->float:
	return maxf(3.2,p.available_run_speed())

func receiving_accel(p:CharacterBody3D,offset:Vector3)->float:
	var existing:=flat(p.velocity)
	var acceleration:float=14.0*p.skill("physical")*sqrt(p.skill("speed"))
	if existing.length()>1.0 and offset.normalized().dot(existing.normalized())<0.15: acceleration=19.0
	return maxf(5.0,acceleration*(p.fatigue_acceleration() if p.sprint_available() else 1.0))

func reachable_lead(p:CharacterBody3D,offset:Vector3,elapsed:float)->Vector3:
	if offset.length_squared()<0.0001: return offset
	var reach:=FirstTouch.approach_distance(offset,p.velocity,receiving_run_speed(p),receiving_accel(p,offset),elapsed)
	# The final few centimeters can be a normal reaching foot. Do not add an
	# entire second sprint's worth of space to an athlete already at top speed.
	return offset.limit_length(reach+0.40)

func receive_eligible(p:CharacterBody3D)->bool:
	return not p.discipline_dismissed and p.slide_time<=0.0 and p.slide_recovery<=0.12

func contact_foot(p:CharacterBody3D)->int:
	var preferred:=0 if str(p.identity.get("dominant_foot", "left" if p.identity.get("foot","Sağ")=="Sol" else "right"))=="left" else 1
	if not p.identity.has("weak_foot") or p.is_keeper: return p.kick_leg
	var lateral:=flat(ball.position-p.position).dot(flat(p.facing).normalized().cross(Vector3.UP))
	return (0 if lateral<0.0 else 1) if absf(lateral)>0.20 else preferred

func weak_contact_factor(p:CharacterBody3D,locked_foot:int=-1)->float:
	if not p.identity.has("weak_foot") or p.is_keeper: return 1.0
	var preferred:=0 if str(p.identity.get("dominant_foot", "left" if p.identity.get("foot","Sağ")=="Sol" else "right"))=="left" else 1
	return 1.0 if (contact_foot(p) if locked_foot<0 else locked_foot)==preferred else lerpf(0.86,1.0,float(clampi(int(p.identity.weak_foot),1,5)-1)/4.0)

# LAN host overrides this with the selected player's own acknowledged
# direction, so a guest never inherits the local player's joystick.
func manual_carry_intent(p:CharacterBody3D)->Vector3:
	return controls.camera_pitch_axis(controls.movement()) if p==user else Vector3.ZERO

func pass_quality_for(p:CharacterBody3D,point:Vector3)->float:
	var quality:float=p.skill("pass")
	if not manual_actor(p): return quality*weak_contact_factor(p)
	quality=SkillEffects.pass_quality(quality)
	var heading:=flat(point-ball.position).normalized()
	var facing:=flat(p.facing).normalized()
	var reverse:=smoothstep(0.25,1.0,-heading.dot(facing))
	# Keep the measured speed profile; reduce power only for visibly
	# awkward backward body contact, and use this same value in the solver.
	return quality*(1.0-0.045*reverse)*weak_contact_factor(p)

# Preserve the exact locked generic pace profile. Only the controlled
# player's contact execution is context-sensitive, and receiver prediction
# uses the same physical speed without changing the selected sector.
func pass_speed_for_actor(p:CharacterBody3D,point:Vector3,through:bool,driven:bool,pressure_gap:float=-1.0)->float:
	var base:=ground_speed_to(point,pass_quality_for(p,point),through,driven)
	if not manual_actor(p) or p.skill("pass")>=1.0: return base
	var gap:=clearance(p.position,p.team) if pressure_gap<0.0 else pressure_gap
	var weight:=SkillEffects.hurried_weight(p.skill("pass"),flat(point-ball.position),p.facing,gap,p.stamina)
	return clampf(base*weight,GroundPass.MIN_SPEED,GroundPass.MAX_SPEED)

# One shared solver for selection, buffering and actual release. A through
# ball invites a run into space, bounded by acceleration and rolling time.
func controlled_route(p:CharacterBody3D,mate:CharacterBody3D,through:bool,driven:bool,charge:float,heading:Vector3,locked:bool,pressure_gap:float=-1.0)->Dictionary:
	var route:=pass_intercept_plan(p,mate,through,driven,charge,pressure_gap)
	if not locked or not through or manual_actor(mate) or not route.feasible: return route
	var start:=flat(mate.position)
	var origin:=flat(ball.position)
	var ray:=flat(heading).normalized()
	var run:=flat(mate.velocity)
	if run.length()>1.0 and run.normalized().dot(ray)>0.5:
		ray=ray.lerp(run.normalized(),0.55).normalized()
	var t:=float(route.time)
	var base:Vector3=route.point
	for step in 3:
		var wanted:=base-start+ray*minf(4.0,t*(1.5+charge*2.0))
		var point:=start+reachable_lead(mate,wanted,t)
		point=point.clamp(Vector3(-32.5,0,-51),Vector3(32.5,0,51))
		if not inside_pass_cone(point,heading) or (point-base).dot(ray)<0.05: break
		var speed:=clampf(pass_speed_for_actor(p,point,true,driven,pressure_gap)*Delivery.charge_scale(charge),GroundPass.MIN_SPEED,GroundPass.MAX_SPEED)
		t=GroundPass.time_for(origin.distance_to(point),speed)
		if t>=PassIntercept.HORIZON or flat(point-start).length()>reachable_lead(mate,point-start,t).length()+0.01: break
		route={"point":point,"time":t,"speed":speed,"feasible":true}
	return route

func pass_intercept_plan(p:CharacterBody3D,receiver:CharacterBody3D,through:bool,driven:bool,charge:float=0.5,known_pressure_gap:float=-1.0)->Dictionary:
	var origin:=flat(ball.position)
	var start:=flat(receiver.position)
	var velocity:=flat(receiver.velocity).limit_length(receiving_run_speed(receiver))
	if velocity.length()<0.15: velocity=Vector3.ZERO
	var waypoint:=Vector3.INF
	# Only a matching, active attacking route can shorten the extrapolation.
	# Human movement is not replaced with AI intent.
	var slot:=players.find(receiver)
	if not manual_actor(receiver) and ai_previous_carrier==p and ai_targets.has(slot):
		var candidate:Vector3=flat(ai_targets[slot])
		var offset:=candidate-start
		if velocity.length()>0.15 and offset.length()>0.2 and offset.normalized().dot(velocity.normalized())>0.90:
			waypoint=candidate
	# One exact live pressure query per low-skilled controlled solver,
	# not one roster scan for every candidate ball-flight iteration.
	var pressure_gap:=known_pressure_gap if known_pressure_gap>=0.0 else (clearance(p.position,p.team) if manual_actor(p) and p.skill("pass")<1.0 else INF)
	var speed_at:=func(point:Vector3)->float: return clampf(pass_speed_for_actor(p,point,through,driven,pressure_gap)*Delivery.charge_scale(charge),GroundPass.MIN_SPEED,GroundPass.MAX_SPEED)
	return PassIntercept.solve(origin,start,velocity,speed_at,waypoint)

func ground_pass_aim(p:CharacterBody3D, receiver:CharacterBody3D, space:Vector3=Vector3.ZERO, through:bool=false,driven:bool=false)->Vector3:
	if manual_actor(p) or (receiver==user and request>0.0 and not cross_request):
		return pass_intercept_plan(p,receiver,through or space.length()>0.1,driven).point
	var origin:=flat(ball.position)
	var start:=flat(receiver.position)
	var velocity:=flat(receiver.velocity).limit_length(7.4*receiver.skill("speed"))
	var aim:=start+space
	var waypoint:=Vector3.INF
	if formation_evolution_enabled and p==carrier and ai_previous_carrier==p and not manual_actor(p) and not manual_actor(receiver):
		var slot:=players.find(receiver)
		var committed:Vector3=flat(ai_targets.get(slot,Vector3.INF))
		if TeamAI.committed_run_route(start,velocity,committed,space): waypoint=committed
	# Bounded fixed point: iterate the time to the moving target, not a fixed
	# .24 second extrapolation. Clamp lead to what is reasonable on a pitch.
	for iteration in range(3):
		var distance:=origin.distance_to(aim)
		var speed:=ground_speed_to(aim,p.skill("pass"),through,driven)
		var flight:=GroundPass.time_for(distance,speed)
		var desired:Vector3=(velocity*clampf(flight,0.0,1.75)).limit_length(9.0)+space
		if waypoint.is_finite(): desired=TeamAI.committed_run_offset(start,velocity,waypoint,desired)
		aim=start+reachable_lead(receiver,desired,flight)
		aim.x=clampf(aim.x,-33,33)
		aim.z=clampf(aim.z,-51,51)
	return aim

# Low-level reference API: quality is the already-resolved launch ratio,
# NOT a raw controlled career attribute. Keep the locked rolling profile
# and explicit-strength/AI callers compatible. For a real live athlete's
# predicted execution, use pass_speed_for_actor or pass_intercept_plan.
func ground_pass_speed(distance:float,quality:float=1.0)->float:
	return GroundPass.speed_for(distance,quality)

func ground_speed_to(aim:Vector3,quality:float,through:bool=false,driven:bool=false)->float:
	var path:=flat(aim-ball.position)
	var distance:=path.length()
	# A held pass is still recognizably firmer, but must not become a short
	# range rocket. Normal and through pacing keep the measured .37 profile.
	var base_speed:=ground_pass_speed(distance,quality)
	var held_bonus:=minf(base_speed*0.07,1.30) if driven else 0.0
	var speed:=base_speed+held_bonus+(Tuning.PASS_THROUGH_BONUS if through else 0.0)
	var direction:=path.normalized()
	# A hard outward ball to a teammate at the chalk needs a softer arrival;
	# the current rules deliberately require close boot control at this edge.
	var edge:=0.0
	if direction.x*signf(aim.x)>0.20:
		edge=maxf(edge,smoothstep(28.0,33.0,absf(aim.x))*smoothstep(0.20,0.65,absf(direction.x)))
	if direction.z*signf(aim.z)>0.25:
		edge=maxf(edge,smoothstep(47.0,51.0,absf(aim.z))*smoothstep(0.25,0.70,absf(direction.z)))
	if edge>0:
		var cap:=GroundPass.edge_speed(distance,lerpf(14.0,8.2,edge))
		speed=minf(speed,cap)
	return minf(speed,GroundPass.MAX_SPEED)

func pass_target(p: CharacterBody3D, through: bool = false, intent: Vector3 = Vector3.ZERO) -> Vector3:
	return pass_aim(p,select_pass_receiver(p,through,intent),through)

func pass_speed(distance:float, quality:float=1.0) -> float:
	# Preserve a receiving speed at the target, accounting for rolling resistance.
	return Tuning.pass_speed(distance,quality)

# A pass into space has no guaranteed receiving boot to absorb momentum.
# Match its charge and arrival speed to the recoverable physical route.
func space_pass_speed(p:CharacterBody3D,aim:Vector3,through:bool,driven:bool,charge:float)->float:
	var speed:=clampf(pass_speed_for_actor(p,aim,through,driven)*Delivery.charge_scale(charge),GroundPass.MIN_SPEED,GroundPass.MAX_SPEED)
	var residual:=4.5 if through else (4.0 if driven else 2.5)
	return minf(speed,maxf(GroundPass.MIN_SPEED,GroundPass.edge_speed(flat(aim-ball.position).length(),residual)))

func play_pass(p: CharacterBody3D, through: bool, intent: Vector3 = Vector3.ZERO, lob:bool=false,driven:bool=false,timed:bool=false,assist_level:int=0,assist_power:float=0.5,pass_style:String="") -> bool:
	var result:=play_pass_impl(p,through,intent,lob,driven,timed,assist_level,assist_power,pass_style)
	active_pass_intent={}
	return result

func play_pass_impl(p: CharacterBody3D, through: bool, intent: Vector3 = Vector3.ZERO, lob:bool=false,driven:bool=false,timed:bool=false,assist_level:int=0,assist_power:float=0.5,pass_style:String="") -> bool:
	if pass_style=="UZAKLAŞTIR" and manual_actor(p) and p.position.z*(1.0 if p.team==0 else -1.0)>18.0:
		var heading:=flat(intent if intent.length()>0.12 else p.facing).normalized()
		# Clear a real ball toward the chosen corridor, no invented receiver.
		var aim:=directed_space(flat(ball.position),heading,lerpf(19.0,38.0,assist_power))
		active_pass_intent={"heading":heading,"manual":true,"no_auto_receiver":true,"reason":"defensive_clearance","action":"LOB","charge":assist_power}
		var pace:=lerpf(17.0,26.0,assist_power)
		var lift:=lerpf(4.8,7.2,assist_power)
		return schedule_kick(p,aim,pace,lift,0.0,"pass") if timed else kick(p,aim,pace,lift,0.0,"pass")
	var assist_context:Dictionary={"level":assist_level,"power":assist_power} if manual_actor(p) else {}
	var receiver:=select_pass_receiver(p,through,intent,lob,driven,assist_context)
	var aim:=pass_aim(p,receiver,through,lob,driven)
	if manual_actor(p) and is_instance_valid(receiver) and not lob:
		aim=controlled_route(p,receiver,through,driven,assist_power,flat(intent).normalized() if flat(intent).length()>0.12 else flat(p.facing).normalized(),assist_level==ControlPreferences.ASSIST_AUTO).point
	var manual:=manual_actor(p) and flat(intent).length()>0.12
	var heading:=flat(intent).normalized() if manual else flat(p.facing).normalized()
	var reason:="manual_cone" if manual else "fallback_nearest"
	if (manual or (manual_actor(p) and assist_level==ControlPreferences.ASSIST_AUTO)) and not is_instance_valid(receiver):
		var reach:=19.0 if lob else (13.0 if through else 9.0)
		if absf(assist_power-0.5)>0.01: reach=Delivery.charge_range(assist_power,through,lob)
		aim=directed_space(flat(ball.position),heading,reach)
		reason="clamped_bounds" if flat(aim-ball.position).length()<reach-0.01 else "manual_space"
	var action:="LOB" if lob else ("ARA PAS" if through else ("SERT PAS" if driven else "PAS"))
	active_pass_intent={"heading":heading,"reason":reason,"manual":manual,"action":action,"charge":assist_power} if manual_actor(p) else {}
	if assist_level==ControlPreferences.ASSIST_AUTO and manual_actor(p):
		active_pass_intent["reason"]="manual_cone" if is_instance_valid(receiver) else "manual_space"
		active_pass_intent["target_lock"]=true
		active_pass_intent["no_auto_receiver"]=true
		active_pass_intent["manual"]=true
	if bool(assist_context.get("applied",false)):
		# Snapshot choice, original world axis and strict angle at input.
		# Windup recalculates the same runner, never chooses a new receiver.
		active_pass_intent["reason"]="assist_low" if assist_level==ControlPreferences.ASSIST_LOW else "assist_normal"
		active_pass_intent["assist_level"]=assist_level
		active_pass_intent["min_alignment"]=PassAssist.min_alignment(assist_level)
	var speed:=clampf(pass_speed_for_actor(p,aim,through,driven)*Delivery.charge_scale(assist_power if manual_actor(p) else 0.5),GroundPass.MIN_SPEED,GroundPass.MAX_SPEED)
	if manual_actor(p) and not lob and not is_instance_valid(receiver) and (flat(intent).length()>0.12 or assist_level==ControlPreferences.ASSIST_AUTO):
		# Without an intended receiver there is no boot to stop the ball.
		# Pace the pass for a recoverable space, rather than a 9 m aim
		# rolling 30+ m past its target. Selected passes keep their profile.
		speed=space_pass_speed(p,aim,through,driven,assist_power)
	if pass_style=="DIŞ" and manual_actor(p) and not p.is_keeper and not lob:
		var curved:=outside_pass_launch(p,aim,assist_power)
		if timed:
			var accepted:=schedule_kick(p,aim,curved.speed,curved.lift,curved.spin,"pass",receiver,false,false,"",false,false,false,"",true)
			if accepted and not pending_kick.is_empty():
				pending_kick["outside_route"]=true
				pending_kick["outside_target"]=aim
			return accepted
		return kick(p,curved.aim,curved.speed,curved.lift,curved.spin,"pass",receiver,false,false,false,"",true)
	if lob:
		var launch:=lob_launch(p,aim)
		if assist_level==ControlPreferences.ASSIST_AUTO and manual_actor(p) and is_instance_valid(receiver):
			var route:=locked_lob_route(p,receiver,through)
			aim=route.point
			launch=route.launch
		if timed:
			var accepted:=schedule_kick(p,aim,launch.speed,launch.lift,0,"pass",receiver,false,false,"",false,false,false,"",manual_actor(p) and is_instance_valid(receiver))
			if accepted and not pending_kick.is_empty() and manual_actor(p):
				pending_kick["lob_route"]=true
				pending_kick["lob_through"]=through
				if is_instance_valid(receiver): pending_kick["aerial_target"]=aim
			return accepted
		return kick(p,aim,launch.speed,launch.lift,0,"pass",receiver,false,false,false,"",manual_actor(p) and is_instance_valid(receiver))
	if timed: return schedule_kick(p,aim,speed,Tuning.PASS_GROUND_LOFT if not through else Tuning.PASS_THROUGH_LOFT,0.0,"pass",receiver,false,true,"",false,false,manual_actor(p))
	return kick(p,aim,speed,Tuning.PASS_GROUND_LOFT if not through else Tuning.PASS_THROUGH_LOFT,0.0,"pass",receiver,false,true,manual_actor(p))

# Real outside-foot short flight: curve comes from the ball's existing
# Magnus term. Solve launch angle against the actual simulated landing.
func outside_pass_launch(p:CharacterBody3D,point:Vector3,power:float)->Dictionary:
	var offset:=flat(point-ball.position)
	var distance:=maxf(0.5,offset.length())
	var desired:=offset.normalized()
	if desired.length_squared()<0.01: desired=p.facing
	var ray:=desired
	var duration:=clampf(distance/lerpf(13.0,23.0,power),0.40,1.45)
	var damping:=float(ProjectSettings.get_setting("physics/3d/default_linear_damp",0.1))
	var spin:float=(1.0 if contact_foot(p)==1 else -1.0)*5.5
	var speed:=clampf(Delivery.launch_for_distance(distance,duration,damping),3.0,25.0)
	var lift:=clampf(Delivery.loft_for_height(Football.RADIUS-ball.position.y,duration,damping),1.2,7.5)
	for i in range(3):
		var flight:=SetPieceTarget.forecast(ball.position,ray*speed+Vector3.UP*lift,spin)
		var actual:=flat(Vector3(flight.endpoint)-ball.position)
		if actual.length()<0.1: break
		ray=ray.rotated(Vector3.UP,actual.signed_angle_to(desired,Vector3.UP))
		speed=clampf(speed*distance/actual.length(),3.0,25.0)
	return {"aim":flat(ball.position)+ray*distance,"speed":speed,"lift":lift,"spin":spin}

func lob_launch(p:CharacterBody3D,aim:Vector3)->Dictionary:
	var dist:=flat(aim-ball.position).length()
	var duration:=clampf(0.65+dist*0.038,0.65,2.35)
	if manual_actor(p): duration=clampf(duration*SkillEffects.delivery_time_scale(p.skill("pass")),0.65,2.35)
	var damping:=float(ProjectSettings.get_setting("physics/3d/default_linear_damp",0.1))
	return {"speed":clampf(Delivery.launch_for_distance(dist,duration,damping),3.0,28.0),"lift":Delivery.loft_for_height(Football.RADIUS-ball.position.y,duration,damping),"seconds":duration}

# Auto-lob planning uses the discrete physical landing rather than a
# continuous drag equation alone. Correct launch pace for integrator error,
# then test the same runner's acceleration envelope at the actual arrival.
func locked_lob_route(p:CharacterBody3D,mate:CharacterBody3D,through:bool)->Dictionary:
	var aim:=pass_aim(p,mate,through,true)
	var launch:=lob_launch(p,aim)
	var origin:=ball.position
	var distance:=flat(aim-origin).length()
	var ray:=flat(aim-origin).normalized()
	var flight:Dictionary={}
	for iteration in range(3):
		flight=SetPieceTarget.forecast(origin,ray*float(launch.speed)+Vector3.UP*float(launch.lift),0.0)
		var actual:=flat(Vector3(flight.endpoint)-origin).dot(ray)
		if absf(actual-distance)<0.12 or actual<0.1 or iteration==2: break
		launch.speed=clampf(float(launch.speed)*distance/actual,Tuning.KICK_MIN_SPEED,28.0)
	var point:=flat(Vector3(flight.endpoint))
	var time:=float(flight.seconds)
	var offset:=flat(point-mate.position)
	var reachable:=FirstTouch.approach_distance(offset,mate.velocity,receiving_run_speed(mate),receiving_accel(mate,offset),time)
	var feasible:bool=bool(flight.airborne) and absf(float(Vector3(flight.endpoint).y)-Football.RADIUS)<0.02 and point.distance_to(aim)<0.65 and offset.length()<=reachable+0.65 and absf(point.x)<33.7 and absf(point.z)<52.0
	return {"point":aim,"launch":launch,"flight":flight,"time":time,"feasible":feasible}

const ShotAssist=preload("res://scripts/shot_assist.gd")
var queued_shot_assist:=0
var queued_style:=""
var queued_cross_assist:=ControlPreferences.ASSIST_OFF
var last_shot_assist:Dictionary={}

func shot_assist_plan(input:Vector3,level:int)->Dictionary:
	var side:float=-1.0 if user.team==0 else 1.0
	return ShotAssist.plan(ball.position,input,user.facing,side,level,func(aim:Vector3)->bool: return clear_shot_lane(user,aim))

func shot_direction(input:Vector3,level:int=0) -> Vector3:
	if level>0: return shot_assist_plan(input,level).direction
	# Off mode is exactly the historical direction path, including its
	# small baseline goal-cone correction. New setting is independent.
	var manual:=flat(input if input.length()>0.12 else user.facing).normalized()
	var goal:=flat(Vector3(0,0,-52.5)-ball.position)
	if manual.z>=-0.01 or manual.dot(goal.normalized())<cos(deg_to_rad(Tuning.SHOT_ASSIST_ANGLE_DEG)): return manual
	var x:=ball.position.x+manual.x*goal.z/manual.z
	var assisted:=Vector3(clampf(x,-3.25,3.25)-ball.position.x,0,goal.z).normalized()
	return manual.lerp(assisted,Tuning.SHOT_ASSIST_BLEND).normalized()

func queue_user_kick(action:String, direction:Vector3, power:float, style_override:String="__CURRENT__") -> void:
	cancel_skill_move("kick")
	if not pending_kick.is_empty() and pending_kick.actor==user: return
	if action=="ŞUT": queued_shot_assist=ControlPreferences.get_assist("shot")
	# Live touch dispatch carries the immutable release style for its own
	# action. Direct keyboard/test callers keep the legacy shared style.
	queued_style=controls.style if style_override=="__CURRENT__" else style_override
	if style_override=="__CURRENT__": controls.style=""
	# Read the independent cross preference once at queue time. A
	# delayed receive/windup or camera switch cannot change this action.
	queued_cross_assist=ControlPreferences.get_assist("cross") if action=="ORTA" else ControlPreferences.ASSIST_OFF
	queued_action=action
	queued_time=0.34
	queued_direction=direction
	queued_power=power
	queued_pass_assist=ControlPreferences.get_assist("pass") if action in ["PAS","ARA PAS","SERT PAS","LOB"] else ControlPreferences.ASSIST_OFF
	if carrier==user and flat(ball.position-user.position).length()<=1.10 and ball.position.y<0.55:
		user.prepare_kick_pose(ball.position)
	try_queued_kick(0)

func try_queued_kick(dt:float) -> void:
	if queued_action.is_empty():
		return
	queued_time-=dt
	if queued_time<0.0 or defense_active():
		queued_action=""
		queued_direction=Vector3.ZERO
		queued_pass_assist=ControlPreferences.ASSIST_OFF
		return
	if not on_field or user.slide_time>0:
		queued_action=""
		queued_direction=Vector3.ZERO
		queued_pass_assist=ControlPreferences.ASSIST_OFF
		return
	if not pending_kick.is_empty(): return
	var accepted:=false
	if queued_action=="ŞUT":
		# A legitimate overhead contact is backward relative to the body.
		# With no stick request, aim toward the attacking goal, not own goal;
		# explicit manual aiming continues to win.
		if manual_air_shot_style(user)=="RÖVEŞATA" and queued_direction.length()<=0.12:
			queued_direction=flat(Vector3(0,0,-52.5 if user.team==0 else 52.5)-ball.position).normalized()
		var manual_aim:=flat(queued_direction if queued_direction.length()>0.12 else user.facing).normalized()
		var assist_plan:=shot_assist_plan(queued_direction,queued_shot_assist) if queued_shot_assist>0 else {}
		var dir:Vector3=assist_plan.direction if not assist_plan.is_empty() else shot_direction(queued_direction)
		var auto_goal:bool=assist_plan.get("reason","")=="goal_guidance"
		var contact_dir:=dir if auto_goal or queued_shot_assist==0 else manual_aim
		var shot_skill:float=user.skill("shot")
		var rival_offset:=nearest_contact_rival(user) if shot_skill<1.0 else Vector3.INF
		var pressure_gap:=rival_offset.length() if rival_offset.is_finite() else INF
		var shot_weight:=SkillEffects.hurried_weight(shot_skill,contact_dir,user.facing,pressure_gap,user.stamina,0.65)
		if queued_direction.length()>0.12 or auto_goal:
			var reference_error:=sin(clock*11.0)*clampf(1.20-shot_skill,0,0.5)*0.025
			dir=dir.rotated(Vector3.UP,SkillEffects.shot_aim_error(shot_skill,contact_dir,user.facing,user.turn_lean,rival_offset,user.stamina,reference_error))
		var aim_deviation:=rad_to_deg(acos(clampf(manual_aim.dot(dir),-1,1))) if manual_aim.length()>0.5 else 0.0
		var target:=ball.position+dir*Delivery.ray_distance_to_goal(ball.position,dir,-1.0 if user.team==0 else 1.0)
		var speed:=maxf(Tuning.SHOT_MIN,Tuning.shot_speed(queued_power,shot_skill)*shot_weight)
		# A distant automatic shot needs enough initial energy to survive
		# turf friction after landing. Keep manual and special styles intact.
		if auto_goal and queued_style=="":
			var range_to_goal:=flat(target-ball.position).length()
			var distance_floor:=lerpf(14.0,27.0,smoothstep(10.0,40.0,range_to_goal))
			# Only deliberate charged shots get long-range energy compensation.
			# A soft tap may fail to reach the goal; automatic steering must
			# never silently convert that input to a maximum-power strike.
			var charged_floor:=distance_floor*clampf(shot_skill,SkillEffects.RATING_LOW,1.0)*shot_weight
			speed=lerpf(speed,maxf(speed,charged_floor),smoothstep(0.38,0.82,queued_power))
		var lift:=Tuning.SHOT_LOW_LOFT
		if queued_power>=Tuning.SHOT_AIR_THRESHOLD:
			var distance:=Delivery.ray_distance_to_goal(ball.position,dir if auto_goal else manual_aim,-1.0 if user.team==0 else 1.0)
			var damping:=float(ProjectSettings.get_setting("physics/3d/default_linear_damp",0.1))
			var t:=clampf(Delivery.air_seconds(distance,speed,damping),0.24,1.6)
			var height:=lerpf(0.72,1.93,(queued_power-0.4)/0.6)
			lift=clampf(Delivery.loft_for_height(height-ball.position.y,t,damping),Tuning.SHOT_LOFT_MIN,Tuning.SHOT_LOFT_MAX)
		var foot:=1.0 if contact_foot(user)==1 else -1.0
		var spin:=0.0
		var aerial_style:=manual_air_shot_style(user)
		if aerial_style in ["VOLE","YARIM VOLE","RÖVEŞATA"]:
			if cooldown<=0.0 and offside_contact(user,"volley"):
				queued_action=""
				return
			queued_style=aerial_style
		elif carrier==null and ball.position.y>0.55 and ball.linear_velocity.y<0: queued_style="VOLE"
		elif queued_style in ["VOLE","YARIM VOLE","RÖVEŞATA"]: queued_style=""
		match queued_style:
			"YARIM VOLE":
				speed=clampf(speed+1.0,14.0,28.0)
				lift=1.35+queued_power*0.7
			"RÖVEŞATA":
				speed=clampf(speed*0.90+1.0,15.0,27.0)
				lift=1.65
			"VOLE":
				speed=clampf(speed+2,18,29)
				lift=2.2
			"AŞIRT","PLASE","DIŞ",ShotTechnique.POWER_STYLE:
				var technique_distance:=Delivery.ray_distance_to_goal(ball.position,dir if auto_goal else manual_aim,-1.0 if user.team==0 else 1.0)
				var plan:=ShotTechnique.profile(queued_style,queued_power,shot_skill,shot_weight,technique_distance,ball.position.y,speed,lift,contact_foot(user),weak_contact_factor(user),float(ProjectSettings.get_setting("physics/3d/default_linear_damp",0.1)))
				speed=plan.speed
				lift=plan.lift
				spin=plan.spin
				dir=dir.rotated(Vector3.UP,plan.offset)
				target=ball.position+dir*technique_distance
			"GÜÇ":
				speed=maxf(Tuning.SHOT_MIN,SkillEffects.power_shot_speed(queued_power,shot_skill)*shot_weight)
				lift=lerpf(1.8,5.1,queued_power)
		accepted=schedule_kick(user,target,speed,lift,spin,"shot")
		if accepted:
			last_shot_assist=assist_plan
			if pending_kick.is_empty(): last_shot_deviation_deg=aim_deviation
			else:
				pending_kick["aim_deviation"]=aim_deviation
				pending_kick["release_ray"]=dir
				pending_kick["release_range"]=flat(target-ball.position).length()
				if queued_shot_assist>0:
					# Lock the accepted world ray, not a stale point that can
					# rotate the intent as ball/user reposition in windup.
					pending_kick["shot_world_direction"]=dir
					pending_kick["shot_ray_length"]=flat(target-ball.position).length()
	elif queued_action=="ORTA":
		# With assistance enabled, do not run extra flight forecasts per
		# waiting frame while possession/contact/cooldown is still invalid.
		# The queue snapshot stays live until existing acceptance/expiry.
		if queued_cross_assist!=ControlPreferences.ASSIST_OFF and not user.is_keeper and not kick_windup_valid(user,"pass",carrier==null): return
		var plan:=cross_plan(user,queued_direction,queued_power,queued_style,queued_cross_assist)
		var cross_heading:=flat(queued_direction).normalized()
		if queued_direction.length()>0.12 or queued_cross_assist==ControlPreferences.ASSIST_AUTO:
			if cross_heading.length_squared()<0.01: cross_heading=flat(user.facing).normalized()
			active_pass_intent={"heading":cross_heading,"manual":true,"action":"ORTA","reason":"manual_cross","no_auto_receiver":queued_cross_assist==ControlPreferences.ASSIST_AUTO}
		accepted=schedule_kick(user,plan.aim,plan.power,plan.lift,plan.spin,"pass",plan.receiver,true)
		active_pass_intent={}
		if accepted and not pending_kick.is_empty():
			pending_kick["release_ray"]=flat(Vector3(plan.aim)-ball.position).normalized()
			pending_kick["release_range"]=flat(Vector3(plan.aim)-ball.position).length()
		if accepted and not pending_kick.is_empty() and plan.has("locked_cross"):
			pending_kick["locked_cross"]=plan.locked_cross
			pending_kick["aerial_target"]=plan.target
			pending_kick.erase("release_ray")
			pending_kick["pass_intent"]={"heading":plan.locked_cross.heading,"manual":true,"action":"ORTA","reason":"target_lock","target_lock":true,"no_auto_receiver":true}
		if accepted and not pending_kick.is_empty() and plan.has("cross_assist"):
			pending_kick["cross_assist"]=plan.cross_assist
			if bool(plan.cross_assist.airborne): pending_kick["aerial_target"]=plan.target
	else:
		if not user.is_keeper and not kick_windup_valid(user,"pass",carrier==null): return
		accepted=play_pass(user,queued_action=="ARA PAS" or (queued_action=="LOB" and queued_style=="ARA LOB"),queued_direction,queued_action=="LOB",queued_action=="SERT PAS",true,queued_pass_assist,queued_power,queued_style)
	if accepted:
		queued_action=""
		queued_time=0
		queued_direction=Vector3.ZERO
		queued_pass_assist=ControlPreferences.ASSIST_OFF

# The chosen direction is never replaced by a fixed goal coordinate.
# Power controls horizontal reach; three techniques have distinct lift/spin.
# Resolve a selected cross recipient against the same curved physical
# flight used at boot release, not a fixed target or lob-duration guess.
func locked_cross_plan(p:CharacterBody3D,mate:CharacterBody3D,heading:Vector3,power:float,technique:String)->Dictionary:
	if not is_instance_valid(mate) or not receive_eligible(mate): return {}
	var point:=pass_aim(p,mate,false,true)
	var result:Dictionary={}
	for i in range(3):
		if not inside_pass_cone(point,heading): return {}
		result=cross_plan(p,heading,power,technique,ControlPreferences.ASSIST_OFF,point)
		if not inside_pass_cone(result.aim,heading): return {}
		if technique=="SERT" or i==2: break
		var ray:=flat(Vector3(result.aim)-ball.position).normalized()
		var flight:=SetPieceTarget.forecast(ball.position,ray*float(result.power)+Vector3.UP*float(result.lift),float(result.spin))
		var seconds:=float(flight.seconds)
		if seconds<=0.0: return {}
		point=flat(mate.position)+reachable_lead(mate,flat(mate.velocity)*seconds,seconds)
		point.x=clampf(point.x,-32.5,32.5)
		point.z=clampf(point.z,-51.0,51.0)
	result.receiver=mate
	return result

func cross_plan(p:CharacterBody3D,manual:Vector3,power:float,technique:String,assist_mode:int=ControlPreferences.ASSIST_OFF,locked_target:Vector3=Vector3.INF)->Dictionary:
	var charge:=clampf(power,0.20,1.0)
	var origin:=flat(ball.position)
	if assist_mode==ControlPreferences.ASSIST_AUTO and manual_actor(p) and not p.is_keeper:
		var heading:=flat(manual if manual.length()>0.12 else p.facing).normalized()
		var mate:=select_pass_receiver(p,false,heading,true,false,{"level":ControlPreferences.ASSIST_AUTO,"power":power})
		var result:=locked_cross_plan(p,mate,heading,power,technique)
		if not result.is_empty():
			result["locked_cross"]={"heading":heading,"power":power,"technique":technique}
			return result
		var fallback:=cross_plan(p,heading,power,technique,ControlPreferences.ASSIST_OFF)
		fallback.receiver=null
		return fallback
	var distance:=lerpf(8.0,39.0,charge)
	var direction:Vector3=flat(manual).normalized() if manual.length()>0.12 else p.facing
	var receiver:CharacterBody3D=null
	if manual.length()<=0.12:
		receiver=select_pass_receiver(p,false,Vector3(-signf(origin.x),0,-0.4 if p.team==0 else 0.4))
		if is_instance_valid(receiver):
			direction=flat(receiver.position+receiver.velocity*0.65-origin).normalized()
	if direction.length_squared()<0.01: direction=Vector3.FORWARD if p.team==0 else Vector3.BACK
	var target:Vector3=Delivery.bounded_ray(origin,direction,distance,33.0,51.0) if manual.length()>0.12 else origin+direction*distance
	if locked_target.is_finite(): target=locked_target
	target.x=clampf(target.x,-33.0,33.0)
	target.z=clampf(target.z,-51.0,51.0)
	distance=maxf(1.0,origin.distance_to(target))
	direction=(target-origin).normalized()
	var duration:=clampf(distance/lerpf(13.0,20.0,charge),0.72,2.5)
	var spin:=0.0
	match technique:
		"SERT": duration=clampf(distance/lerpf(16.0,24.0,charge),0.43,1.65)
		"YÜKSEK": duration=minf(2.9,duration+0.50)
		"KAVİS": spin=(1.0 if p.kick_leg==1 else -1.0)*6.0
		_: spin=(1.0 if p.kick_leg==1 else -1.0)*1.8
	if p==user and technique!="SERT":
		duration=clampf(duration*SkillEffects.delivery_time_scale(p.skill("pass")),0.50,2.9)
	var lift:=0.35 if technique=="SERT" else clampf(duration*4.95,2.0,11.0)
	var delivery_quality:float=SkillEffects.pass_quality(p.skill("pass")) if p==user else p.skill("pass")
	var speed:=clampf(GroundPass.speed_for(distance,delivery_quality)+1.0,7.0,24.0) if technique=="SERT" else clampf((exp(Football.AIR_DRAG*distance)-1.0)/(Football.AIR_DRAG*duration),5.0,27.0)
	# Solve the actual curved flight against the requested destination.
	for iteration in range(0 if technique=="SERT" else 3):
		var forecast:=SetPieceTarget.forecast(ball.position,direction*speed+Vector3.UP*lift,spin)
		var actual:=flat(Vector3(forecast.endpoint)-origin)
		if actual.length()<0.1: break
		var desired:Vector3=target-origin
		direction=direction.rotated(Vector3.UP,actual.signed_angle_to(desired,Vector3.UP))
		speed=clampf(speed*desired.length()/actual.length(),5.0,27.0)
	receiver=null
	var gap:=5.5
	for mate in active_roster:
		if mate==p or mate.team!=p.team or mate.is_keeper or not receive_eligible(mate): continue
		var predicted:=flat(mate.position)+reachable_lead(mate,flat(mate.velocity)*duration,duration)
		var g:=predicted.distance_to(target)
		if g<gap:
			gap=g
			receiver=mate
	var plan:={"aim":origin+direction*distance,"power":speed,"lift":lift,"spin":spin,"receiver":receiver,"target":target}
	# The default path is returned bit-for-bit, before any extra forecast,
	# teammate scan or input modification.
	if p!=user or p.is_keeper or assist_mode not in [ControlPreferences.ASSIST_LOW,ControlPreferences.ASSIST_NORMAL] or manual.length()<=0.12 or manual.length()>=0.82:
		return plan
	return assist_cross_plan(p,flat(manual).normalized(),plan,assist_mode)

# Cross-assist is deliberately direction-only: the exact existing speed,
# loft and spin stay fixed. All estimates use the actual flight integrator.
const CROSS_ASSIST_CONE:=[0.0,14.0,20.0]
const CROSS_ASSIST_MAX_TURN:=[0.0,4.0,8.0]
const CROSS_ASSIST_BLEND:=[0.0,0.36,0.65]
const CROSS_ASSIST_MAX_GAP:=[0.0,4.5,6.0]
const CROSS_ASSIST_RADIAL_GAP:=[0.0,2.6,4.0]

func cross_assist_inside(point:Vector3,heading:Vector3,origin:Vector3,mode:int)->bool:
	var path:=flat(point-origin)
	return path.length_squared()>0.01 and path.normalized().dot(heading)>=cos(deg_to_rad(CROSS_ASSIST_CONE[mode]))

func cross_assist_in_pitch(point:Vector3)->bool:
	return point.is_finite() and absf(point.x)<33.0 and absf(point.z)<51.0

func cross_assist_flight(direction:Vector3,speed:float,lift:float,spin:float,reach:float)->Dictionary:
	var forecast:=SetPieceTarget.forecast(ball.position,direction*speed+Vector3.UP*lift,spin)
	var endpoint:=flat(Vector3(forecast.endpoint))
	var seconds:float=forecast.seconds
	if not bool(forecast.airborne):
		# A driven low cross is still the same physical rolling ball.
		# Observe the first crossing of its requested distance; using the
		# full 2.5 s rolling endpoint would overlead a nearby teammate.
		var origin:=flat(ball.position)
		var points:PackedVector3Array=forecast.points
		var sample_times:PackedFloat32Array=forecast.sample_times
		var found:=false
		for i in range(1,points.size()):
			var current:=flat(points[i])
			var previous:=flat(points[i-1])
			var far:=origin.distance_to(current)
			if far<reach: continue
			var near:=origin.distance_to(previous)
			var fraction:=clampf((reach-near)/maxf(0.001,far-near),0.0,1.0)
			endpoint=previous.lerp(current,fraction)
			seconds=lerpf(sample_times[i-1],sample_times[i],fraction)
			found=true
			break
		if not found: return {}
	if seconds<0.30 or not cross_assist_in_pitch(endpoint): return {}
	return {"point":endpoint,"seconds":seconds,"airborne":bool(forecast.airborne)}

func cross_assist_eligible(p:CharacterBody3D,mate:CharacterBody3D)->bool:
	return is_instance_valid(mate) and mate!=p and mate.team==p.team and not mate.is_keeper and active_roster.has(mate) and receive_eligible(mate) and not likely_offside(mate,p.team)

func cross_assist_receiver_point(mate:CharacterBody3D,arrival:float)->Vector3:
	var velocity:=flat(mate.velocity).limit_length(receiving_run_speed(mate))
	var lead:=reachable_lead(mate,velocity*arrival*0.90,arrival).limit_length(9.0)
	return flat(mate.position)+lead

func assist_cross_plan(p:CharacterBody3D,heading:Vector3,plan:Dictionary,mode:int)->Dictionary:
	var origin:=flat(ball.position)
	var base_direction:=flat(Vector3(plan.aim)-origin).normalized()
	var reach:=flat(Vector3(plan.target)-origin).length()
	if reach<5.0 or base_direction.length_squared()<0.90: return plan
	var speed:float=plan.power
	var lift:float=plan.lift
	var spin:float=plan.spin
	var base_flight:=cross_assist_flight(base_direction,speed,lift,spin,reach)
	if base_flight.is_empty() or not cross_assist_inside(base_flight.point,heading,origin,mode): return plan
	var base_point:Vector3=base_flight.point
	var baseline_offset:=base_point-origin
	var arrival:float=base_flight.seconds
	if baseline_offset.length()<5.0: return plan
	var chosen:CharacterBody3D=null
	var correction:=0.0
	var score:=0.15
	var max_angle:=deg_to_rad(CROSS_ASSIST_MAX_TURN[mode])
	for mate in active_roster:
		if not cross_assist_eligible(p,mate): continue
		var predicted:=cross_assist_receiver_point(mate,arrival)
		if not cross_assist_in_pitch(predicted) or not cross_assist_inside(predicted,heading,origin,mode): continue
		var path:=predicted-origin
		if absf(path.length()-baseline_offset.length())>CROSS_ASSIST_RADIAL_GAP[mode]: continue
		var old_gap:=base_point.distance_to(predicted)
		if old_gap>CROSS_ASSIST_MAX_GAP[mode]: continue
		var angle:=clampf(baseline_offset.signed_angle_to(path,Vector3.UP)*CROSS_ASSIST_BLEND[mode],-max_angle,max_angle)
		var aimed:=origin+baseline_offset.rotated(Vector3.UP,angle)
		if not cross_assist_in_pitch(aimed) or not cross_assist_inside(aimed,heading,origin,mode): continue
		if lane_intercept_time(mate,aimed)>arrival+0.18: continue
		var improvement:=old_gap-aimed.distance_to(predicted)
		if improvement>score:
			score=improvement
			chosen=mate
			correction=angle
	if not is_instance_valid(chosen): return plan
	var direction:=base_direction.rotated(Vector3.UP,correction)
	# One actual forecast validates the best rounded direction against the
	# pitch, including the real curl and drag. No re-powering the cross.
	var corrected:=cross_assist_flight(direction,speed,lift,spin,reach)
	if corrected.is_empty() or not cross_assist_inside(corrected.point,heading,origin,mode): return plan
	var prediction:=cross_assist_receiver_point(chosen,float(corrected.seconds))
	if Vector3(corrected.point).distance_to(prediction)>=base_point.distance_to(prediction)-0.10: return plan
	plan["aim"]=origin+direction*reach
	plan["target"]=corrected.point
	plan["receiver"]=chosen
	plan["cross_assist"]={"mode":mode,"heading":heading,"base_direction":base_direction,"direction":direction,
		"reach":reach,"airborne":corrected.airborne}
	return plan

func release_cross_assist(p:CharacterBody3D,plan:Dictionary,receiver:CharacterBody3D)->Dictionary:
	var snapshot:Dictionary=plan.cross_assist
	var mode:int=snapshot.mode
	var origin:=flat(ball.position)
	var heading:Vector3=snapshot.heading
	var direction:Vector3=snapshot.direction
	var reach:float=snapshot.reach
	var flight:=cross_assist_flight(direction,float(plan.strength),float(plan.loft),float(plan.curl),reach)
	var valid:=not flight.is_empty() and cross_assist_inside(flight.point,heading,origin,mode) and cross_assist_eligible(p,receiver)
	if valid:
		var prediction:=cross_assist_receiver_point(receiver,float(flight.seconds))
		valid=cross_assist_in_pitch(prediction) and cross_assist_inside(prediction,heading,origin,mode) and prediction.distance_to(Vector3(flight.point))<=CROSS_ASSIST_MAX_GAP[mode] and lane_intercept_time(receiver,flight.point)<=float(flight.seconds)+0.18
	# The same recipient may simply run out of the selected corridor during
	# windup. Never follow them outside it or choose some other teammate.
	if not valid:
		direction=snapshot.base_direction
		receiver=null
	return {"aim":origin+direction*reach,"receiver":receiver,"intent":{"heading":heading,"manual":true,"action":"ORTA","reason":"cross_assist" if valid else "cross_manual_fallback"}}

func check_jam(dt:float) -> bool:
	if is_instance_valid(carrier) or ball.freeze or restart!="" or ball.position.y>0.25 or ball.linear_velocity.length()>1.2 or touch_delay>0:
		jam_time=0
		return false
	var a:CharacterBody3D
	var b:CharacterBody3D
	for p in active_roster:
		if flat(p.position-ball.position).length_squared()>0.49: continue
		if p.team==0: a=p
		else: b=p
	if not a or not b or flat(a.position-ball.position).dot(flat(b.position-ball.position))>=0:
		jam_time=0
		return false
	jam_time+=dt
	if jam_time<0.45: return false
	var side:=flat(a.position-b.position).cross(Vector3.UP).normalized()
	if side.dot(ball.position)>0: side=-side
	carrier=null
	intended_receiver=null
	pass_awaited=false
	ground_pass_active=false
	if diagnostics_enabled:
		trace_log().event(clock,"jam_release",ball.position,ball.linear_velocity,last_touch,{"requested_v":BoundaryTrace.v3(side*3.3+Vector3.UP*0.20)})
	ball.strike(side,3.3,0.20)
	touch_delay=0.24
	jam_time=0
	return true

func try_boundary_block(delta:float)->bool:
	if carrier!=null or not BoundaryBalance.near_boundary(ball.position) or ball.position.y>BoundaryBalance.BLOCK_MAX_HEIGHT:
		return false
	var v:=ball.linear_velocity
	if flat(v).length()<BoundaryBalance.BLOCK_MIN_SPEED: return false
	for defender in active_roster:
		if defender.team==last_touch or defender==release_player or defender==intended_receiver or defender.is_keeper or defender.slide_time>0.0: continue
		if flat(defender.position-ball.position).length_squared()>1.65: continue
		var normal:=BoundaryBalance.actual_contact(ball.position,v,defender.position,defender.velocity,delta)
		if not BoundaryBalance.glancing(normal,flat(v-defender.velocity)): continue
		var outgoing:=BoundaryBalance.reflected_velocity(v,defender.velocity,normal)
		outgoing=safer_rebound(outgoing,normal,defender.team)
		defender.block_contact(ball.position)
		if diagnostics_enabled:
			trace_log().event(clock,"boundary_block",ball.position,v,defender.team,{"player":defender.jersey_number,"requested_v":BoundaryTrace.v3(outgoing)})
		ball.strike(flat(outgoing),flat(outgoing).length(),outgoing.y)
		last_touch=defender.team
		intended_receiver=null
		receive_window=0.0
		pass_awaited=false
		ground_pass_active=false
		touch_delay=0.24
		diag_inc("boundary_blocks",defender.team)
		if not active_shot.is_empty() and int(active_shot.team)!=defender.team:
			publish_shot_result("blocked")
		return true
	return false

# Only cushion a descending pass within body reach. The ball remains free
# until the ordinary foot contact, so an opponent may still intercept it.
var aerial_cushioned:=false
var redirect_ready:=false

func try_aerial_cushion()->bool:
	if aerial_cushioned or carrier!=null or not pass_awaited or not is_instance_valid(intended_receiver): return false
	var p:=intended_receiver
	if p.is_keeper or p.header_time>0 or p.slide_time>0 or receive_window<=0 or touch_delay>0 or ball.freeze: return false
	if (p==user and queued_action!="") or (manual_actor(p) and manual_air_shot_input(p)): return false
	if not manual_actor(p) and try_ai_volley(p): return true
	var height:float=ball.position.y-p.position.y
	if height<0.62 or height>1.53 or ball.linear_velocity.y>=-0.25: return false
	var offset:=flat(ball.position-p.position)
	var relative:=flat(ball.linear_velocity-p.velocity)
	if offset.length()>0.53 or offset.dot(p.facing)<-0.04 or relative.dot(offset)>0.0 or relative.length()>22.0: return false
	var chest:=height>=1.06
	# A locked shooting/tackling pose cannot absorb a ball before its
	# actual interruption window. Leave the delivery free instead.
	if p==user and p.anim_bridge.priority(p.AnimBridge.Action.RECEIVE)<p.anim_bridge.priority(p.anim_bridge.active) and not p.anim_bridge.interruptible(): return false
	if offside_contact(p,"chest" if chest else "thigh"): return true
	var target:=flat(p.velocity)+relative*(0.13 if chest else 0.20)+Vector3.DOWN*(1.5 if chest else 1.0)
	var quality:=0.85
	var pressure_gap:=clearance(p.position,p.team)
	if p==user:
		var response:=ContactFeel.aerial_receive(ball.linear_velocity,p.velocity,p.facing,offset,controls.camera_pitch_axis(controls.movement()),p.skill("dribble"),p.stamina,pressure_gap,chest)
		target=response.velocity
		quality=response.quality
	p.begin_receive(ball.linear_velocity,quality,"chest_trap" if chest else "thigh_control",ball.position,pressure_gap)
	ball.apply_central_impulse((target-ball.linear_velocity)*ball.mass)
	last_touch=p.team
	aerial_cushioned=true
	return true

var route_receive_target:=Vector3.INF
var aerial_route_active:=false
var aerial_route_refresh_frame:=-100
var aerial_contest_frame:=-100
var aerial_contest_actor:CharacterBody3D
var aerial_contest_point:=Vector3.INF
var route_receive_remaining:=0.0
var loose_pass_runner:CharacterBody3D
var loose_pass_runner_tick:=-100
var loose_ground_pick_tick:=-100
var loose_ground_picks:Array=[]

func update_carrier(delta: float) -> void:
	if not skill_exit.is_empty() and carrier!=skill_exit.actor: skill_exit.clear()
	# Let the one actual contested dribble impulse enter the physics solver
	# before another contact is evaluated. Next physics tick is fully live.
	if carrier==null and skill_move_release_frame==Engine.get_physics_frames(): return
	route_receive_remaining=maxf(0.0,route_receive_remaining-delta)
	if carrier!=touch_settle_owner:
		touch_settle_owner=null
		touch_settle_left=0.0
	else:
		touch_settle_left=maxf(0.0,touch_settle_left-delta)
	redirect_ready=false
	claim_lock=maxf(0,claim_lock-delta)
	if is_instance_valid(carrier) and carrier.is_keeper and carrier.keeper_hands:
		var grip:Vector3=carrier.position+carrier.facing*0.48+Vector3.UP*0.77
		if keeper_hand_area(carrier.team,ball.position) and flat(carrier.position-ball.position).length()<1.35 and ball.position.y<1.35:
			carrier.keeper_hold_target=ball.position
			# Physical damped spring, not ball parenting/freezing/teleportation.
			# Carry follows the hands only after a save was actually secured.
			var desired:Vector3=flat(carrier.velocity)+((grip-ball.position)*11.0).limit_length(5.0)
			var correction:Vector3=(desired-ball.linear_velocity).limit_length(85.0*delta)
			ball.apply_central_impulse(correction*ball.mass)
			ball.spin=move_toward(ball.spin,0.0,15.0*delta)
			touch_delay=maxf(0,touch_delay-delta)
			return
		carrier.keeper_hands=false
		carrier.keeper_hold_target=Vector3.INF
		carrier=null
	if check_jam(delta): return
	touch_delay=maxf(0,touch_delay-delta)
	sample_pass_observation()
	var old_receive_window:=receive_window
	receive_window=maxf(0,receive_window-delta)
	if receive_window<=0:
		if old_receive_window>0: finish_pass_observation("timeout")
		if old_receive_window>0 and is_instance_valid(intended_receiver) and last_pass_side>=0:
			diag_inc("receiver_timeout",last_pass_side)
			if diagnostics_enabled:
				trace_log().event(clock,"receiver_window_expired",ball.position,ball.linear_velocity,last_pass_side,{"receiver":intended_receiver.jersey_number})
		intended_receiver=null
	if advance_ai_challenge(delta): return
	if is_instance_valid(carrier):
		# A fast heavy touch that has already left kicking reach is loose.
		# Never reel the ball back from >1.4 m against its actual momentum.
		var separation:=flat(ball.position-carrier.position)
		var heavy_touch_relative:=flat(ball.linear_velocity-carrier.velocity)
		if not carrier.is_keeper and separation.length()>1.42 and heavy_touch_relative.dot(separation.normalized())>3.2 and pending_kick.is_empty() and skill_move.is_empty():
			release_player=carrier
			carrier=null
			touch_delay=maxf(touch_delay,0.20)
			claim_lock=0.0
			return
		if flat(carrier.position-ball.position).length()>2.0 or ball.position.y>0.55:
			carrier=null
		else:
			# Require an actual challenge at the ball, not a collision with the carrier's body.
			for p in active_roster:
				if not manual_actor(p) and p.team!=carrier.team and p.slide_time<=0 and (ai_challenge.is_empty() or ai_challenge.actor!=p) and flat(p.position-ball.position).length()<0.46*p.skill("defense"):
					var ball_distance:=flat(carrier.position-ball.position).length()
					var carrier_speed:=flat(carrier.velocity).length()
					if claim_lock<=0 and (ball_distance>0.80 or carrier_speed<0.5) and held_time>0.50:
						var contact:=flat(ball.position-p.position)
						var relative:=flat(p.velocity-carrier.velocity).length()
						if absf(ball.position.x)>Balance.EDGE_CONTACT_X and relative>Balance.EDGE_POKE_RELATIVE and contact.normalized().x*signf(ball.position.x)>0.16:
							# Actual toe contact sends a contested wide ball away
							# from the tackler rather than swapping possession instantly.
							var direction:Vector3=(contact.normalized()+carrier.facing*0.20).normalized()
							carrier=null
							intended_receiver=null
							receive_window=0.0
							pass_awaited=false
							ground_pass_active=false
							if diagnostics_enabled:
								trace_log().event(clock,"wide_toe_contact",ball.position,ball.linear_velocity,p.team,{"player":p.jersey_number,"requested_v":BoundaryTrace.v3(direction*clampf(4.3+relative*0.65,4.3,9.0)+Vector3.UP*0.12)})
							ball.strike(direction,clampf(4.3+relative*0.65,4.3,9.0),0.12)
							last_touch=p.team
							touch_delay=0.21
							return
						carrier=p
						p.begin_receive(flat(ball.linear_velocity),0.90)
						break
	if try_aerial_cushion(): return
	# Only an actual glancing defender contact can change a loose cross/shot
	# near a boundary; normal possession remains unchanged away from it.
	if not is_instance_valid(carrier) and (try_boundary_block(delta) or try_central_shot_contact()):
		return
	if not is_instance_valid(carrier) and ball.position.y<0.48:
		if absf(ball.position.x)>Balance.EDGE_CONTACT_X and touch_delay<=0.12:
			var incoming_edge:=flat(ball.linear_velocity)
			if incoming_edge.length()>5.0:
				for defender in active_roster:
					if defender==release_player or defender==intended_receiver or defender.is_keeper or defender.slide_time>0.0: continue
					var normal:=flat(ball.position-defender.position)
					if normal.length()<0.08 or normal.length()>Balance.EDGE_LOOSE_CONTACT_RADIUS: continue
					normal=normal.normalized()
					if normal.x*signf(ball.position.x)<0.22 or incoming_edge.dot(normal)>=-0.8: continue
					var rebound:=incoming_edge-1.48*incoming_edge.dot(normal)*normal
					if rebound.x*signf(ball.position.x)<=0.8: continue
					if diagnostics_enabled:
						trace_log().event(clock,"wide_rebound",ball.position,ball.linear_velocity,defender.team,{"player":defender.jersey_number,"requested_v":BoundaryTrace.v3(rebound.normalized()*clampf(rebound.length()*0.80,3.0,14.0)+Vector3.UP*0.10)})
					ball.strike(rebound.normalized(),clampf(rebound.length()*0.80,3.0,14.0),0.10)
					last_touch=defender.team
					intended_receiver=null
					receive_window=0.0
					pass_awaited=false
					ground_pass_active=false
					touch_delay=0.22
					return
		var closest:=INF
		for p in active_roster:
			if p.slide_time>0 or (p==release_player and touch_delay>0) or (not ai_challenge.is_empty() and ai_challenge.actor==p):
				continue
			# A released, physically reachable half-volley gets the boot
			# contact before an automatic trapping impulse. Opponents can
			# still win the loose ball at their own actual contact.
			if manual_actor(p) and manual_air_shot_input(p) and manual_air_shot_style(p)=="YARIM VOLE" and cooldown<=0.0 and touch_delay<=0.13:
				continue
			# On an incoming opponent shot, the AI keeper's actual
			# swept body/glove contact and one-contact miss/save roll own
			# the event. A generic loose-ball radius must not claim the
			# shot before the save, or rescue it on the tick after a miss.
			if p.is_keeper and not active_shot.is_empty() and p.team!=int(active_shot.team) and ball.linear_velocity.z*(1.0 if p.team==1 else -1.0)<-3.0:
				continue
			var receiver:bool=p==intended_receiver and receive_window>0
			if touch_delay>0.13 and not receiver:
				continue
			var distance:=flat(p.position-ball.position).length()
			var incoming:=flat(ball.linear_velocity-p.velocity).length()
			# On a fast glancing defensive block, do not acquire the ball
			# before it reaches the actual boot. Wait for that swept contact.
			if not receiver and p.team!=last_touch and not p.is_keeper and BoundaryBalance.near_boundary(ball.position) and incoming>BoundaryBalance.BLOCK_MIN_SPEED and distance<=1.22:
				var expected:=BoundaryBalance.imminent_contact(ball.position,ball.linear_velocity,p.position,p.velocity)
				if BoundaryBalance.glancing(expected,flat(ball.linear_velocity-p.velocity)):
					continue
			var reach:float=(1.18 if ground_pass_active and pass_awaited else 1.48) if receiver else (1.15 if p==user else 1.10)
			var max_incoming:float=(27.0 if receiver else 19.0)*p.skill("dribble")
			if absf(ball.position.x)>30.0 and ball.linear_velocity.x*signf(ball.position.x)>3.5 and incoming>10.5 and distance>0.64:
				continue
			var contact:=distance<=reach
			# A defending outfield player must meet the same swept receiving-foot
			# contact envelope as the intended ground recipient. No possession
			# from broad body proximity alone; genuine legal cuts still work.
			var landed_lob:bool=pass_awaited and aerial_route_active and last_pass_intent.get("action","")=="LOB" and not p.is_keeper and ball.position.y<0.30
			if (ground_pass_active and pass_awaited and (receiver or (not p.is_keeper and p.team!=last_pass_side) or release_player==user and p.team==last_pass_side and p!=release_player)) or (receiver and p==user and aerial_cushioned) or landed_lob:
				contact=contact and GroundPass.boot_contact(p.position,p.facing,p.velocity,ball.position,ball.linear_velocity,delta)
			# Assisted receivers still have to arrive at physical foot range.
			# A swept future contact alone must not award possession early.
			if receiver and ground_pass_active and bool(last_pass_intent.get("target_lock",false)):
				contact=contact and distance<=0.84
			if contact and incoming<=max_incoming and ball.linear_velocity.y<2.0:
				if not receiver and defer_central_shot_claim(p):
					continue
				var quality:float=distance-(0.28 if receiver else 0.0)
				if quality<closest:
					closest=quality
					carrier=p
		if is_instance_valid(carrier):
			if offside_contact(carrier,"foot_receive"): return
			var expected_receiver:bool=carrier==intended_receiver and receive_window>0.0
			var landed_lob_contact:bool=pass_awaited and aerial_route_active and last_pass_intent.get("action","")=="LOB" and not carrier.is_keeper and ball.position.y<0.30
			var measured_ground_contact:bool=(ground_pass_active and pass_awaited and (expected_receiver or release_player==user and carrier.team==last_pass_side and carrier!=release_player or carrier==user and release_player!=user and carrier.team!=last_pass_side)) or (carrier==user and expected_receiver and aerial_cushioned) or landed_lob_contact
			if pass_awaited and last_pass_side>=0:
				finish_pass_observation("intended" if carrier==intended_receiver else ("other_team" if carrier.team!=last_pass_side else "other_receiver"))
				if carrier.team==last_pass_side and carrier!=release_player:
					match_pass_completed[carrier.team]+=1
					diag_inc("user_pass_completed" if release_player==user else "ai_pass_completed",carrier.team)
					diag_inc("receiver_intended" if carrier==intended_receiver else "receiver_other",carrier.team)
				elif carrier.team!=last_pass_side:
					diag_inc("receiver_intercepted",last_pass_side)
					if diagnostics_enabled:
						trace_log().interception(clock,ball.position,ball.linear_velocity,last_pass_side,carrier.team,carrier.jersey_number)
				else:
					diag_inc("receiver_self",last_pass_side)
				observe_tactical_receive(carrier)
			pass_awaited=false
			ground_pass_active=false
			intended_receiver=null
			receive_window=0
			# Keep the ordinary offside, reception and career accounting path.
			# The queued kick below record_control provides the only impulse.
			if expected_receiver and carrier==user and queued_action in ["PAS","SERT PAS","ARA PAS"] and queued_time>=delta and cooldown<=0 and on_field and flat(ball.linear_velocity).length()>3.0 and flat(ball.position-user.position).length()<=1.4 and not flagged.has(user):
				redirect_ready=true
				last_touch=user.team
				return
			# Cushion first touch via a physical impulse without teleporting the ball.
			var incoming_planar:=flat(ball.linear_velocity)
			var touch_skill:float=carrier.skill("dribble")
			var receive_pressure_gap:=clearance(carrier.position,carrier.team)
			var receive_visual_intent:=Vector3.ZERO
			var first_touch_softness:=lerpf(0.98,0.92,smoothstep(6.0,35.0,last_pass_distance)) if carrier!=release_player else 0.96
			var deflection:=clampf((incoming_planar.length()-11.0*touch_skill)*0.10*(1.0-first_touch_softness)*5.0,0,1.15)
			var controlled_velocity: Vector3=flat(carrier.velocity)+carrier.facing*0.95+incoming_planar.normalized()*deflection
			var contact_impulse:Vector3=(controlled_velocity-incoming_planar)*ball.mass*clampf(first_touch_softness*touch_skill,0.85,0.99)
			if measured_ground_contact:
				var gap:=flat(ball.position-carrier.position).length()
				var pressure_gap:=receive_pressure_gap
				first_touch_softness=FirstTouch.contact_quality(incoming_planar,carrier.velocity,carrier.facing,gap,pressure_gap,touch_skill)
				if manual_actor(carrier):
					var relative_speed:=flat(incoming_planar-carrier.velocity).length()
					first_touch_softness=SkillEffects.receiving_quality(first_touch_softness,touch_skill,relative_speed,pressure_gap,carrier.stamina)
					first_touch_softness=ContactFeel.foot_cushion_quality(first_touch_softness,weak_contact_factor(carrier,carrier.receiving_foot(ball.position)),relative_speed,pressure_gap)
				var cushioned:=FirstTouch.touch_velocity(incoming_planar,carrier.velocity,carrier.facing,Vector3.ZERO,first_touch_softness)
				if manual_actor(carrier):
					# Same actual camera pitch projection as movement and kick
					# intent; the old fixed two-mode rotation missed newer cameras.
					var manual:=manual_carry_intent(carrier)
					if manual.length()>0.22:
						receive_visual_intent=manual.normalized()
					var rival_offset:=nearest_contact_rival(carrier) if pressure_gap<2.25 else Vector3.INF
					cushioned=ContactFeel.receive_velocity(incoming_planar,carrier.velocity,carrier.facing,manual,first_touch_softness,touch_skill,carrier.stamina,rival_offset)
				contact_impulse=(cushioned-incoming_planar)*ball.mass
				# Let the single receiving-foot impulse actually move the ball, then
				# blend normal dribble guidance back in. No second auto-catch impulse.
				touch_settle_owner=carrier
				touch_settle_left=TOUCH_SETTLE_TIME
			if experimental_first_touch and expected_receiver:
				var pressure_gap:=20.0
				var escape:=Vector3.ZERO
				for q in active_roster:
					if q.team==carrier.team: continue
					var separation:=flat(carrier.position-q.position)
					if separation.length()<pressure_gap:
						pressure_gap=separation.length()
						escape=separation
				# Only an actual fast incoming ball under close, genuine opponent
				# pressure differs. Otherwise the established first touch is exact.
				var relative_incoming:=flat(incoming_planar-carrier.velocity)
				var residual:=FirstTouch.contested_residual(relative_incoming,escape,pressure_gap)
				if residual.length_squared()>0.0:
					contact_impulse+=residual*ball.mass
					diag_inc("first_touch_contested_fast",carrier.team)
				diag_inc("first_touch_clean" if pressure_gap>=FirstTouch.PRESSURE_FAR else "first_touch_pressured",carrier.team)
			ball.apply_central_impulse(contact_impulse)
			carrier.begin_receive(incoming_planar,first_touch_softness,"auto_ground",ball.position,receive_pressure_gap,receive_visual_intent)
	if is_instance_valid(carrier):
		var pace:=flat(carrier.velocity).length()
		var heading:Vector3=flat(carrier.velocity).normalized() if pace>1.2 else carrier.facing
		var offset:Vector3=carrier.dribble_offset(heading,pace)
		if carrier==user and carrier.shield_weight>0:
			offset=offset.lerp(carrier.shield_axis*0.66,carrier.shield_weight)
		if carrier==user and feint_time>0:
			offset=offset.lerp(feint_direction*0.62,clampf(feint_time/0.24,0.0,1.0))
		if not skill_exit.is_empty() and skill_exit.actor==carrier:
			# Retain the physical cut direction until the exit footstep. The
			# normal guide is acceleration-limited and remains contestable.
			offset=offset.lerp(Vector3(skill_exit.direction)*0.69,smoothstep(0.0,0.24,float(skill_exit.remaining)))
		# Let the rigid body coast between foot contacts at running speed.
		var contact:float=pow(absf(cos(carrier.phase*TAU)),4.0)
		var control:float=lerpf(1.0,0.72+contact*1.18,smoothstep(1.5,5.0,pace))
		if flat(ball.position-carrier.position).length()>1.10:
			control=1.55
		if manual_actor(carrier) and skill_move.is_empty() and touch_settle_left<=0.0 and not carrier.is_keeper:
			var rival:=nearest_contact_rival(carrier)
			if pace<4.5:
				var tight:=ContactFeel.tight_dribble(offset,pace,carrier.skill("dribble"),carrier.stamina,rival.length() if rival.is_finite() else INF)
				offset=tight.offset
				control*=float(tight.guide)
			if skill_exit.is_empty() and carrier.shield_weight<=0.0 and not carrier.charge_pose>0.02:
				var intent:=manual_carry_intent(carrier)
				var displacement:=flat(ball.position-carrier.position)
				var carry:=ContactFeel.carry_response(offset,carrier.velocity,carrier.facing,displacement,ball.linear_velocity,intent,carrier.skill("dribble"),carrier.stamina,rival,weak_contact_factor(carrier,carrier.receiving_foot(ball.position)))
				offset=carry.offset
				control*=float(carry.guide)
				# Fine analog touches and the neutral stop are actual bounded
				# rigid-body guidance, not a new possession or skill event.
				if carrier==user and not lan_mode and carrier.charge_pose<=0.02 and ball.position.y<0.18 and absf(ball.linear_velocity.y)<0.7:
					var close:=ContactFeel.precision_carry(offset,carrier.velocity,carrier.facing,displacement,ball.linear_velocity,intent,carrier.skill("dribble"),carrier.stamina,rival)
					offset=close.offset
					control*=float(close.guide)
		if carrier==touch_settle_owner and touch_settle_left>0.0:
			control*=1.0-smoothstep(0.0,TOUCH_SETTLE_TIME,touch_settle_left)
		if control>0.001:
			ball.guide(carrier.position+offset,flat(carrier.velocity),delta*control)
		last_touch=carrier.team

# Re-evaluate only the locked receiver's live airborne route at 10 Hz.
# The original target remains stable during an undisturbed flight. A real
# rebound/deflection can invalidate it; a contested landing can instead be
# met on the descending, playable section of the same physical trajectory.
func refresh_locked_air_route(p:CharacterBody3D)->void:
	if not aerial_route_active or not pass_awaited or p!=intended_receiver or carrier!=null or not bool(last_pass_intent.get("target_lock",false)): return
	if ball.position.y<0.30 and ball.linear_velocity.y<=0.8: return
	var frame:=Engine.get_physics_frames()
	if frame-aerial_route_refresh_frame<6: return
	aerial_route_refresh_frame=frame
	var flight:=SetPieceTarget.forecast(ball.position,ball.linear_velocity,ball.spin)
	var endpoint:=flat(Vector3(flight.endpoint))
	var time:=float(flight.seconds)
	var displaced:=not route_receive_target.is_finite() or endpoint.distance_to(route_receive_target)>0.80
	var contested:=clearance(endpoint,p.team)<2.8
	var offset:=endpoint-flat(p.position)
	var reach:=FirstTouch.approach_distance(offset,p.velocity,receiving_run_speed(p),receiving_accel(p,offset),time)
	var landing_legal:=absf(endpoint.x)<33.7 and absf(endpoint.z)<52.0 and absf(float(Vector3(flight.endpoint).y)-Football.RADIUS)<0.02
	if not displaced and not contested and landing_legal and offset.length()<=reach+0.65: return
	var points:PackedVector3Array=flight.points
	var times:PackedFloat32Array=flight.sample_times
	var best:=Vector3.INF
	var best_time:=0.0
	var best_gap:=INF
	for i in range(1,mini(points.size(),times.size())):
		var point:=points[i]
		var t:=float(times[i])
		# Reject lofted/ascending, off-pitch or already expired samples.
		if t<0.08 or point.y>1.53 or point.y>points[i-1].y or absf(point.x)>=33.7 or absf(point.z)>=52.0: continue
		var at:=flat(point)
		var travel:=at-flat(p.position)
		var reachable:=FirstTouch.approach_distance(travel,p.velocity,receiving_run_speed(p),receiving_accel(p,travel),t)
		var gap:=travel.length()-reachable
		if gap<best_gap:
			best=at
			best_time=t
			best_gap=gap
		if gap<=0.35 and (not contested or clearance(at,p.team)>clearance(endpoint,p.team)+0.35):
			best=at
			best_time=t
			break
	if best.is_finite():
		route_receive_target=best
		route_receive_remaining=best_time
	elif landing_legal:
		route_receive_target=endpoint
		route_receive_remaining=time
	else:
		route_receive_target=Vector3.INF
		route_receive_remaining=0.0

# A defending presser is allowed to contest a named aerial delivery at
# a reachable, descending sample. This is ordinary movement AI only;
# existing header/contact/offside gates remain authoritative.
func aerial_contest_target(p:CharacterBody3D)->Vector3:
	if not aerial_route_active or carrier!=null or not pass_awaited or not is_instance_valid(intended_receiver) or p.team==intended_receiver.team or (ball.position.y<0.55 and ball.linear_velocity.y<0.8): return Vector3.INF
	var frame:=Engine.get_physics_frames()
	if p==aerial_contest_actor and frame-aerial_contest_frame<6: return aerial_contest_point
	aerial_contest_frame=frame
	aerial_contest_actor=p
	aerial_contest_point=Vector3.INF
	var flight:=SetPieceTarget.forecast(ball.position,ball.linear_velocity,ball.spin)
	var points:PackedVector3Array=flight.points
	var times:PackedFloat32Array=flight.sample_times
	for i in range(1,mini(points.size(),times.size())):
		var point:=points[i]
		var t:=float(times[i])
		if t<0.10 or point.y>2.20 or point.y>points[i-1].y or absf(point.x)>33.7 or absf(point.z)>52.0: continue
		var offset:=flat(point-p.position)
		var reach:=FirstTouch.approach_distance(offset,p.velocity,receiving_run_speed(p),receiving_accel(p,offset),t)
		if offset.length()<=reach+0.40:
			aerial_contest_point=flat(point)
			break
	return aerial_contest_point

func intended_receive_target(p:CharacterBody3D) -> Vector3:
	refresh_locked_air_route(p)
	if pass_awaited and not ground_pass_active and p==intended_receiver and (ball.position.y>0.55 or ball.linear_velocity.y>1.0):
		if clock>=chase_air_refresh:
			var flight:=SetPieceTarget.forecast(ball.position,ball.linear_velocity,ball.spin)
			chase_air_target=flat(Vector3(flight.endpoint))
			chase_air_target.x=clampf(chase_air_target.x,-33.7,33.7)
			chase_air_target.z=clampf(chase_air_target.z,-52.0,52.0)
			chase_air_refresh=clock+0.10
		return chase_air_target
	if not experimental_first_touch or ball.position.y<=0.55 or absf(ball.spin)>1.8:
		return receive_target(p)
	var origin:=flat(ball.position)
	var velocity:=flat(ball.linear_velocity)
	var speed:=velocity.length()
	if speed<0.50: return origin
	var direction:=velocity/speed
	var run_speed:=maxf(4.0,7.4*p.skill("speed")*(0.78 if p.stamina<0.12 else 1.0))
	var accel:=maxf(7.0,14.0*p.skill("physical")*p.fatigue_acceleration())
	var best:=Vector3.INF
	var best_gap:=INF
	for k in range(1,19):
		var time:=float(k)*0.11
		var travel:=FirstTouch.travel_distance(speed,ball.linear_velocity.y,ball.position.y,time,Football.GROUND_DRAG,Football.AIR_DRAG,Football.RADIUS)
		var predicted:=origin+direction*travel
		if absf(predicted.x)>34.0 or absf(predicted.z)>52.5: break
		# Waiting for a ball to reach actual playable height is part of a
		# realistic run. No receiving through the air above the player's head.
		var height:=ball.position.y+ball.linear_velocity.y*time-4.9*time*time
		if height>2.25: continue
		var offset:=predicted-flat(p.position)
		var reachable:=FirstTouch.approach_distance(offset,p.velocity,run_speed,accel,time)
		var gap:=offset.length()-reachable
		if gap<best_gap:
			best_gap=gap
			best=predicted
		if gap<=0.35: break
	if not best.is_finite(): return receive_target(p)
	diag_inc("aerial_receive_frames")
	return best

func ground_receive_plan(p:CharacterBody3D)->Dictionary:
	var origin:=flat(ball.position)
	var velocity:=flat(ball.linear_velocity)
	var speed:=velocity.length()
	if speed<0.50: return {"point":origin,"gap":flat(p.position-origin).length(),"time":0.0}
	var direction:=velocity/speed
	var run_speed:=receiving_run_speed(p)
	var best:=origin
	var best_gap:=INF
	var best_time:=0.0
	# Look beyond the old 1.32s horizon for long rolling passes. Never clamp
	# an imaginary point outside the ground onto the pitch boundary.
	for k in range(1,21):
		var t:=float(k)*0.11
		var predicted:=origin+direction*GroundPass.travel(speed,t)
		if absf(predicted.x)>33.7 or absf(predicted.z)>52.0: break
		var offset:=predicted-flat(p.position)
		var reachable:=FirstTouch.approach_distance(offset,p.velocity,run_speed,receiving_accel(p,offset),t)
		var gap:=offset.length()-reachable
		if gap<best_gap:
			best=predicted
			best_gap=gap
			best_time=t
		if gap<=0.30: break
	return {"point":best,"gap":best_gap,"time":best_time}

# A truly loose rolling ball needs a reachable meeting point, including its
# actual stopping point. Do not extrapolate past zero speed or invent an
# intercept on the boundary. Keep the original named-pass route separate.
func loose_ground_plan(p:CharacterBody3D)->Dictionary:
	var origin:=flat(ball.position)
	var velocity:=flat(ball.linear_velocity)
	var speed:=velocity.length()
	var best:=origin
	var best_gap:=origin.distance_to(flat(p.position))
	var best_time:=0.0
	var run_speed:=receiving_run_speed(p)
	var direction:=velocity.normalized()
	for k in range(1,15):
		var t:=float(k)*0.11
		var predicted:=origin+direction*GroundPass.travel(speed,t)
		if absf(predicted.x)>33.7 or absf(predicted.z)>52.0: break
		var offset:=predicted-flat(p.position)
		var reachable:=FirstTouch.approach_distance(offset,p.velocity,run_speed,receiving_accel(p,offset),t)
		var gap:=offset.length()-reachable
		if gap<best_gap:
			best=predicted
			best_gap=gap
			best_time=t
		if gap<=0.50: break
	return {"point":best,"gap":best_gap,"time":best_time}

func rolling_free_ball()->bool:
	return carrier==null and intended_receiver==null and restart=="" and not ball.freeze and ball.position.y<0.24 and absf(ball.linear_velocity.y)<0.8

func loose_ground_runner(side_index:int,primary:CharacterBody3D)->CharacterBody3D:
	if not is_instance_valid(primary): return null
	var primary_plan:=loose_ground_plan(primary)
	# Give a nearby manually controlled player room to act. When a manual
	# actor is far from the path, allow a teammate to recover a real ball.
	if manual_actor(primary) and flat(primary.position-ball.position).length()<1.6: return primary
	var chosen:=primary
	var best:=float(primary_plan.time)+maxf(0.0,float(primary_plan.gap))*0.45
	if not receive_eligible(primary): best=INF
	for candidate in side_roster(side_index):
		if candidate==primary or manual_actor(candidate) or candidate.is_keeper or not receive_eligible(candidate): continue
		if flat(candidate.position-ball.position).length()>20.0: continue
		var plan:=loose_ground_plan(candidate)
		var cost:=float(plan.time)+maxf(0.0,float(plan.gap))*0.45
		# Require a clear improvement rather than switch between equals.
		if cost+0.15<best:
			chosen=candidate
			best=cost
	return chosen

func receive_target(p:CharacterBody3D) -> Vector3:
	if ground_pass_active and pass_awaited:
		return ground_receive_plan(p).point
	if rolling_free_ball(): return loose_ground_plan(p).point
	# Find the first reachable point along the rolling pass, not the current
	# position of a fast-moving ball. All players use the same physical estimate.
	var origin:=flat(ball.position)
	var velocity:=flat(ball.linear_velocity)
	var velocity_length:=velocity.length()
	if velocity_length<0.50:
		return origin
	var direction:=velocity/velocity_length
	var run_speed:=maxf(4.0,7.4*p.skill("speed")*(0.78 if p.stamina<0.12 else 1.0))
	var best:=origin
	var best_gap:=INF
	for k in range(1,13):
		var t:float=float(k)*0.11
		var remaining_speed:=maxf(0.0,velocity_length-Football.GROUND_DRAG*t)
		var travel:float=GroundPass.travel(velocity_length,t) if pass_awaited and ground_pass_active else (velocity_length+remaining_speed)*0.5*t
		var predicted:=origin+direction*travel
		predicted.x=clampf(predicted.x,-33.7,33.7)
		predicted.z=clampf(predicted.z,-52.0,52.0)
		var offset:=predicted-flat(p.position)
		var distance:=offset.length()
		var approach_speed:=clampf(flat(p.velocity).dot(offset.normalized()),-run_speed,run_speed)
		var accel:=maxf(7.0,14.0*p.skill("physical")*p.fatigue_acceleration())
		var accelerate_time:=minf(t,maxf(0.0,(run_speed-approach_speed)/accel))
		var reachable:=approach_speed*accelerate_time+0.5*accel*accelerate_time*accelerate_time+run_speed*(t-accelerate_time)
		var gap:=distance-maxf(0.0,reachable)
		if gap<best_gap:
			best_gap=gap
			best=predicted
		if gap<=0.35:
			break
	return best

# A defending player must actively tackle instead of automatically stealing a held ball.
func defense_active() -> bool:
	if is_instance_valid(carrier) and carrier.is_keeper and carrier.keeper_hands: return false
	return on_field and restart=="" and not finished and is_instance_valid(carrier) and carrier.team!=user.team

var chase_air_refresh:=-1.0
var chase_air_target:=Vector3.ZERO

func chase_direction(manual:Vector3)->Vector3:
	if not controls.chasing_ball() or user.slide_time>0: return manual
	# Explicit joystick retains priority even while the assist button is held.
	if manual.length()>0.12: return manual
	if is_instance_valid(carrier):
		# Track the real dribble position and near-term carrier motion. Do
		# not charge through a teammate/opponent or change ball ownership.
		# A separate standing/sliding action is still required to tackle.
		var held_target:=flat(ball.position)+flat(carrier.velocity)*0.13
		var held_gap:=flat(held_target-user.position)
		var stand_off:=1.05 if carrier.team==user.team else 0.82
		# Brake early enough for real acceleration and sprint inertia.
		return held_gap.normalized()*clampf((held_gap.length()-stand_off)*0.40,0.0,1.0)
	var target:=receive_target(user)
	if ball.position.y>0.55 or absf(ball.linear_velocity.y)>1.0:
		if clock>=chase_air_refresh:
			var prediction:=SetPieceTarget.forecast(ball.position,ball.linear_velocity,ball.spin)
			chase_air_target=flat(prediction.endpoint)
			chase_air_target.x=clampf(chase_air_target.x,-33.7,33.7)
			chase_air_target.z=clampf(chase_air_target.z,-52.0,52.0)
			chase_air_refresh=clock+0.10
		target=chase_air_target
	var offset:=flat(target-user.position)
	return offset.normalized()*clampf(offset.length()*1.8,0.0,1.0)

func locked_route_available(p:CharacterBody3D)->bool:
	if p!=intended_receiver or not route_receive_target.is_finite() or route_receive_remaining<=0.08 or (not ground_pass_active and not aerial_route_active) or not pass_awaited: return false
	var to_target:=flat(route_receive_target-ball.position)
	if aerial_route_active and bool(last_pass_intent.get("target_lock",false)):
		return flat(ball.linear_velocity).dot(to_target)>0.0
	if bool(last_pass_intent.get("target_lock",false)) and last_pass_intent.get("action","")!="ARA PAS" and ground_pass_active and flat(p.position-route_receive_target).length()<1.25 and flat(p.position-ball.position).length()>2.0:
		return false
	var velocity:=flat(ball.linear_velocity)
	return velocity.dot(to_target)>0.0 and absf(velocity.normalized().cross(to_target).y)<0.8 and clearance(route_receive_target,p.team)>2.8 and clearance(p.position,p.team)>2.2

# The named receiver can keep running towards a real delivery even if the
# original locked point is stale. This never assigns possession or changes
# pass statistics, and the manual stick wins before a movement is chosen.
func reception_is_live()->bool:
	if not on_field or finished or restart!="" or carrier!=null or not pass_awaited or user.slide_time>0.0 or user.slide_recovery>0.0 or user.is_keeper or user.discipline_dismissed or flagged.has(user):
		return false
	if last_pass_side!=user.team or last_touch!=user.team or release_player==user or not active_roster.has(user):
		return false
	if intended_receiver==user and receive_window>0.0: return true
	# The ordinary AI sometimes passes into open space, rather than naming
	# a receiver. Only a real incoming route at the user's feet qualifies.
	# A chosen teammate's delivery is never taken over.
	if is_instance_valid(intended_receiver) or receive_window<=0.0 or ball.position.y>0.48: return false
	var flight:=flat(ball.linear_velocity)
	var distance:=flat(user.position-ball.position)
	if flight.length()<1.2 or distance.length()>18.0 or distance.dot(flight)<=0.0: return false
	var ray:=flight.normalized()
	var lateral:=distance-ray*distance.dot(ray)
	if lateral.length()>1.05: return false
	var time:=GroundPass.time_for(distance.dot(ray),flight.length())
	if time>2.0: return false
	for mate in active_roster:
		if mate==user or mate==release_player or mate.team!=user.team or mate.is_keeper or not receive_eligible(mate): continue
		if flat(mate.position-ball.position).length()+1.25<distance.length() and absf(flat(mate.position-ball.position).cross(ray).y)<1.0: return false
	return true

func reception_direction(manual:Vector3)->Vector3:
	if manual.length()>0.12 or not reception_is_live(): return manual
	var velocity:=flat(ball.linear_velocity)
	var ball_offset:=flat(ball.position-user.position)
	var ball_gap:=ball_offset.length()
	if ball_gap>33.0: return manual
	if velocity.length()<0.50:
		return ball_offset.normalized()*clampf((ball_gap-0.45)*0.75,0.0,0.55) if ball_gap<4.5 and ball.position.y<0.48 else manual
	# Use the earliest live interception, not the static aim on the grass.
	# A cross still waits for a playable descending sample, while ground
	# passes can be met before the ball reaches its original destination.
	var target:=intended_receive_target(user) if intended_receiver==user else receive_target(user)
	if aerial_route_active and ball.position.y>0.55 and locked_route_available(user): target=route_receive_target
	var offset:=flat(target-user.position)
	if not offset.is_finite(): return manual
	# When waiting at the anticipated point, take the final approach to
	# the actual ball rather than standing immobile a stride away.
	if offset.length()<0.55 and ball.position.y<0.48 and ball_gap>0.85 and ball_gap<4.0 and ball_offset.dot(velocity)<-0.1:
		offset=ball_offset.normalized()*minf(ball_gap-0.45,1.1)
	if offset.length()<0.35: return manual
	# Analog remains bounded close to arrival, but a long run uses the
	# full stick and actual sprint acceleration rather than jogging at 45%.
	var maximum:=lerpf(0.45,1.0,smoothstep(2.7,5.2,offset.length()))
	if ball_gap<4.5: maximum=minf(maximum,0.45)
	return offset.normalized()*clampf((offset.length()-0.25)*0.58,0.0,maximum)

func reception_sprint(manual:Vector3,motion:Vector3)->bool:
	return manual.length()<=0.12 and reception_is_live() and motion.length()>=0.44 and flat(ball.position-user.position).length()>1.8

const ArcPress=preload("res://scripts/arc_press.gd")
const CompetitiveDuel=preload("res://scripts/competitive_duel.gd")
var arc_press_memory:Dictionary={}

func arc_press_route(actor:CharacterBody3D,victim:CharacterBody3D)->Dictionary:
	if not is_instance_valid(victim) or actor.is_keeper or victim.is_keeper or actor.team==victim.team or actor.slide_time>0.0 or actor.tackle_time>0.0: return {}
	var distance:=flat(actor.position-victim.position).length()
	if distance<1.45 or distance>9.0 or ball.position.y>0.48: return {}
	var cache:Dictionary=arc_press_memory.get(actor,{})
	if cache.get("victim")!=victim: cache={}
	if cache.is_empty() or ai_tick-int(cache.get("tick",-100))>=6:
		# A real, reachable forward pass lane, not the nearest random
		# teammate or a reservation of the ball. Re-evaluate at 10 Hz.
		var side:float=-1.0 if victim.team==0 else 1.0
		var origin:=flat(ball.position)
		var lane:CharacterBody3D
		var best:float=-INF
		for runner in active_roster:
			if runner==victim or runner.team!=victim.team or runner.is_keeper or not receive_eligible(runner) or likely_offside(runner,victim.team): continue
			var relative:=flat(runner.position+runner.velocity*0.20)-origin
			var length:=relative.length()
			if length<4.0 or length>16.0 or relative.z*side<0.50: continue
			var station:=origin+relative.normalized()*1.95
			var arrival:=lane_intercept_time(actor,station)
			if arrival>1.30: continue
			var value:=relative.z*side*0.08-arrival*2.0
			if value>best:
				best=value
				lane=runner
		cache={"victim":victim,"lane":lane,"tick":ai_tick,"flank":float(cache.get("flank",0.0))}
	var lane_receiver:CharacterBody3D=cache.get("lane")
	var lane_point:Vector3=flat(lane_receiver.position+lane_receiver.velocity*0.20) if is_instance_valid(lane_receiver) and receive_eligible(lane_receiver) and active_roster.has(lane_receiver) else Vector3.INF
	var own_goal:=Vector3(0,0,52.5 if actor.team==0 else -52.5)
	var result:=ArcPress.route(actor.position,victim.position,victim.velocity,victim.facing,ball.position,own_goal,lane_point,float(cache.get("flank",0.0)))
	if not result.is_empty(): cache.flank=result.flank
	arc_press_memory[actor]=cache
	return result

func press_direction(manual: Vector3) -> Vector3:
	if not defense_active() or not controls.pressing() or user.slide_time>0:
		return manual
	# Strong manual movement must never be steered by automatic pressure.
	if manual.length()>=0.60:
		arc_press_memory.erase(user)
		return manual
	var toward:=flat(ball.position+flat(ball.linear_velocity)*0.12-user.position)
	# Stop at a marking distance; do not steal or sprint into the opponent.
	var assist:=toward.normalized()*clampf((toward.length()-0.82)*1.7,0,1)
	var curved:=arc_press_route(user,carrier)
	if not curved.is_empty():
		var offset:=flat(Vector3(curved.point)-user.position)
		assist=offset.normalized()*clampf(offset.length()*1.1,0.0,1.0)
	if manual.length()>0.15:
		return (manual*0.72+assist*0.28).limit_length()
	return assist

const AIChallengeGeometry=preload("res://scripts/ai_challenge_geometry.gd")
var ai_challenge:Dictionary={}

func clear_ai_challenge()->void:
	ai_challenge.clear()

func begin_ai_challenge(actor:CharacterBody3D,victim:CharacterBody3D,sliding:bool)->bool:
	if not ai_challenge.is_empty() or actor==user or actor.is_keeper or actor.discipline_dismissed or actor.team==victim.team: return false
	var direction:=flat(ball.position-actor.position).normalized()
	if direction==Vector3.ZERO or not actor.begin_tackle(direction,sliding): return false
	ai_challenge={"actor":actor,"victim":victim,"slide":sliding,"direction":direction,"elapsed":0.0,
		"ball_relative":flat(ball.position-actor.position),"body_relative":flat(victim.position-actor.position),
		"boot":AIChallengeGeometry.boot_offset(direction,0.0,sliding)}
	diag_inc("ai_challenge_slide" if sliding else "ai_challenge_stand",actor.team)
	return true

func advance_ai_challenge(dt:float)->bool:
	if not ai_challenge.is_empty():
		var actor:CharacterBody3D=ai_challenge.actor
		var victim:CharacterBody3D=ai_challenge.victim
		var sliding:bool=ai_challenge.slide
		if not is_instance_valid(actor) or not is_instance_valid(victim) or actor.discipline_dismissed or victim.discipline_dismissed or restart!="":
			clear_ai_challenge()
			return false
		var elapsed:float=float(ai_challenge.elapsed)+dt
		var direction:Vector3=ai_challenge.direction
		var ball_relative:=flat(ball.position-actor.position)
		var body_relative:=flat(victim.position-actor.position)
		var boot:=AIChallengeGeometry.boot_offset(direction,elapsed,sliding)
		var ball_fraction:=AIChallengeGeometry.crossing_fraction(Vector3(ai_challenge.ball_relative)-Vector3(ai_challenge.boot),ball_relative-boot,0.40)
		var body_fraction:=AIChallengeGeometry.crossing_fraction(ai_challenge.body_relative,body_relative,0.70)
		var closing:=flat(actor.velocity-victim.velocity).dot(body_relative.normalized())
		var rear:=(-body_relative).normalized().dot(victim.facing)
		var target_still_live:=carrier==victim or (carrier==null and release_player==victim)
		var ball_eligible:bool=target_still_live and last_touch==victim.team and ball.position.y<0.36 and elapsed>=0.05 and direction.dot(ball_relative.normalized())>0.25
		var body_illegal:=target_still_live and elapsed>=0.04 and closing>1.0 and (sliding or rear< -0.45)
		if ball_eligible and ball_fraction<INF and (not body_illegal or ball_fraction<=body_fraction):
			actor.tackle_contact()
			diag_inc("ai_challenge_clean",actor.team)
			clear_ai_challenge()
			if carrier==victim: cancel_kick_windup()
			elif pass_awaited and last_pass_side>=0:
				finish_pass_observation("other_team")
				diag_inc("receiver_intercepted",last_pass_side)
			if diagnostics_enabled:
				trace_log().event(clock,"ai_challenge_clean",ball.position,ball.linear_velocity,actor.team,{"player":actor.jersey_number,"sliding":sliding})
			carrier=null
			intended_receiver=null
			receive_window=0.0
			pass_awaited=false
			ground_pass_active=false
			last_touch=actor.team
			touch_delay=0.25
			var outgoing:=safer_rebound(direction*5.5+Vector3.UP*0.12,direction,actor.team)
			if sliding:
				actor.slide_resolved=true
				ball.strike(flat(outgoing),flat(outgoing).length(),outgoing.y)
			else:
				# Contact absorbs the incoming momentum, not the ball transform.
				var response:=AIChallengeGeometry.standing_response(ball.linear_velocity,actor.velocity,direction)
				if response.secured:
					carrier=actor
					claim_lock=0.20
					ball.apply_central_impulse((Vector3(response.velocity)-ball.linear_velocity)*ball.mass)
				else:
					var deflection:Vector3=response.velocity
					if career_match: deflection=safer_rebound(deflection,direction,actor.team)
					ball.deflect(deflection)
					diag_inc("ai_challenge_contested",actor.team)
			return true
		if body_illegal and body_fraction<INF:
			actor.tackle_contact()
			if sliding: actor.slide_resolved=true
			diag_inc("ai_challenge_foul",actor.team)
			clear_ai_challenge()
			foul(victim,actor,"late_slide" if sliding else "rear_standing",false,sliding)
			return true
		if elapsed>=(0.40 if sliding else 0.23) or not target_still_live:
			diag_inc("ai_challenge_whiff",actor.team)
			clear_ai_challenge()
		else:
			ai_challenge.elapsed=elapsed
			ai_challenge.ball_relative=ball_relative
			ai_challenge.body_relative=body_relative
			ai_challenge.boot=boot
		return false
	if not is_instance_valid(carrier) or carrier.is_keeper or held_time<0.35 or ball.position.y>0.36 or claim_lock>0.0:
		return false
	var victim:=carrier
	var candidate:CharacterBody3D
	var chosen:=""
	var best:=INF
	for p in active_roster:
		if p.team==victim.team or manual_actor(p) or p.is_keeper or p.tackle_cooldown>0 or p.slide_time>0 or p.slide_recovery>0 or p.header_time>0 or p.stamina<0.18: continue
		# A goal-side interceptor already has a directly reachable station and
		# normal physical possession contact. Do not replace that route with a
		# slower authored standing/slide action just before the ball arrives.
		if goal_side_plan.get("attacker")==victim and goal_side_plan.get("defender")==p: continue
		var offset:=flat(ball.position-p.position)
		if offset.length_squared()>4.41: continue
		var action:=AIChallengeGeometry.opportunity(offset,flat(p.velocity-ball.linear_velocity),flat(victim.position-p.position),victim.facing,p.stamina)
		if action!="" and not AIChallengeGeometry.ball_first_window(offset,flat(ball.linear_velocity),flat(victim.position-p.position),flat(victim.velocity),flat(p.velocity),offset.normalized(),p.skill("speed"),p.skill("physical"),action=="slide"):
			diag_inc("ai_challenge_unsafe_launch",p.team)
			continue
		if action!="" and offset.length_squared()<best:
			best=offset.length_squared()
			candidate=p
			chosen=action
	if is_instance_valid(candidate): begin_ai_challenge(candidate,victim,chosen=="slide")
	return false

var slide_target:CharacterBody3D

func begin_user_tackle(sliding: bool, manual: Vector3) -> bool:
	if not defense_active() or user.is_keeper:
		return false
	var toward:=flat(ball.position-user.position)
	var direction:=manual.normalized() if manual.length()>0.25 else toward.normalized()
	if not user.begin_tackle(direction,sliding):
		return false
	slide_target=carrier if sliding else null
	if not sliding:
		resolve_user_tackle(false,direction)
	return true

func resolve_user_tackle(sliding:bool,direction:Vector3)->bool:
	return resolve_actor_tackle(user,sliding,direction,slide_target)

func resolve_actor_tackle(actor:CharacterBody3D, sliding:bool, direction:Vector3, tracked:CharacterBody3D=null)->bool:
	if is_instance_valid(carrier) and carrier.is_keeper and carrier.keeper_hands: return false
	if sliding and (actor.slide_resolved or actor.slide_time<=0): return false
	# The original opponent may already have passed. Require actual body
	# proximity and forward motion during the same slide, before a new claim.
	if sliding and on_field and not finished and restart=="" and carrier==null and not ball.freeze and is_instance_valid(tracked) and release_player==tracked:
		var gap:=flat(tracked.position-actor.position)
		if gap.length()<0.80 and gap.dot(direction)>0 and flat(actor.velocity-tracked.velocity).dot(gap)>0 and flat(ball.position-actor.position).length()>1.12*actor.skill("defense"):
			actor.slide_resolved=true
			if career_match and actor==user: career_stats.fouls+=1
			foul(tracked,actor,"late_slide",false,true)
			return true
	if not on_field or restart!="" or finished or not is_instance_valid(carrier) or carrier.team==actor.team:
		return false
	var victim:=carrier
	var offset:=flat(ball.position-actor.position)
	var distance:=offset.length()
	var alignment:=direction.normalized().dot(offset.normalized()) if distance>0.03 else 1.0
	var body_distance:=flat(victim.position-actor.position).length()
	var from_behind:=flat(actor.position-victim.position).normalized().dot(victim.facing)<-0.45
	var reach:float=(1.12 if sliding else 0.90)*actor.skill("defense")
	var ball_first:bool=distance<=reach and ball.position.y<0.36 and alignment>0.30 and AIChallengeGeometry.boot_contact_now(offset,direction,actor.skill("defense"),sliding)
	if ball_first and (not from_behind or distance+0.28<body_distance):
		actor.tackle_contact()
		if sliding:
			actor.slide_resolved=true
			carrier=null
			var clearance:=safer_rebound(direction.rotated(Vector3.UP,0.14 if actor.kick_leg==1 else -0.14)*6.2+Vector3.UP*0.15,direction,actor.team)
			if diagnostics_enabled:
				trace_log().event(clock,"slide_contact",ball.position,ball.linear_velocity,actor.team,{"player":actor.jersey_number,"requested_v":BoundaryTrace.v3(clearance)})
			ball.strike(flat(clearance),6.2,0.15)
			touch_delay=0.25
			last_touch=actor.team
			# Count the successful defensive intervention, not an invented pass.
			if career_match and actor==user:
				close_touch()
				career_stats.recoveries+=1
		else:
			var response:=AIChallengeGeometry.standing_response(ball.linear_velocity,actor.velocity,offset.normalized())
			if response.secured:
				carrier=actor
				record_control(victim)
				ball.guide(actor.position+actor.facing*0.60,flat(actor.velocity),1.0/60.0)
			else:
				# Real but contested toe contact: knock the ball loose rather
				# than automatically claiming a fast relative ball.
				cancel_kick_windup()
				if pass_awaited: finish_pass_observation("other_team")
				carrier=null
				intended_receiver=null
				receive_window=0.0
				pass_awaited=false
				ground_pass_active=false
				var deflection:Vector3=response.velocity
				if career_match and actor==user: deflection=safer_rebound(deflection,offset.normalized(),actor.team)
				ball.deflect(deflection)
				touch_delay=0.22
				diag_inc("user_challenge_contested",actor.team)
			last_touch=actor.team
		notice="Topu kazandın!" if carrier==actor else "Temiz müdahale"
		notice_time=1.2
		return true
	if body_distance<0.80 and (sliding or from_behind):
		actor.slide_resolved=true
		if career_match and actor==user:
			career_stats.fouls+=1
		foul(victim,actor,"late_slide" if sliding else "rear_standing",ball_first,sliding)
		return true
	return false

var held_by: CharacterBody3D
var held_time := 0.0
var request := 0.0
var through_request := false
var cross_request:=false
var ai_air_decision_tick:=-100
var saves := 0
var passes := 0

# Only used at the controlled athlete's actual receiving contact.
func nearest_contact_rival(p:CharacterBody3D)->Vector3:
	var best:=2.25*2.25
	var offset:=Vector3.INF
	var origin:=p.position
	for rival in side_roster(1-p.team):
		var candidate:=flat(rival.position-origin)
		var distance:=candidate.length_squared()
		if distance<best:
			best=distance
			offset=candidate
	return offset

func clearance(point: Vector3, team: int) -> float:
	# Exact nearest-opponent query; compare squared distances, then compute
	# the original length once. 22 athletes are cheaper to scan than a grid.
	# Read live positions (no stale tick cache) and keep the 20m cap.
	var best_squared:=400.0
	var nearest:=Vector3.ZERO
	var found:=false
	for q in (side_roster(1-team) if team in [0,1] else active_roster):
		var offset:=flat(q.position-point)
		var squared:=offset.length_squared()
		if squared<best_squared:
			best_squared=squared
			nearest=offset
			found=true
	return minf(20.0,nearest.length()) if found else 20.0

# Analytical rolling-ball arrival from the existing launch speed and drag.
# Candidate selection only: this never changes actual ball rigid-body movement or control reach.
func estimated_pass_time(distance:float,launch_speed:float) -> float:
	var d:=maxf(0.0,distance)
	var v:=maxf(0.01,launch_speed)
	var remaining:=v*v-2.0*Football.GROUND_DRAG*d
	if remaining<=0.0:
		return 5.0
	return 2.0*d/(v+sqrt(remaining))

func lane_intercept_time(q:CharacterBody3D,point:Vector3) -> float:
	return lane_intercept_snapshot(q.position,q.velocity,q.skill("speed"),q.skill("physical"),point)

func lane_intercept_snapshot(at:Vector3,velocity:Vector3,speed_skill:float,physical_skill:float,point:Vector3)->float:
	var offset:=flat(point-at)
	var distance:=maxf(0.0,offset.length()-0.78)
	if distance<=0.0:
		return 0.0
	var max_speed:=maxf(3.8,6.2*speed_skill)
	var acceleration:=maxf(6.0,12.0*physical_skill)
	var approach_speed:=clampf(flat(velocity).dot(offset.normalized()),-max_speed,max_speed)
	var reaction:=0.20 if approach_speed>1.0 else 0.30
	# Conservative reaction + acceleration estimate using actual velocity direction.
	distance=maxf(0.0,distance-approach_speed*reaction)
	var accelerate_time:float=maxf(0.0,(max_speed-approach_speed)/acceleration)
	var accelerate_distance:=approach_speed*accelerate_time+0.5*acceleration*accelerate_time*accelerate_time
	var move_time:float
	if distance<accelerate_distance:
		move_time=(-approach_speed+sqrt(maxf(0.0,approach_speed*approach_speed+2.0*acceleration*distance)))/acceleration
	else:
		move_time=accelerate_time+maxf(0.0,distance-accelerate_distance)/max_speed
	return reaction+move_time

func passing_risk(p:CharacterBody3D,aim:Vector3,through:bool=false,shot_lane:bool=false,driven:bool=false,actor_launch:float=-1.0)->float:
	var start:=flat(ball.position)
	var end:=flat(aim)
	var length:=start.distance_to(end)
	if length<1.4 or length>35.0:
		return 1.0
	var direction:Vector3=(end-start).normalized()
	var speed:=Tuning.SHOT_AI_POWER if shot_lane else (actor_launch if actor_launch>0.0 else ground_speed_to(aim,p.skill("pass"),through,driven))
	var risk:=0.0
	for q in side_roster(1-p.team):
		var at:=q.position
		var relative:=flat(at-start)
		var along:=relative.dot(direction)
		# A defender behind the release point cannot intercept unless already
		# moving into the passing path ahead of the ball.
		if along<0.65 or along>length+2.0:
			continue
		var lateral:=relative.distance_to(direction*along)
		if lateral>6.0:
			continue
		# Sample the closest point and two downfield points; a moving defender
		# can cut across a lane even if their current feet are outside it.
		var velocity:=q.velocity
		var speed_skill:float=q.skill("speed")
		var physical_skill:float=q.skill("physical")
		for shift in [0.0,1.8,3.6]:
			var travel:=clampf(along+float(shift),0.65,length)
			var intercept:=start+direction*travel
			var ball_time:=estimated_pass_time(travel,speed) if shot_lane else GroundPass.time_for(travel,speed)
			var defender_time:=lane_intercept_snapshot(at,velocity,speed_skill,physical_skill,intercept)
			var time_margin:=ball_time-defender_time
			var candidate_risk:=smoothstep(-0.24,0.28,time_margin)
			# Only physical near-line defenders create a hard block; farther
			# reachable players rank the lane down without freezing all passing AI.
			var proximity:=lerpf(0.55,1.0,1.0-smoothstep(1.0,4.5,flat(at-intercept).length()))
			risk=maxf(risk,candidate_risk*proximity)
			if risk>=1.0: return 1.0
		if lateral<0.88 and along<length+0.25:
			risk=maxf(risk,0.97)
	var endpoint_space:=clearance(end,p.team)
	risk=maxf(risk,(1.0-smoothstep(0.75,2.5,endpoint_space))*0.94)
	return clampf(risk,0.0,1.0)

# The same sampled flight used by the visible route and the real kick.
# Risk is only a ranking hint: the live ball and contact rules still decide
# the interception. No future body position is written to the scene.
func aerial_delivery_risk(p:CharacterBody3D,flight:Dictionary)->float:
	var points:PackedVector3Array=flight.points
	var times:PackedFloat32Array=flight.sample_times
	var risk:=0.0
	# Pure calculation: no player moves during this call. Capture each live
	# rival's attributes once, rather than repeating native getters and
	# stamina envelopes for every ~60Hz flight sample. Never reuse a
	# snapshot across calls, ticks, substitutions or collision updates.
	var locations:Array[Vector3]=[]
	var velocities:Array[Vector3]=[]
	var run_speeds:Array[float]=[]
	var speed_skills:Array[float]=[]
	var physical_skills:Array[float]=[]
	for q in side_roster(1-p.team):
		if not receive_eligible(q): continue
		locations.append(q.position)
		velocities.append(q.velocity)
		run_speeds.append(receiving_run_speed(q))
		speed_skills.append(q.skill("speed"))
		physical_skills.append(q.skill("physical"))
	for i in range(1,mini(points.size(),times.size())):
		var point:=points[i]
		var time:=float(times[i])
		if time<0.12 or point.y>2.25: continue
		var sample:=flat(point)
		for j in locations.size():
			var gap:=flat(locations[j]-point).length()
			if gap>1.0+run_speeds[j]*time: continue
			var margin:=time-lane_intercept_snapshot(locations[j],velocities[j],speed_skills[j],physical_skills[j],sample)
			var proximity:=lerpf(0.55,1.0,1.0-smoothstep(1.0,4.5,gap))
			risk=maxf(risk,smoothstep(-0.24,0.28,margin)*proximity)
			if risk>=1.0: return 1.0
	return risk

func safe_lane(p:CharacterBody3D,aim:Vector3,pass_evaluation:bool=false)->bool:
	var open:=evaluate_lane(p,aim)
	if diagnostics_enabled and pass_evaluation:
		diag_inc("ai_lane_checks",p.team)
		diag_inc("ai_open_lanes" if open else "ai_blocked_lanes",p.team)
	return open

func record_risk(p:CharacterBody3D,risk:float)->bool:
	var open:=risk<0.86
	if diagnostics_enabled:
		diag_inc("ai_lane_checks",p.team)
		diag_inc("ai_open_lanes" if open else "ai_blocked_lanes",p.team)
	return open

func evaluate_lane(p:CharacterBody3D,aim:Vector3)->bool:
	var shot_lane:=absf(aim.z)>=52.0
	return passing_risk(p,aim,false,shot_lane)<0.86

func clear_shot_lane(p:CharacterBody3D,aim:Vector3)->bool:
	var start:=flat(ball.position)
	var end:=flat(aim)
	var length:=start.distance_to(end)
	if length<0.5 or length>31.0: return false
	var direction:Vector3=(end-start).normalized()
	for defender in side_roster(1-p.team):
		if defender.is_keeper: continue
		var relative:=flat(defender.position-start)
		var along:=relative.dot(direction)
		if along<0.45 or along>length: continue
		var intercept:=start+direction*along
		var ball_time:=estimated_pass_time(along,Tuning.SHOT_AI_POWER)
		if flat(defender.position-intercept).length()<0.75 or lane_intercept_time(defender,intercept)<ball_time-0.08:
			return false
	return true

func likely_offside(p:CharacterBody3D,team:int) -> bool:
	var side:float=-1.0 if team==0 else 1.0
	var progress:=p.position.z*side
	if progress<=0:
		return false
	var line:float=offside_line(team)
	return progress>line+Balance.OFFSIDE_DECISION_TOLERANCE and progress>ball.position.z*side+Balance.OFFSIDE_DECISION_TOLERANCE

func offside_line(team:int) -> float:
	# Two greatest live opponent depths, in roster order. This is the
	# exact second-greatest value of the old array sort (including ties),
	# without constructing/sorting an Array on every receiver/AI query.
	var side:float=-1.0 if team==0 else 1.0
	var first:float=-INF
	var second:float=-INF
	var count:=0
	for q in (side_roster(1-team) if team in [0,1] else active_roster):
		var depth:=q.position.z*side
		count+=1
		if depth>=first:
			second=first
			first=depth
		elif depth>second:
			second=depth
	return second if count>=2 else 50.0

func dribble_lane(p:CharacterBody3D,side:float) -> Vector3:
	# Select a reachable local lane through open grass. A fixed distant goal
	# cannot steer around the first defender and makes carriers collide.
	var goal:=Vector3(p.position.x*0.82,0,side*50.0)
	# A wide carrier has a real touchline route instead of being funnelled
	# inside by every dribble decision. Cut inward after the byline approach.
	if absf(p.position.x)>22.0 or (absf(p.home.x)>=Balance.WIDE_ROLE_X and absf(p.position.x)>18.0):
		var flank:=signf(p.position.x) if absf(p.position.x)>2.0 else signf(p.home.x)
		var depth:float=p.position.z*side
		var width:=lerpf(Balance.WING_MIN_X,Balance.WING_MAX_X,smoothstep(4.0,36.0,depth))
		goal.x=flank*width if depth<42.0 else p.position.x*0.78
		# Once committed to the flank, attack free space outside the fullback.
		if depth>4.0 and depth<46.0 and absf(p.position.x)>26.0 and absf(p.position.x)<32.4:
			var outside:=Vector3(flank*32.1,0,side*minf(49.0,depth+5.5))
			if clearance(outside,p.team)>3.0 and clearance(p.position.lerp(outside,0.5),p.team)>2.2:
				goal=outside
	var origin:=flat(p.position)
	var travel_heading:=flat(p.velocity).normalized()
	var forward:=flat(goal-p.position).normalized()
	var best:=goal
	var best_score:float=-INF
	# Each candidate reads the same frozen local geometry: no bodies move
	# inside dribble_lane(). Gather the eligible offsets exactly once, in
	# unchanged roster order. Every candidate still uses the same pressure
	# penalty and live endpoint clearance, with no reduced AI cadence.
	var neighbours:Array[Vector3]=[]
	var rival_flags:Array[bool]=[]
	var opponent_positions:Array[Vector3]=[]
	for q in active_roster:
		if q==p: continue
		var opponent:bool=q.team!=p.team
		var at:=q.position
		if opponent: opponent_positions.append(at)
		var relative:=flat(at-p.position)
		if relative.length_squared()>38.0: continue
		neighbours.append(relative)
		rival_flags.append(opponent)
	for turn in [0.0,-0.48,0.48,-0.92,0.92,-1.35,1.35]:
		var direction:=forward.rotated(Vector3.UP,float(turn))
		var endpoint:=origin+direction*4.4
		endpoint.x=clampf(endpoint.x,-32.5,32.5)
		endpoint.z=clampf(endpoint.z,-50.5,50.5)
		var value:=direction.dot(forward)*2.65+direction.dot(travel_heading)*0.65
		for i in neighbours.size():
			var relative:=neighbours[i]
			var along:=relative.dot(direction)
			if along<0.0 or along>4.5: continue
			var clearance:float=(relative-direction*along).length()
			var rival:=rival_flags[i]
			var ideal:float=1.65 if rival else 1.05
			value-=maxf(0.0,ideal-clearance)*(2.6 if rival else 1.3)*(1.0-along/6.0)
		value+=minf(3.0,snapshot_clearance(endpoint,opponent_positions))*0.40
		if value>best_score:
			best_score=value
			best=endpoint
	return best

func snapshot_clearance(point:Vector3,opponents:Array[Vector3])->float:
	var best_squared:=400.0
	var nearest:=Vector3.ZERO
	var found:=false
	for at in opponents:
		var offset:=flat(at-point)
		var squared:=offset.length_squared()
		if squared<best_squared:
			best_squared=squared
			nearest=offset
			found=true
	return minf(20.0,nearest.length()) if found else 20.0

# Proximity alone cannot tell a sprinting attacker whether he is trapped.
# A defender 1m behind at the same speed should not make an otherwise free
# forward lane look blocked and trigger a premature speculative shot.
func can_escape_rear_pressure(p:CharacterBody3D,target:Vector3,side:float)->bool:
	var path:=flat(target-p.position)
	if path.length()<3.0: return false
	var heading:=path.normalized()
	var pace:=flat(p.velocity).dot(heading)
	if pace<4.0 or heading.z*side<0.70 or clearance(target,p.team)<=2.6: return false
	var trailing:=false
	for opponent in active_roster:
		if opponent.team==p.team: continue
		var relative:=flat(opponent.position-p.position)
		if relative.length_squared()>64.0: continue
		if relative.length()<2.9:
			# Lateral or goal-side pressure still warrants the normal escape
			# pass/shot choice. Only genuine trailing cover is relaxed.
			if relative.dot(heading)>=-0.35: return false
			trailing=true
		for travel in [1.5,3.0,4.4]:
			var waypoint:=flat(p.position)+heading*minf(float(travel),path.length())
			if lane_intercept_time(opponent,waypoint)<=minf(float(travel),path.length())/pace+0.08:
				return false
	return trailing

# A holding-time limit should prompt an escape pass when play stalls, not
# automatically interrupt the live carrier who is already advancing unopposed.
# Sample the same reachable lane used by drive; a real opponent who can reach
# a waypoint wins the safety check. No override of pressure, shots or requests.
func open_advancing_carry(p:CharacterBody3D,target:Vector3,side:float)->bool:
	var path:=flat(target-p.position)
	if path.length()<3.2 or clearance(p.position,p.team)<3.1 or clearance(target,p.team)<3.0:
		return false
	var heading:=path.normalized()
	var pace:=flat(p.velocity).dot(heading)
	if pace<4.0 or heading.z*side<0.70:
		return false
	for opponent in active_roster:
		if opponent.team==p.team or flat(opponent.position-p.position).length_squared()>90.25: continue
		for travel in [1.5,3.0,4.4]:
			var length:=minf(float(travel),path.length())
			var point:=flat(p.position)+heading*length
			if lane_intercept_time(opponent,point)<=length/pace+0.12: return false
	return true

func try_wide_outlet(p:CharacterBody3D,side:float)->bool:
	var depth:=p.position.z*side
	if carrier!=p or absf(p.position.x)>17.0 or depth< -30.0 or depth>29.0 or held_time<BoundaryBalance.OUTLET_HOLD: return false
	# A wide outlet relieves central pressure or a blocked forward lane.
	if (request>0 and not cross_request and p.team==user.team) or (clearance(p.position,p.team)>3.1 and clearance(p.position+Vector3(0,0,side*4.5),p.team)>2.5): return false
	var receiver:CharacterBody3D
	var best:float=-INF
	var aim:=Vector3.ZERO
	var switch_receiver:CharacterBody3D
	var switch_best:float=-INF
	var switch_aim:=Vector3.ZERO
	for mate in active_roster:
		if mate==p or mate.team!=p.team or mate.is_keeper or not receive_eligible(mate) or likely_offside(mate,p.team): continue
		if absf(mate.position.x)<BoundaryBalance.OUTLET_MIN_X: continue
		var candidate:=ground_pass_aim(p,mate)
		candidate.x=clampf(candidate.x,-33.0,33.0)
		candidate.z=clampf(candidate.z,-50.0,50.0)
		var distance:=flat(candidate-ball.position).length()
		var gain:float=(candidate.z-p.position.z)*side
		if distance<9.0 or distance>34.0 or gain<(-4.0 if depth< -8.0 else -1.0): continue
		var switch:=distance>BoundaryBalance.OUTLET_MAX_DISTANCE
		# Longer switches are a strictly safe fallback, never a replacement
		# for an original already viable short outlet. Use only a genuinely
		# central carrier with an open forward diagonal and space to receive.
		if switch and (absf(p.position.x)>8.0 or gain<2.0): continue
		var space:=clearance(candidate,p.team)
		if space<(4.5 if switch else BoundaryBalance.OUTLET_MIN_SPACE): continue
		var risk:=passing_risk(p,candidate)
		if risk>(0.26 if switch else BoundaryBalance.OUTLET_MAX_RISK): continue
		var margin:=receiver_margin(p,mate,candidate)
		if margin<(0.10 if switch else BoundaryBalance.OUTLET_MIN_MARGIN): continue
		var value:float=space*1.4+gain*0.35-distance*0.15-risk*7.5+clampf(margin,0.0,1.0)*2.5
		if switch:
			diag_inc("wide_switch_opportunities",p.team)
			if value>switch_best:
				switch_best=value
				switch_receiver=mate
				switch_aim=candidate
			continue
		if value>best:
			best=value
			receiver=mate
			aim=candidate
	if receiver==null and is_instance_valid(switch_receiver):
		receiver=switch_receiver
		aim=switch_aim
	if receiver==null: return false
	var event:="wide_switches" if flat(aim-ball.position).length()>BoundaryBalance.OUTLET_MAX_DISTANCE else "wide_outlets"
	return schedule_kick(p,aim,ground_speed_to(aim,p.skill("pass")),0.12,0.0,"pass",receiver,false,true,event,true)

# Predict an attainable aerial pass to the moving recipient, not the goal.
# Use the existing drag/gravity forecast and accept only clear airborne
# corridors with a physically reachable landing. Nothing claims the ball.
func ai_aerial_plan(p:CharacterBody3D,q:CharacterBody3D,requested:bool=false)->Dictionary:
	if not is_instance_valid(q) or q==p or q.team!=p.team or q.is_keeper or not receive_eligible(q) or likely_offside(q,p.team):
		return {}
	var origin:=flat(ball.position)
	var start:=flat(q.position)
	var travel:=origin.distance_to(start)
	if travel<10.5 or travel>34.0: return {}
	var time:=clampf(1.30+travel*0.024,1.55,2.12)
	var speed_velocity:=flat(q.velocity).limit_length(receiving_run_speed(q))
	var lead:=reachable_lead(q,speed_velocity*time*(0.86 if requested else 0.80),time).limit_length(9.0)
	var target:=start+lead
	target.x=clampf(target.x,-32.2,32.2)
	target.z=clampf(target.z,-49.5,49.5)
	travel=origin.distance_to(target)
	if travel<9.0 or travel>35.0 or clearance(target,p.team)<2.9: return {}
	var direction:Vector3=(target-origin).normalized()
	# A player turning sharply away cannot launch a reliable lob.
	if p.facing.dot(direction)< -0.40: return {}
	var lift:=4.95*time
	var speed:=clampf((exp(Football.AIR_DRAG*travel)-1.0)/(Football.AIR_DRAG*time),9.0,27.0)
	var forecast:Dictionary={}
	for iteration in range(3):
		forecast=SetPieceTarget.forecast(ball.position,direction*speed+Vector3.UP*lift,0.0)
		var actual:=origin.distance_to(flat(Vector3(forecast.endpoint)))
		if actual<0.1: return {}
		if iteration<2: speed=clampf(speed*travel/actual,9.0,27.0)
	var landing:=flat(Vector3(forecast.endpoint))
	var arrival:float=forecast.seconds
	if landing.distance_to(target)>1.0 or absf(landing.x)>32.6 or absf(landing.z)>50.0 or lane_intercept_time(q,landing)>arrival+0.22:
		return {}
	# At playable height, an opponent who can get to the real sampled
	# flight before the ball makes this a bad lob. Higher arc clears feet.
	var points:PackedVector3Array=forecast.points
	var sample_times:PackedFloat32Array=forecast.sample_times
	for i in range(2,points.size()):
		var point:=points[i]
		var elapsed:=float(sample_times[i])
		for defender in active_roster:
			if defender.team==p.team: continue
			if point.y>(2.55 if defender.is_keeper else 1.80): continue
			if flat(defender.position-point).length()>elapsed*7.0+1.0: continue
			if lane_intercept_time(defender,point)<elapsed-0.06:
				return {}
	return {"aim":target,"landing":landing,"seconds":arrival,"speed":speed,"lift":lift,"receiver":q}

func schedule_ai_aerial_pass(p:CharacterBody3D,plan:Dictionary,requested:bool)->bool:
	if plan.is_empty(): return false
	var event:="ai_requested_crosses" if requested else "ai_aerial_passes"
	var accepted:=schedule_kick(p,plan.aim,plan.speed,plan.lift,0.0,"pass",plan.receiver,true,false,event,true,requested)
	if accepted and not pending_kick.is_empty():
		pending_kick["aerial_target"]=plan.landing
		pending_kick["aerial_seconds"]=plan.seconds
		pending_kick["pass_intent"]={"action":"ORTA","reason":"ai_cross_request" if requested else "ai_air_lane"}
	return accepted

func try_requested_cross(p:CharacterBody3D)->bool:
	if not cross_request or request<=0.0 or p==user or p.team!=user.team or not on_field or not active_roster.has(user) or p.is_keeper or held_time<0.35: return false
	if ai_tick-ai_air_decision_tick<8: return false
	ai_air_decision_tick=ai_tick
	return schedule_ai_aerial_pass(p,ai_aerial_plan(p,user,true),true)

func try_ai_aerial_pass(p:CharacterBody3D,side:float)->bool:
	if p==user or p.is_keeper or held_time<1.25 or (request>0.0 and p.team==user.team) or ai_tick-ai_air_decision_tick<10:
		return false
	if clearance(p.position,p.team)>3.0 and clearance(p.position+Vector3(0,0,side*4.5),p.team)>2.4:
		return false
	ai_air_decision_tick=ai_tick
	# Limit the more expensive flight solver to the best few real forward
	# runs whose rolling passing channels are blocked, not every teammate.
	var runs:Array[Dictionary]=[]
	for q in active_roster:
		if q==p or q.team!=p.team or q.is_keeper or not receive_eligible(q) or likely_offside(q,p.team): continue
		if q.velocity.z*side<2.2: continue
		var gain:float=(q.position.z-p.position.z)*side
		var distance:=flat(q.position-ball.position).length()
		if gain<5.0 or distance<12.0 or distance>31.0: continue
		var ground:=ground_pass_aim(p,q)
		if passing_risk(p,ground)<0.58: continue
		if clearance(ground,p.team)<2.8: continue
		runs.append({"player":q,"value":gain*0.55+minf(6.0,clearance(ground,p.team))*0.8-distance*0.12})
	runs.sort_custom(func(a,b):return float(a.value)>float(b.value))
	for i in range(mini(3,runs.size())):
		var plan:=ai_aerial_plan(p,runs[i].player)
		if schedule_ai_aerial_pass(p,plan,false): return true
	return false

# A winger in space can advance toward the byline instead of crossing
# automatically as soon as his X passes the old wide threshold. Keep a
# physical, reachable lane; never defer when pressure closes that lane.
func can_progress_to_byline(p:CharacterBody3D,side:float)->bool:
	var depth:float=p.position.z*side
	if absf(p.position.x)<27.0 or depth<34.0 or depth>44.0 or p.stamina<0.23: return false
	if clearance(p.position,p.team)<3.4: return false
	var target:=Vector3(signf(p.position.x)*32.1,0,side*minf(49.0,depth+5.5))
	var path:=flat(target-p.position)
	var heading:=path.normalized()
	if heading.z*side<0.78 or p.facing.dot(heading)<0.35: return false
	var pace:=maxf(3.2,flat(p.velocity).dot(heading))
	for distance in [1.8,3.5,5.2]:
		var step:=minf(float(distance),path.length())
		var point:=flat(p.position)+heading*step
		if clearance(point,p.team)<2.8: return false
		for opponent in active_roster:
			if opponent.team==p.team or flat(opponent.position-point).length()>12.0: continue
			if lane_intercept_time(opponent,point)<step/pace+0.20: return false
	return true

# Time-to-ball targeting for a real wide cross. First solve a moving
# teammate's attainable box location; the expensive flight correction is
# reserved for the chosen runner. The ball remains completely physical.
func wide_delivery_target(p:CharacterBody3D,q:CharacterBody3D)->Dictionary:
	var origin:=flat(ball.position)
	var start:=flat(q.position)
	var velocity:=flat(q.velocity).limit_length(receiving_run_speed(q))
	var aim:=start
	var duration:=1.15
	for i in range(3):
		duration=clampf(origin.distance_to(aim)/17.0,1.15,2.45)
		var lead:=reachable_lead(q,velocity*duration*0.95,duration).limit_length(10.0)
		aim=start+lead
		aim.x=clampf(aim.x,-17.5,17.5)
		aim.z=clampf(aim.z,-49.0,49.0)
	return {"aim":aim,"seconds":duration}

func wide_delivery_launch(p:CharacterBody3D,q:CharacterBody3D)->Dictionary:
	var route:=wide_delivery_target(p,q)
	var origin:=flat(ball.position)
	var target:Vector3=route.aim
	var travel:=origin.distance_to(target)
	if travel<11.0 or travel>43.0: return {}
	var duration:float=route.seconds
	var damping:=float(ProjectSettings.get_setting("physics/3d/default_linear_damp",0.1))
	var direction:Vector3=(target-origin).normalized()
	var speed:=clampf(Delivery.launch_for_distance(travel,duration,damping),10.0,27.0)
	var lift:=clampf(Delivery.loft_for_height(Football.RADIUS-ball.position.y,duration,damping),3.0,12.2)
	var forecast:Dictionary={}
	for i in range(4):
		forecast=SetPieceTarget.forecast(ball.position,direction*speed+Vector3.UP*lift,0.0)
		var actual:=origin.distance_to(flat(Vector3(forecast.endpoint)))
		if actual<0.10 or not bool(forecast.airborne): return {}
		if i<3: speed=clampf(speed*travel/actual,10.0,27.0)
	var landing:=flat(Vector3(forecast.endpoint))
	if landing.distance_to(target)>1.2 or absf(landing.x)>33.0 or absf(landing.z)>51.0: return {}
	return {"aim":target,"speed":speed,"lift":lift,"landing":landing,"seconds":forecast.seconds}

# Open-play runs are different from set-piece choreography. Assign up to
# three independent lanes without commandeering either human.
var open_box_runs:Dictionary={}
var open_box_carrier:CharacterBody3D
var open_box_tick:=-100

func prepare_arriving_receiver(p:CharacterBody3D)->void:
	if not is_instance_valid(p) or carrier!=null or p!=intended_receiver or receive_window<=0.0: return
	var weight:=preload("res://scripts/receive_pose_profile.gd").arrival_readiness(p.position,ball.position,ball.linear_velocity,p.velocity)
	if weight>0.0:
		p.prepare_receive_pose(ball.position,weight,ball.linear_velocity,clearance(p.position,p.team))

func refresh_open_box_runs()->void:
	if not is_instance_valid(carrier) or carrier.is_keeper or restart!="" or absf(carrier.position.x)<20.0:
		open_box_runs.clear()
		open_box_carrier=null
		open_box_tick=-100
		return
	var side:float=-1.0 if carrier.team==0 else 1.0
	var depth:float=carrier.position.z*side
	if depth<25.0:
		open_box_runs.clear()
		open_box_carrier=null
		return
	if open_box_carrier==carrier and ai_tick-open_box_tick<6: return
	var old:=open_box_runs if open_box_carrier==carrier else {}
	open_box_carrier=carrier
	open_box_tick=ai_tick
	var flank:=signf(carrier.position.x)
	var legal:=maxf(ball.position.z*side,offside_line(carrier.team))-0.65
	var next:Dictionary={}
	# A near-post run, a staggered penalty-spot outlet and an optional
	# far-post run. Keep defenders in rest defence; no forced third runner.
	for lane in [Vector2(flank*7.0,minf(46.4,legal)),Vector2(0.0,minf(39.8,legal-2.5)),Vector2(-flank*8.0,minf(44.8,legal-0.2))]:
		var point:=Vector3(lane.x,0,side*lane.y)
		var gap:=clearance(point,carrier.team)
		if gap<1.65: continue
		var winner:CharacterBody3D
		var best:=-INF
		for q in active_roster:
			if q==carrier or manual_actor(q) or q.team!=carrier.team or q.is_keeper or not receive_eligible(q) or next.has(q) or active_wall_runner(q): continue
			if absf(q.home.z)>=27.0 or q.stamina<0.30 or likely_offside(q,q.team): continue
			var travel:=flat(q.position-point).length()
			if travel>15.5 or q.position.z*side<depth-18.0: continue
			var value:float=gap*0.45-travel*0.65+q.stamina*0.7
			if old.has(q) and Vector3(old[q]).distance_to(point)<3.0: value+=1.8
			if value>best:
				best=value
				winner=q
		if is_instance_valid(winner):
			next[winner]=point
			if not old.has(winner): diag_inc("box_run_assignments",carrier.team)
	open_box_runs=next

# A cutback is a rolling pass to a real, deeper teammate in a clear lane;
# it is not a scripted cross or a guaranteed goal. Preserve player requests.
func try_open_play_cutback(p:CharacterBody3D,side:float)->bool:
	if carrier!=p or manual_actor(p) or p.is_keeper or held_time<0.55 or p.position.z*side<43.0 or absf(p.position.x)<20.0 or absf(p.position.x)>33.0: return false
	if request>0.0 and p.team==user.team: return false
	var receiver:CharacterBody3D
	var target:=Vector3.ZERO
	var best:=-INF
	for q in active_roster:
		if q==p or q.team!=p.team or q.is_keeper or not receive_eligible(q) or likely_offside(q,p.team): continue
		# Cheap broad phase first; no prediction for remote defenders.
		if absf(q.position.x)>21.0 or q.position.z*side<25.0 or flat(q.position-ball.position).length()>37.0: continue
		var aim:=ground_pass_aim(p,q)
		var drop:float=(p.position.z-aim.z)*side
		var travel:=flat(aim-ball.position).length()
		if drop<2.0 or drop>14.0 or absf(aim.x)>13.5 or aim.z*side<32.5 or travel<7.0 or travel>29.0: continue
		var space:=clearance(aim,p.team)
		if space<2.5 or receiver_margin(p,q,aim)<-0.18: continue
		var risk:=passing_risk(p,aim)
		if risk>0.32: continue
		var value:=space*1.25-risk*10.0-absf(aim.z*side-40.5)*0.20-travel*0.10
		if value>best:
			best=value
			receiver=q
			target=aim
	if not is_instance_valid(receiver): return false
	return schedule_kick(p,target,ground_speed_to(target,p.skill("pass")),0.12,0.0,"pass",receiver,false,true,"open_play_cutbacks",true,false,true)

func try_wide_delivery(p:CharacterBody3D,side:float)->bool:
	if absf(p.position.x)<Balance.CROSS_MIN_X or p.position.z*side<Balance.CROSS_MIN_DEPTH or held_time<Balance.CROSS_MIN_HOLD:
		return false
	if p.position.z*side<39.0 and absf(p.position.x)<28.0 and clearance(p.position,p.team)>3.2 and clearance(p.position+Vector3(0,0,side*4.5),p.team)>2.8:
		return false
	var receiver:CharacterBody3D
	var target:=Vector3.ZERO
	var best:float=-INF
	for q in active_roster:
		if q==p or q.team!=p.team or q.is_keeper or not receive_eligible(q) or likely_offside(q,p.team):
			continue
		if q.position.z*side<32.0 or absf(q.position.x)>17.0: continue
		var aim:Vector3=wide_delivery_target(p,q).aim
		var travel:=flat(aim-ball.position).length()
		if travel<11.0 or travel>43.0 or clearance(aim,p.team)<2.0: continue
		var score_value:=minf(6.0,clearance(aim,p.team))*1.7+aim.z*side*0.16-travel*0.12
		if score_value>best:
			best=score_value
			target=aim
			receiver=q
	if receiver==null: return false
	# Crossing to someone not yet in a good near-goal lane is often less
	# useful than advancing a few metres. No extra dribble time in pressure.
	if target.z*side<40.5 and can_progress_to_byline(p,side):
		return false
	var plan:=wide_delivery_launch(p,receiver)
	if plan.is_empty(): return false
	var accepted:=schedule_kick(p,plan.aim,plan.speed,plan.lift,0.0,"pass",receiver,true,false,"wide_crosses",true)
	if accepted and not pending_kick.is_empty():
		pending_kick["ai_wide_route"]=true
		pending_kick["aerial_target"]=plan.landing
		pending_kick["pass_intent"]={"action":"ORTA","reason":"ai_wide_flight"}
	return accepted

func try_emergency_clearance(p:CharacterBody3D,side:float)->bool:
	# A defender physically trapped against his own touchline may trade
	# possession for safe territory. Preserve a real reachable outlet and
	# never clear merely to generate a throw-in.
	if carrier!=p or manual_actor(p) or p.position.z*side> -14.0 or absf(p.position.x)<25.0 or held_time<0.55 or clearance(p.position,p.team)>1.35:
		return false
	if request>0.0 and p.team==user.team: return false
	for mate in active_roster:
		if mate==p or mate.team!=p.team or mate.is_keeper or not receive_eligible(mate) or likely_offside(mate,p.team): continue
		var distance:=flat(mate.position-p.position).length()
		if distance<2.5 or distance>18.0: continue
		var target:=ground_pass_aim(p,mate)
		if clearance(target,p.team)>1.9 and passing_risk(p,target)<0.48 and receiver_margin(p,mate,target)> -0.14: return false
	var direction:=Vector3(signf(p.position.x)*0.60,0,side).normalized()
	var accepted:=schedule_kick(p,p.position+direction*18.0,Balance.CLEAR_SPEED,Balance.CLEAR_LOFT,0.0,"pass",null,false,false,"boundary_clearances",true)
	if accepted: diag_inc("emergency_clearances",p.team)
	return accepted

func try_touchline_clearance(p:CharacterBody3D,side:float)->bool:
	# A trapped defender may send the ball down the flank and out rather
	# than hand an opponent an easy chance. This is conditional on pressure.
	if carrier!=p or p.position.z*side>Balance.CLEAR_OWN_DEPTH or absf(p.position.x)<Balance.CLEAR_MIN_X or clearance(p.position,p.team)>Balance.CLEAR_PRESSURE or held_time<0.80:
		return false
	if clearance(p.position,p.team)>1.55:
		for mate in active_roster:
			if mate==p or mate.team!=p.team or mate.is_keeper: continue
			var distance:=flat(mate.position-p.position).length()
			if distance<3.0 or distance>16.5 or (mate.position.z-p.position.z)*side< -4.0: continue
			if clearance(mate.position,p.team)>2.5 and passing_risk(p,mate.position)<0.42:
				return false
	var direction:=Vector3(signf(p.position.x)*0.60,0,side).normalized()
	return schedule_kick(p,p.position+direction*18.0,Balance.CLEAR_SPEED,Balance.CLEAR_LOFT,0.0,"pass",null,false,false,"boundary_clearances",true)

func receiver_margin(p:CharacterBody3D,q:CharacterBody3D,aim:Vector3)->float:
	var distance:=flat(aim-ball.position).length()
	var arrival:=GroundPass.time_for(distance,ground_speed_to(aim,p.skill("pass")))
	return arrival-lane_intercept_time(q,flat(aim))

# Only an already open, reachable pass into the *actual* coordinated
# runner's movement receives a small preference. Manual aim, offside,
# pressure, pass risk and receiver arrival checks remain authoritative.
func rotation_pass_bonus(p:CharacterBody3D,q:CharacterBody3D,candidate:Vector3,risk:float,space:float,margin:float)->float:
	if p!=tactical_rotation_carrier or not tactical_rotation.has(q) or risk>=0.38 or space<2.65 or margin<0.0 or manual_actor(q): return 0.0
	var route:=flat(Vector3(tactical_rotation[q])-q.position)
	var lead:=flat(candidate-q.position)
	if route.length()<0.6 or lead.length()<0.5 or route.normalized().dot(lead.normalized())<0.55 or flat(q.velocity).dot(route.normalized())<1.0: return 0.0
	return 1.35*(1.0-risk)

func running_outlet_bonus(p:CharacterBody3D,q:CharacterBody3D,target:Vector3,risk:float,space:float,margin:float,policy:Dictionary)->float:
	if not formation_evolution_enabled or p!=carrier or manual_actor(p) or manual_actor(q) or (request>0.0 and p.team==user.team): return 0.0
	return TeamAI.running_outlet_bonus(flat(q.velocity),flat(target-q.position),-1.0 if p.team==0 else 1.0,risk,space,margin,float(policy.get("chase",0.0)))

func try_progressive_pass(p:CharacterBody3D,side:float) -> bool:
	# Line-breaking passes take priority over speculative shots when an
	# available teammate has space behind the midfield pressure line.
	var progress:float=p.position.z*side
	var context:=tactical_policy(p.team)
	if progress<12.0 or progress>35.5 or held_time<0.48:
		return false
	var receiver:CharacterBody3D
	var aim:=Vector3.ZERO
	var best:float=-INF
	for q in active_roster:
		if q==p or q.team!=p.team or q.is_keeper or not receive_eligible(q) or likely_offside(q,p.team):
			continue
		# A runner must be onside *when the ball leaves*, but the destination
		# may be beyond the defender line. Try both his feet and open grass.
		var at_feet:=ground_pass_aim(p,q)
		var candidates:Array[Vector3]=[at_feet]
		if q!=user or q.velocity.z*side>1.0:
			var into_space:=q.position+flat(ground_pass_aim(p,q,Vector3(0,0,side*3.0))-q.position).limit_length(6.4)
			into_space.z=clampf(into_space.z,-49.5,49.5)
			if flat(into_space-q.position).length()<6.5:
				candidates.append(into_space)
		for candidate in candidates:
			var gain:float=(candidate.z-p.position.z)*side
			var distance:=flat(candidate-p.position).length()
			var space:=clearance(candidate,p.team)
			if gain<4.5 or distance>29.0 or absf(candidate.x)>33.1 or space<1.65:
				continue
			var risk:=passing_risk(p,candidate)
			if not record_risk(p,risk): continue
			var margin:=receiver_margin(p,q,candidate)
			if margin< -0.28: continue
			var value:=gain+minf(6.0,space)*1.5-distance*0.27-risk*9.5+clampf(margin,0.0,1.0)*2.0
			value+=TeamAI.contextual_pass_preference(context,distance,gain,risk,space)
			value+=rotation_pass_bonus(p,q,candidate,risk,space,margin)
			value+=running_outlet_bonus(p,q,candidate,risk,space,margin,context)
			if absf(candidate.x)>24.0 and absf(candidate.x)-absf(p.position.x)>7.0 and space>3.4: value+=3.0
			if value>best:
				best=value
				aim=candidate
				receiver=q
	return receiver!=null and schedule_kick(p,aim,ground_speed_to(aim,p.skill("pass")),0.12,0.0,"pass",receiver,false,true,"ai_progressive",true)

func distribute(p: CharacterBody3D, sign_z: float) -> void:
	var best := -INF
	var aim := Vector3.ZERO
	var receiver: CharacterBody3D
	var fallback_receiver:CharacterBody3D
	var fallback_score:float=-INF
	var fallback_aim:=Vector3.ZERO
	var called: bool = request>0 and not cross_request and p.team==0
	var policy:Dictionary=tactical_policy(p.team)
	for q in active_roster:
		if q==p or q.team!=p.team or q.is_keeper or not receive_eligible(q) or likely_offside(q,p.team):
			continue
		var asked: bool = called and q==user
		var ahead := through_request if asked else q.velocity.z*sign_z>3.0
		var candidate := ground_pass_aim(p,q,Vector3(0,0,sign_z*2.2) if ahead else Vector3.ZERO)
		candidate.x = clampf(candidate.x,-33.4,33.4)
		candidate.z = clampf(candidate.z,-51,51)
		var length:=flat(candidate-p.position).length()
		var open:=clearance(candidate,p.team)
		var risk:=passing_risk(p,candidate)
		if length>3.0 and length<20.0 and open>1.2:
			var fallback_value:=open*2.0-length*0.15+(candidate.z-p.position.z)*sign_z*0.25-risk*13.0
			if fallback_value>fallback_score:
				fallback_score=fallback_value
				fallback_receiver=q
				fallback_aim=candidate
		if not record_risk(p,risk):
			continue
		var pressure:=1.0-smoothstep(1.5,4.0,clearance(p.position,p.team))
		var margin:=receiver_margin(p,q,candidate)
		var value := (candidate.z-p.position.z)*sign_z*0.88+minf(6,open)*1.3-candidate.distance_to(p.position)*0.25*float(policy.risk)-risk*(10.0+pressure*7.0)+clampf(margin,-1.0,1.0)*3.7
		if absf(candidate.x)>25.0 and absf(candidate.x)-absf(p.position.x)>7.0 and open>3.3: value+=5.5
		if length<14.0 and open>2.8 and risk<0.45: value+=4.2*(0.7+pressure)
		value-=maxf(0.0,length-16.0)*(0.12+0.20*pressure)
		if q==user:
			if career_match:
				value+=float(Career.current.get("trust",45))*0.035
			# Keep the controlled teammate involved when a real passing lane is open.
			if length<15.0 and open>1.8 and (candidate.z-p.position.z)*sign_z> -1.0:
				value+=2.1
		if p.is_keeper and p.keeper_hands and ahead and open>3 and risk<0.45:
			value+=6.0
		if asked:
			value += 12.0*(1.0-risk)
		value+=TeamAI.passing_preference(tactic_profiles[p.team],length,(candidate.z-p.position.z)*sign_z,risk,counter_active(p.team))
		value+=TeamAI.contextual_pass_preference(policy,length,(candidate.z-p.position.z)*sign_z,risk,open)
		value+=rotation_pass_bonus(p,q,candidate,risk,open,margin)
		value+=running_outlet_bonus(p,q,candidate,risk,open,margin,policy)
		if tactical_call_carrier==p and tactical_call==q and clock<tactical_call_until and risk<0.45:
			value+=2.4
		value+=match_rng.randf_range(-0.35,0.35)
		if value>best:
			best=value
			aim=candidate
			receiver=q
	if receiver==null and fallback_receiver!=null and clearance(p.position,p.team)<2.5 and held_time>0.8:
		receiver=fallback_receiver
		aim=fallback_aim
		best=fallback_score
		diag_inc("ai_fallback",p.team)
	if best>-INF:
		schedule_kick(p,aim,ground_speed_to(aim,p.skill("pass")),0.12,0.0,"pass",receiver,false,true,"ai_distribution",true,called)

func keeper_depth(b:Vector3, side:float) -> float:
	return Tuning.keeper_depth(b,side)

func forecast_crossing(b:Vector3, v:Vector3, plane:float) -> Vector3:
	# Curled airborne shots use the same integration as the ball and the
	# delivery preview. Retain the calibrated ground/bounce approximation.
	if absf(ball.spin)>3.0 and (b.y>0.30 or v.y>1.25):
		var exact:=Delivery.airborne_plane(b,v,ball.spin,plane,float(ProjectSettings.get_setting("physics/3d/default_linear_damp",0.1)))
		if exact.is_finite(): return exact
	var t:=clampf((plane-b.z)/v.z,0,1.5) if absf(v.z)>0.01 else 0.0
	var drag:=Football.AIR_DRAG*flat(v).length()
	if drag>0.001:
		t=(exp(drag*t)-1.0)/drag
	var bend:Vector3=Vector3.UP.cross(flat(v))*ball.spin*0.014*t*t
	return Vector3(b.x+v.x*(plane-b.z)/v.z+bend.x if absf(v.z)>0.01 else b.x,maxf(0.11,b.y+v.y*t-4.9*t*t),plane)

func glove_distance(p:CharacterBody3D,b:Vector3,v:Vector3,dt:float) -> float:
	var extension:=smoothstep(0.0,Balance.KEEPER_DIVE_EXTENSION,p.dive_time)
	var hand:=p.position+Vector3(p.glove_side*extension*Balance.KEEPER_ARM_REACH,lerpf(1.12,clampf(p.save_height,0.35,1.95),extension)+p.jump_height,0)
	var closest:=Geometry3D.get_closest_point_to_segment(hand,b-v*dt,b)
	return closest.distance_to(hand)

func glove_contact(p:CharacterBody3D,b:Vector3,v:Vector3,dt:float) -> bool:
	return glove_distance(p,b,v,dt)<=p.reach_radius+Football.RADIUS

func keeper_one_v_one_target(p:CharacterBody3D,side:float)->Vector3:
	if (not career_match and test_match_config.is_empty()) or not is_instance_valid(carrier) or carrier.team==p.team or carrier.is_keeper or p.save_time>0.0 or restart!="": return Vector3.INF
	# Skip the roster coverage scan entirely outside plausible 1v1 range.
	var point:=KeeperBalance.one_v_one_target(ball.position,carrier.position,carrier.facing,side,false)
	if not point.is_finite(): return point
	var own_goal:=Vector3(0,0,-side*52.5)
	var origin:=flat(carrier.position)
	var heading:=flat(own_goal-origin).normalized()
	var covered:=false
	for defender in active_roster:
		if defender.team!=p.team or defender==p or defender.is_keeper or not receive_eligible(defender): continue
		var offset:=flat(defender.position)-origin
		var along:=offset.dot(heading)
		if along>0.15 and along<5.0 and (offset-heading*along).length()<2.1:
			covered=true
			break
	return Vector3.INF if covered else point

func keeper_safe_parry(p:CharacterBody3D,point:Vector3,incoming:Vector3,response:Dictionary,side:float)->Vector3:
	var original:Vector3=response.velocity
	if (not career_match and test_match_config.is_empty()) or response.secured or response.kind=="corner": return original
	var danger:Array[Vector3]=[]
	for attacker in active_roster:
		if attacker.team==p.team: continue
		if flat(attacker.position-point).length()>7.0: continue
		danger.append(attacker.position+flat(attacker.velocity)*0.18)
	return KeeperBalance.safer_parry(point,incoming,original,side,response.kind=="punch",danger)

func keeper_hand_area(team:int,point:Vector3)->bool:
	return absf(point.x)<=20.16 and point.z*(1.0 if team==0 else -1.0)>=36.0 and absf(point.z)<52.5+Football.RADIUS

func keeper_handling(p:CharacterBody3D)->float:
	# This changes catch vs deflection at a proved save only. Neutral
	# skill is exact, very tired or weaker hands retain less contact energy.
	return clampf(1.0+(p.skill("defense")-1.0)*0.36-0.08*(1.0-smoothstep(0.08,0.35,p.stamina)),0.85,1.12)

func request_manual_keeper_save(lateral:float)->bool:
	if not on_field or not user.is_keeper or user.discipline_dismissed or restart!="" or ball.freeze or user.save_time>0.0 or (is_instance_valid(carrier) and carrier.team==user.team) or ball.linear_velocity.z<=2.0: return false
	if pass_awaited and last_pass_side==user.team and last_touch==user.team: return false
	# A short input window catches an actual arriving ball, not an
	# unconditional save within a sphere around the goalkeeper.
	if flat(ball.position-user.position).length()>6.0: return false
	if manual_keeper_save_left<=0.0: user.dive_time=0.0
	manual_keeper_save_left=0.18
	manual_keeper_save_axis=clampf(lateral,-1.0,1.0)
	return true

func advance_manual_keeper_save(dt:float)->bool:
	if manual_keeper_save_left<=0.0: return false
	if not on_field or not user.is_keeper or user.discipline_dismissed or restart!="" or ball.freeze or user.save_time>0.0 or (is_instance_valid(carrier) and carrier.team==user.team) or ball.linear_velocity.z<=2.0 or (pass_awaited and last_pass_side==user.team and last_touch==user.team):
		manual_keeper_save_left=0.0
		user.dive_time=0.0
		return false
	var incoming:=ball.linear_velocity
	var b:=ball.position
	var goal:=forecast_crossing(b,incoming,52.5)
	var intercept:=forecast_crossing(b,incoming,user.position.z)
	user.dive_time=minf(Tuning.KEEPER_DIVE_DURATION,user.dive_time+dt)
	user.glove_side=clampf((intercept.x-user.position.x)/Balance.KEEPER_ARM_REACH,-1.0,1.0)
	user.save_height=intercept.y
	var sweep_dt:=maxf(dt,1.0/float(Engine.physics_ticks_per_second))
	var point:=Geometry3D.get_closest_point_to_segment(user.position+Vector3.UP*0.8,b-incoming*sweep_dt,b)
	var body_gap:=flat(point-user.position).length()
	var direct:bool=body_gap<Balance.KEEPER_BODY_REACH and point.y<Tuning.KEEPER_DIRECT_HEIGHT
	var glove_gap:=glove_distance(user,b,incoming,sweep_dt)
	var glove_reach:float=user.reach_radius+Football.RADIUS
	if (direct or glove_gap<=glove_reach) and absf(b.z)<52.5 and keeper_hand_area(user.team,point):
		manual_keeper_save_left=0.0
		var edge:=clampf(glove_gap/glove_reach,0.0,1.0)
		if direct: edge=minf(edge,clampf(body_gap/Balance.KEEPER_BODY_REACH,0.0,1.0))
		var response:=KeeperBalance.save_response(point,incoming,goal,-1.0,user.position,user.velocity,edge,direct,keeper_handling(user))
		var secured:bool=response.secured
		var outgoing:Vector3=response.velocity
		if absf(manual_keeper_save_axis)>0.25 and absf(b.x)<0.5 and not secured:
			outgoing.x=absf(outgoing.x)*signf(manual_keeper_save_axis)
			outgoing=KeeperBalance.damp_parry(outgoing,incoming,point,-1.0,response.kind=="corner",response.kind=="punch")
		if diagnostics_enabled: trace_log().event(clock,"controlled_keeper_parry",b,incoming,user.team,{"player":user.jersey_number,"requested_v":BoundaryTrace.v3(outgoing),"form":response.kind})
		if secured: ball.apply_central_impulse((outgoing-incoming)*ball.mass)
		else: ball.deflect(outgoing)
		if not active_shot.is_empty() and int(active_shot.team)!=user.team: publish_shot_result("save")
		user.save_height=point.y
		user.save_time=Tuning.KEEPER_SAVE_TIME
		user.save_side=signf(point.x-user.position.x)
		user.begin_save(user.save_side,incoming.length(),goal.x,secured,true,str(response.kind),point)
		last_touch=user.team
		carrier=user if secured else null
		if secured:
			intended_receiver=null
			receive_window=0.0
			pass_awaited=false
			ground_pass_active=false
			claim_lock=0.32
			cooldown=0.34
		touch_delay=0.45
		saves+=1
		if career_match:
			close_touch()
			career_stats.saves+=1
		return true
	manual_keeper_save_left=maxf(0.0,manual_keeper_save_left-dt)
	if manual_keeper_save_left<=0.0: user.dive_time=0.0
	return false

func keeper_step(p: CharacterBody3D, side: float, dt: float) -> void:
	# A keeper already in possession should stabilize, look up and choose
	# a distribution rather than repeatedly chase his own carried ball.
	if carrier==p and p.keeper_hands:
		p.drive(Vector3.ZERO,false,dt)
		p.facing=Vector3(0,0,side)
		p.rig.rotation.y=0 if side<0 else PI
		if held_time>0.55 and cooldown<=0 and p.save_time<=0 and flat(ball.position-p.position).length()<1.15:
			distribute(p,side)
			if carrier==p and pending_kick.is_empty() and held_time>2.0:
				kick(p,p.position+Vector3(8,0,side*30),22,6)
		return
	var v := ball.linear_velocity
	var b := ball.position
	var depth := keeper_depth(b,side)
	var incoming := v.z*side < -3.0
	var one_v_one:=keeper_one_v_one_target(p,side)
	var track_flight:=incoming and not one_v_one.is_finite()
	if not incoming: keeper_contact_latched[p.team]=false
	var t := (p.position.z-b.z)/v.z if incoming else -1.0
	var target := Vector3(clampf(b.x*0.38,-2.45,2.45),0,-side*depth)
	var goal:=forecast_crossing(b,v,-side*52.5)
	var intercept:=forecast_crossing(b,v,p.position.z)
	if track_flight and t>=Tuning.KEEPER_REACT_EARLY and t<Balance.KEEPER_REACT_TIME and absf(goal.x)<Tuning.KEEPER_GOAL_REACH_X and p.save_time<=0:
		if p.dive_time<Balance.KEEPER_DIVE_EXTENSION:
			p.glove_side=clampf((intercept.x-p.position.x)/Balance.KEEPER_ARM_REACH,-1,1)
			p.save_height=intercept.y
		p.dive_time=minf(Tuning.KEEPER_DIVE_DURATION,p.dive_time+dt)
	else:
		p.dive_time=0
	p.jump_height=move_toward(p.jump_height,clampf(p.save_height-1.95,0,0.48)*smoothstep(0.0,Balance.KEEPER_DIVE_EXTENSION,p.dive_time),dt*3.5)
	if one_v_one.is_finite():
		target=one_v_one
	elif t>0 and t<Balance.KEEPER_TRACK_TIME and absf(goal.x)<4.25:
		# Hold goal-side depth during a threatening flight instead of stepping
		# forward into the ball path while trying to move laterally.
		target.z=p.position.z
		# A low angled ball can pass slightly outside the post at the
		# keeper plane before continuing diagonally into the net. Move
		# toward that real intercept instead of stopping at the post.
		var side_limit:=3.60 if b.y<0.28 and absf(v.y)<0.8 and absf(goal.x)<3.55 else 3.25
		target.x=clampf(intercept.x,-side_limit,side_limit)
	elif absf(b.z+side*52.5)<5 and absf(b.x)<4:
		target=b
	var closing_1v1:bool=one_v_one.is_finite() and is_instance_valid(carrier) and flat(carrier.velocity).dot(flat(Vector3(0,0,-side*52.5)-carrier.position).normalized())>2.0 and flat(target-p.position).length()>1.35 and p.stamina>0.30
	var keeper_motion:=flat(target-p.position)
	var keeper_input:Vector3=(keeper_motion*Balance.KEEPER_MOVE_FACTOR).limit_length()
	if closing_1v1:
		# Approach at a pace the body can still stop at the station.
		var brake_speed:=sqrt(2.0*maxf(8.0,14.0*p.skill("physical")*p.fatigue_acceleration())*keeper_motion.length())*0.90
		keeper_input=keeper_motion.normalized()*clampf(brake_speed/maxf(1.0,p.available_run_speed()),0.0,1.0)
	p.drive(keeper_input,incoming or closing_1v1,dt)
	p.rig.rotation.y=0 if side<0 else PI
	p.facing=Vector3(0,0,side)
	# Once the body has shifted toward a rolling shot, the low glove
	# must not remain aimed at its old pre-dive body offset. Adjust the
	# existing hand angle within real arm reach; no added body radius.
	if incoming and b.y<0.28 and absf(v.y)<0.8 and p.dive_time>0 and p.save_time<=0:
		var current_intercept:=forecast_crossing(b,v,p.position.z)
		p.glove_side=move_toward(p.glove_side,clampf((current_intercept.x-p.position.x)/Balance.KEEPER_ARM_REACH,-1,1),dt*4.5)
	var offset:=flat(b-p.position)
	var swept_contact:=Geometry3D.get_closest_point_to_segment(p.position+Vector3.UP*0.8,b-v*dt,b)
	var body_gap:=flat(swept_contact-p.position).length()
	var direct:bool=body_gap<Balance.KEEPER_BODY_REACH and swept_contact.y<Tuning.KEEPER_DIRECT_HEIGHT
	var glove_gap:=glove_distance(p,b,v,dt) if incoming else INF
	var glove_reach:float=p.reach_radius+Football.RADIUS
	if incoming and not (pass_awaited and last_pass_side==p.team and last_touch==p.team) and not keeper_contact_latched[p.team] and p.save_time<=0 and (direct or glove_gap<=glove_reach) and absf(b.z)<52.5 and touch_delay<0.32:
		keeper_contact_latched[p.team]=true
		keeper_contact_index[p.team]+=1
		diag_inc("keeper_attempts",p.team)
		var edge:float=clampf(glove_gap/glove_reach,0.0,1.0)
		if direct: edge=minf(edge,clampf(body_gap/Balance.KEEPER_BODY_REACH,0.0,1.0))
		var risk:=KeeperBalance.ground_contact_risk(KeeperBalance.miss_probability(goal,b,v,edge),swept_contact,v,absf(swept_contact.x-p.position.x)/Balance.KEEPER_BODY_REACH,direct)
		risk=KeeperBalance.low_hand_contact_risk(risk,swept_contact,v,edge,p.dive_time>=Balance.KEEPER_DIVE_EXTENSION*0.80,direct)
		risk=clampf(risk*(1.0-clampf((p.skill("defense")-1.0)*0.85,-0.25,0.25)),0.0,0.92)
		var roll:=KeeperBalance.contact_roll(match_rng.seed,p.team,keeper_contact_index[p.team])
		if roll<risk:
			# No impulse and no goal awarded here. A missed reaction leaves
			# the ball on its actual trajectory, with no repeated RNG retries.
			diag_inc("keeper_misses",p.team)
			if diagnostics_enabled:
				trace_log().event(clock,"keeper_missed_contact",ball.position,v,p.team,{"player":p.jersey_number})
			p.save_height=b.y
			p.save_side=signf(offset.x)
			p.save_time=Tuning.KEEPER_SAVE_TIME
			p.begin_save(p.save_side,v.length(),goal.x,false,false)
			return
		# An aligned low ball can be controlled rather than needlessly pushed
		# loose. Only a real close body/boot contact is eligible; hard corner
		# shots and aerial contacts remain actual parries.
		var response:=KeeperBalance.save_response(swept_contact,v,goal,side,p.position,p.velocity,edge,direct,keeper_handling(p))
		var secured:bool=response.secured and keeper_hand_area(p.team,swept_contact)
		if response.secured and not secured: response=KeeperBalance.save_response(swept_contact,v,goal,side,p.position,p.velocity,1.0,false)
		var outgoing:Vector3=keeper_safe_parry(p,swept_contact,v,response,side)
		if secured:
			ball.apply_central_impulse((outgoing-v)*ball.mass)
			diag_inc("keeper_collections",p.team)
			if diagnostics_enabled:
				trace_log().event(clock,"keeper_collection",ball.position,v,p.team,{"player":p.jersey_number,"form":response.kind})
		else:
			ball.deflect(outgoing)
			diag_inc("keeper_parries",p.team)
			if diagnostics_enabled:
				trace_log().event(clock,"keeper_parry",ball.position,v,p.team,{"player":p.jersey_number,"requested_v":BoundaryTrace.v3(outgoing),"form":response.kind})
			if outgoing.z*side<0.0: diag_inc("keeper_angled_parries",p.team)
		last_touch=p.team
		if not active_shot.is_empty() and int(active_shot.team)!=p.team:
			publish_shot_result("save")
		if p.team!=user.team and player_match_analysis.pending=="shot": analysis_finish("save")
		if career_match:
			if user_shot_pending and absf(goal.x)<3.55 and goal.y<2.33:
				career_stats.on_target+=1
			close_touch()
		p.save_height=b.y
		p.save_time=Tuning.KEEPER_SAVE_TIME
		p.save_side=signf(offset.x)
		p.begin_save(p.save_side,v.length(),goal.x,secured,true,str(response.kind),swept_contact)
		carrier=p if secured else null
		if secured:
			intended_receiver=null
			receive_window=0.0
			pass_awaited=false
			ground_pass_active=false
			claim_lock=0.32
		cooldown=Tuning.KEEPER_SAVE_COOLDOWN
		touch_delay=Tuning.KEEPER_TOUCH_DELAY
		saves+=1
	elif carrier==p and held_time>0.35 and cooldown<=0 and p.save_time<=0:
		distribute(p,side)
		if carrier==p:
			kick(p,Vector3(8,0,0),18,4)

func support_space(p:CharacterBody3D) -> Vector3:
	var away:=Vector3.ZERO
	for mate in active_roster:
		if mate==p or mate.team!=p.team or mate.is_keeper:
			continue
		var separation:=flat(p.position-mate.position)
		if separation.length_squared()<16.0:
			away+=separation.normalized()*(4.0-separation.length())
	return away.limit_length(3.0)

func team_identity_name(team:int)->String:
	return TeamAI.identity_label(tactic_profiles[team])

func tactical_roster()->Array[CharacterBody3D]:
	# Discipline integration keeps a fixed index roster for resume/replays.
	# Target selection must instead see the active players.
	return get("active_roster") if "active_roster" in self else players

func tactical_enabled(team:int)->bool:
	# Keep the balanced training fixture's stable reference behavior.
	# All career teams (including balanced clubs), and chosen styles, use
	# the additional collaboration decisions.
	return career_match or not test_match_config.is_empty() or tactic_profiles[team]!="BALANCED"

func counter_active(team:int)->bool:
	return tactic_profiles[team]=="COUNTER" and clock<tactical_transition_until[team]

func reset_tactical_play()->void:
	open_box_runs.clear()
	open_box_carrier=null
	open_box_tick=-100
	arc_press_memory.clear()
	tactical_help.clear()
	tactical_help_tick=-100
	tactical_control_team=-1
	tactical_transition_until.assign([-1.0,-1.0])
	tactical_wall.clear()
	tactical_rotation.clear()
	tactical_rotation_carrier=null
	tactical_rotation_used=false
	tactical_screen_plan.clear()
	tactical_screen_tick=-100
	tactical_call=null
	tactical_call_carrier=null
	tactical_call_until=0.0
	tactical_call_tick=-100
	tactical_outlet_tick=-100
	contextual_outlet_tick=-100

func observe_tactical_kick(p:CharacterBody3D, receiver:CharacterBody3D,kind:String,rolling:bool)->void:
	# Called only after a successful physical kick; no animation-triggered
	# passes, ownership changes or synthetic completion counters.
	if not tactical_wall.is_empty():
		if tactical_wall.phase=="received" and p==tactical_wall.relay and receiver==tactical_wall.passer and kind=="pass" and rolling and clock<tactical_wall.expires:
			tactical_wall.phase="returning"
			tactical_wall.expires=clock+receive_window
			return
		tactical_wall.clear()
	if not tactical_enabled(p.team) or restart!="" or kind!="pass" or not rolling or p.is_keeper or not is_instance_valid(receiver) or receiver==p or receiver.is_keeper or not receive_eligible(receiver) or not tactical_roster().has(receiver):
		return
	var side:float=-1.0 if p.team==0 else 1.0
	var gap:=flat(receiver.position-p.position)
	# Only a close exchange between a moving, onside pair is a potential
	# one-two; a long clearance or ordinary stationary pass is not one.
	if gap.length()<4.0 or gap.length()>13.0 or absf(p.home.z)>=27.0 or gap.z*side< -2.0 or gap.z*side>8.0 or p.velocity.z*side<1.5 or p.stamina<0.35 or likely_offside(receiver,p.team): return
	tactical_wall={"passer":p,"relay":receiver,"phase":"outgoing","expires":clock+minf(4.0,receive_window+1.25),"run_target":Vector3.INF,"run_tick":-100}

func observe_tactical_receive(p:CharacterBody3D)->void:
	if tactical_wall.is_empty(): return
	if tactical_wall.phase=="outgoing" and p==tactical_wall.relay and clock<tactical_wall.expires and not flagged.has(p):
		tactical_wall.phase="received"
		tactical_wall.expires=clock+1.65
	elif tactical_wall.phase=="returning" and p==tactical_wall.passer and not flagged.has(p) and clock<tactical_wall.expires:
		diag_inc("ai_wall_completions",p.team)
		tactical_wall.clear()
	else:
		tactical_wall.clear()

func active_wall_runner(p:CharacterBody3D)->bool:
	if manual_actor(p) or tactical_wall.is_empty() or p!=tactical_wall.passer or tactical_wall.phase=="returning" or clock>=tactical_wall.expires: return false
	var relay:CharacterBody3D=tactical_wall.relay
	return is_instance_valid(relay) and tactical_roster().has(p) and tactical_roster().has(relay) and receive_eligible(p) and (carrier==relay or (carrier==null and intended_receiver==relay))

func try_wall_return(p:CharacterBody3D,side:float)->bool:
	if tactical_wall.is_empty() or tactical_wall.phase!="received" or p!=tactical_wall.relay or clock>=tactical_wall.expires or held_time<0.26 or held_time>1.6 or (request>0 and not cross_request and p.team==user.team and tactical_wall.passer!=user): return false
	var runner:CharacterBody3D=tactical_wall.passer
	if not is_instance_valid(runner) or not tactical_roster().has(runner) or not receive_eligible(runner) or likely_offside(runner,p.team): return false
	var aim:=ground_pass_aim(p,runner)
	var distance:=flat(aim-ball.position).length()
	if distance<3.2 or distance>17.0 or (aim.z-p.position.z)*side<0.4 or clearance(aim,p.team)<2.4 or passing_risk(p,aim)>0.42 or receiver_margin(p,runner,aim)< -0.20: return false
	# Normal timed contact and normal reception path, including intercepts.
	return schedule_kick(p,aim,ground_speed_to(aim,p.skill("pass")),0.12,0.0,"pass",runner,false,true,"ai_wall_returns",true,false,true)

func try_requested_pass(p:CharacterBody3D)->bool:
	# Honor an attainable user request ahead of discretionary outlets. A
	# threatened, offside or unavailable user is never owed possession.
	if request<=0.0 or cross_request or p==user or p.team!=user.team or not on_field or not tactical_roster().has(user) or not receive_eligible(user) or user.is_keeper or likely_offside(user,p.team) or held_time<0.24:
		return false
	var aim:=ground_pass_aim(p,user,Vector3.ZERO,through_request)
	var distance:=flat(aim-ball.position).length()
	if distance<3.0 or distance>28.0 or clearance(aim,p.team)<2.2 or passing_risk(p,aim,through_request)>0.47 or receiver_margin(p,user,aim)< -0.24: return false
	return schedule_kick(p,aim,ground_speed_to(aim,p.skill("pass"),through_request),0.12,0.0,"pass",user,false,true,"ai_distribution",true,true,true)

func try_identity_outlet(p:CharacterBody3D,side:float)->bool:
	var short:bool=tactic_profiles[p.team]=="SHORT_PASS" and held_time>=1.16 and held_time<3.3 and p.position.z*side<22.0
	var counter:bool=counter_active(p.team) and held_time>=0.42 and held_time<1.8 and p.position.z*side<28.0
	if (not short and not counter) or (request>0 and not cross_request and p.team==user.team) or p.is_keeper or ai_tick-tactical_outlet_tick<6: return false
	tactical_outlet_tick=ai_tick
	var runner:CharacterBody3D
	var target:=Vector3.ZERO
	var best:float=-INF
	for q in tactical_roster():
		if q==p or q.team!=p.team or q.is_keeper or not receive_eligible(q) or likely_offside(q,p.team): continue
		var distance:=flat(q.position-p.position).length()
		if distance<4.0 or distance>(15.0 if short else 29.0): continue
		var aim:=ground_pass_aim(p,q,Vector3(0,0,side*2.0) if counter and q!=user else Vector3.ZERO)
		var gain:float=(aim.z-p.position.z)*side
		var travel:=flat(aim-ball.position).length()
		if travel<4.0 or travel>(15.5 if short else 30.0) or gain<(0.5 if short else 6.0): continue
		var space:=clearance(aim,p.team)
		if space<2.6: continue
		var risk:=passing_risk(p,aim)
		if risk>(0.36 if short else 0.46) or receiver_margin(p,q,aim)< -0.15: continue
		var value:=space*0.8+gain*(0.35 if short else 0.85)-travel*0.20-risk*7.5
		if value>best:
			best=value
			runner=q
			target=aim
	if runner==null: return false
	return schedule_kick(p,target,ground_speed_to(target,p.skill("pass")),0.12,0.0,"pass",runner,false,true,"ai_short_passes" if short else "ai_counter_passes",true)

# A trailing side can move the ball forward before the final-third gate;
# a protecting side under actual pressure chooses a connected safe outlet.
# Both use the existing legal receiver, arrival and risk checks.
func try_contextual_outlet(p:CharacterBody3D,side:float,policy:Dictionary)->bool:
	var chase:bool=float(policy.get("chase",0.0))>0.35 and held_time>=0.70 and held_time<2.6 and p.position.z*side<12.0
	var protect:bool=float(policy.get("protect",0.0))>0.35 and held_time>=1.18 and held_time<3.5 and p.position.z*side<24.0 and clearance(p.position,p.team)<3.0
	if (not chase and not protect) or p.is_keeper or ai_tick-contextual_outlet_tick<6 or (request>0 and p.team==user.team): return false
	contextual_outlet_tick=ai_tick
	var receiver:CharacterBody3D
	var target:=Vector3.ZERO
	var best:float=-INF
	for q in active_roster:
		if q==p or q.team!=p.team or q.is_keeper or not receive_eligible(q) or likely_offside(q,p.team): continue
		var aim:=ground_pass_aim(p,q,Vector3(0,0,side*1.6) if chase and q!=user and q.velocity.z*side>1.0 else Vector3.ZERO)
		var travel:=flat(aim-ball.position).length()
		var gain:float=(aim.z-p.position.z)*side
		if travel<4.0 or travel>(27.0 if chase else 14.5) or gain<(5.0 if chase else -5.0): continue
		var space:=clearance(aim,p.team)
		var risk:=passing_risk(p,aim)
		var margin:=receiver_margin(p,q,aim)
		if space<2.8 or risk>(0.42 if chase else 0.29) or margin< -0.12: continue
		var value:=space*1.1+gain*(0.8 if chase else 0.22)-travel*(0.19 if chase else 0.30)-risk*9.5+clampf(margin,0.0,1.0)*2.0
		value+=running_outlet_bonus(p,q,aim,risk,space,margin,policy)
		if value>best:
			best=value
			receiver=q
			target=aim
	if receiver==null:return false
	return schedule_kick(p,target,ground_speed_to(target,p.skill("pass")),0.12,0.0,"pass",receiver,false,true,"ai_context_progressive" if chase else "ai_context_recycle",true)

func refresh_tactical_rotation(attack_help:Array[CharacterBody3D])->void:
	if tactical_rotation_carrier!=carrier:
		tactical_rotation.clear()
		tactical_rotation_carrier=carrier
		tactical_rotation_used=false
	if not is_instance_valid(carrier) or restart!="" or carrier.is_keeper or not tactical_enabled(carrier.team):
		tactical_rotation.clear()
		return
	var side:float=-1.0 if carrier.team==0 else 1.0
	var line:=maxf(ball.position.z*side,offside_line(carrier.team))
	if not tactical_rotation.is_empty():
		var invalid:=clock>=tactical_rotation_until or not attack_help.is_empty()
		for actor in tactical_rotation:
			if not is_instance_valid(actor) or not active_roster.has(actor) or not receive_eligible(actor) or manual_actor(actor) or active_wall_runner(actor) or actor==event_depth_runner or open_box_runs.has(actor):
				invalid=true
				break
			if Vector3(tactical_rotation[actor]).z*side>line-0.35:
				invalid=true
				break
		if invalid: tactical_rotation.clear()
		return
	if tactical_rotation_used or ai_tick%12!=0 or not attack_help.is_empty() or held_time<0.48 or not pending_kick.is_empty() or flat(carrier.velocity).length()<1.5: return
	var excluded:Dictionary={}
	for actor in active_roster:
		if manual_actor(actor) or not receive_eligible(actor) or active_wall_runner(actor) or actor==event_depth_runner or open_box_runs.has(actor): excluded[actor]=true
	tactical_rotation=RotationAI.plan(carrier,active_roster,line,side,excluded)
	if not tactical_rotation.is_empty():
		tactical_rotation_used=true
		tactical_rotation_until=clock+1.65
		diag_inc("coordinated_rotation_assignments",carrier.team)

func update_tactical_play()->void:
	if not is_instance_valid(carrier):
		tactical_call=null
		tactical_call_carrier=null
		if not tactical_wall.is_empty() and clock>=tactical_wall.expires: tactical_wall.clear()
		return
	if tactical_control_team!=carrier.team:
		if tactical_control_team>=0 and tactic_profiles[carrier.team]=="COUNTER":
			tactical_transition_until[carrier.team]=clock+2.8
			diag_inc("ai_counter_regains",carrier.team)
		tactical_control_team=carrier.team
		tactical_transition_until[1-carrier.team]=-1.0
	if not tactical_wall.is_empty() and (clock>=tactical_wall.expires or not is_instance_valid(tactical_wall.passer) or not is_instance_valid(tactical_wall.relay) or carrier.team!=tactical_wall.passer.team):
		tactical_wall.clear()
	if not tactical_enabled(carrier.team) or carrier.is_keeper:
		return
	if tactical_call_carrier!=carrier:
		tactical_call_carrier=carrier
		tactical_call=null
		tactical_call_until=0.0
	# At most one teammate raises an arm every 0.75s, and only from a
	# physically open lane; never force a player pass/claim because of it.
	if ai_tick-tactical_call_tick<45 or not pending_kick.is_empty() or held_time<0.45: return
	tactical_call_tick=ai_tick
	tactical_call=null
	var side:float=-1.0 if carrier.team==0 else 1.0
	var best:float=-INF
	for q in tactical_roster():
		if q==carrier or q==user or q.team!=carrier.team or q.is_keeper or not receive_eligible(q) or q.signal_time>0 or likely_offside(q,carrier.team): continue
		var offset:=flat(q.position-carrier.position)
		if offset.length()<5.0 or offset.length()>18.0 or offset.z*side< -3.0: continue
		var aim:=ground_pass_aim(carrier,q)
		if clearance(aim,carrier.team)<3.0 or passing_risk(carrier,aim)>0.38: continue
		var value:=TeamAI.lane_score(aim,q,carrier,tactical_roster())+offset.z*side*0.14-offset.length()*0.08
		if value>best:
			best=value
			tactical_call=q
	if is_instance_valid(tactical_call):
		tactical_call.ask_ball(tactical_call.velocity.z*side>2.2)
		tactical_call_until=clock+0.70
		diag_inc("ai_support_calls",carrier.team)

# Goal-side containment uses a real reachable future point, not a stronger
# steal or an inflated pressure radius. Hold one station to avoid chasing
# a moving waypoint forever; teammates retain ordinary marking.
var goal_side_plan:Dictionary={}

func goal_side_heading(attacker:CharacterBody3D)->Vector3:
	var progress:float=attacker.position.z*(-1.0 if attacker.team==0 else 1.0)
	var pace:=flat(attacker.velocity).length()
	var direction:=flat(attacker.velocity).normalized()
	var side:float=-1.0 if attacker.team==0 else 1.0
	var goal_direction:=flat(Vector3(0,0,side*52.5)-attacker.position).normalized()
	if progress<3.0 or progress>46.0 or pace<3.75 or direction.z*side<0.76 or direction.dot(goal_direction)<0.86 or direction.dot(attacker.facing)<0.62:
		return Vector3.ZERO
	if ball.position.y>0.48 or flat(ball.position-attacker.position).length()>1.20:
		return Vector3.ZERO
	return direction

func goal_side_candidate(p:CharacterBody3D,team:int)->bool:
	return is_instance_valid(p) and p.team==team and not manual_actor(p) and not p.is_keeper and p.stamina>0.16 and receive_eligible(p) and p.header_time<=0.0 and (ai_challenge.is_empty() or ai_challenge.actor!=p)

func choose_goal_side_cover(attacker:CharacterBody3D,defender:CharacterBody3D,point:Vector3,heading:Vector3)->Dictionary:
	var defending:int=1-attacker.team
	var lateral:=heading.cross(Vector3.UP).normalized()
	var origin:=flat(attacker.position)
	var best_score:=INF
	var cover:CharacterBody3D=null
	var destination:=Vector3.INF
	for candidate in active_roster:
		if not goal_side_candidate(candidate,defending) or candidate==defender: continue
		var relative:=flat(candidate.position)-origin
		if relative.dot(heading)<0.2 or relative.length()>18.0: continue
		for flank in [-1.0,1.0]:
			var target:Vector3=point+heading*3.4+lateral*float(flank)*3.8
			target.x=clampf(target.x,-31.0,31.0)
			target.z=clampf(target.z,-50.0,50.0)
			if target.distance_to(point)<2.8: continue
			var score:=lane_intercept_time(candidate,target)
			if score>2.25: continue
			# Prefer the cover side actually occupied by a threatening pass
			# option, without pulling more than one additional defender.
			for mate in active_roster:
				if mate.team!=attacker.team or mate==attacker or mate.is_keeper: continue
				var threat:=flat(mate.position)-origin
				if threat.dot(heading)>0.8 and threat.dot(lateral)*float(flank)>1.0 and threat.length()<18.0:
					score-=0.12
					break
			if score<best_score:
				best_score=score
				cover=candidate
				destination=target
	return {"cover":cover,"cover_point":destination}

func defensive_intercept_plan(attacker:CharacterBody3D,primary:CharacterBody3D)->Dictionary:
	var heading:=goal_side_heading(attacker)
	if heading.is_zero_approx():
		goal_side_plan.clear()
		return goal_side_plan
	var origin:=flat(attacker.position)
	var defending:int=1-attacker.team
	var pace:=flat(attacker.velocity).length()
	# Keep the selected defender at a genuine station until the ball reaches
	# it, or abandon a stale line when the runner turns away or possession changes.
	if not goal_side_plan.is_empty() and goal_side_plan.get("attacker")==attacker:
		var assigned:CharacterBody3D=goal_side_plan.get("defender")
		var station:Vector3=goal_side_plan.get("point",Vector3.INF)
		if goal_side_candidate(assigned,defending) and station.is_finite() and clock<float(goal_side_plan.get("expires",0.0)):
			var remaining:=station-origin
			var forward:=remaining.dot(heading)
			var deviation:float=(remaining-heading*forward).length()
			var assigned_ahead:float=flat(assigned.position-origin).dot(heading)
			if forward>=-0.4 and forward<14.0 and deviation<1.45 and assigned_ahead>=-0.5:
				return goal_side_plan
	goal_side_plan.clear()
	if not is_instance_valid(primary): return goal_side_plan
	var primary_relative:=flat(primary.position)-origin
	# A nearby defender already ahead can use the normal containment logic.
	if primary_relative.dot(heading)>0.65 or primary_relative.length()>7.0: return goal_side_plan
	if primary_relative.dot(heading)>-0.30 and primary_relative.length()<2.2: return goal_side_plan
	var winner:CharacterBody3D=null
	var target:=Vector3.INF
	var best_cost:=INF
	var arrival_time:=0.0
	for candidate in active_roster:
		if not goal_side_candidate(candidate,defending) or candidate==primary: continue
		var relative:=flat(candidate.position)-origin
		if relative.dot(heading)<0.70 or relative.length()>16.0: continue
		# Require a physical arrival before the projected ball. The existing
		# reaction/velocity/acceleration estimate makes this an honest race.
		for step in [0.42,0.66,0.90,1.14,1.38,1.62]:
			var t:float=step
			var point:Vector3=origin+heading*(pace*t+0.60)
			if absf(point.x)>31.0 or absf(point.z)>49.0: break
			var arrival:=lane_intercept_time(candidate,point)
			if arrival>t-0.08: continue
			var cost:=t+arrival*0.34+relative.length()*0.025
			if cost<best_cost:
				best_cost=cost
				winner=candidate
				target=point
				arrival_time=t
			break
	if not is_instance_valid(winner): return goal_side_plan
	goal_side_plan={"attacker":attacker,"defender":winner,"point":target,"expires":clock+arrival_time+0.48}
	goal_side_plan.merge(choose_goal_side_cover(attacker,winner,target,heading))
	return goal_side_plan

# A single forward commits to an actual onside gap for a short sprint.
# The old timed depth target was immediately erased by the support safety
# clamp. This restores only a viable, already onside run, without selecting
# known offside recipients or changing the release-time referee snapshot.
var event_depth_runner:CharacterBody3D
var event_depth_carrier:CharacterBody3D
var event_depth_used:=false
var event_depth_until:=0.0
var event_depth_point:=Vector3.INF

func refresh_event_depth_run()->void:
	if event_depth_carrier!=carrier or carrier==null:
		event_depth_carrier=carrier
		event_depth_runner=null
		event_depth_used=false
		event_depth_point=Vector3.INF
	if not is_instance_valid(carrier) or carrier.is_keeper or restart!="": return
	if is_instance_valid(event_depth_runner):
		if clock<event_depth_until and receive_eligible(event_depth_runner) and active_roster.has(event_depth_runner):
			return
		event_depth_runner=null
		event_depth_point=Vector3.INF
	if event_depth_used or ai_tick%6!=0 or held_time<0.28 or held_time>2.60 or not pending_kick.is_empty(): return
	var side:float=-1.0 if carrier.team==0 else 1.0
	var depth:float=carrier.position.z*side
	if depth<4.0 or depth>36.0 or carrier.facing.z*side<0.38 or clearance(carrier.position,carrier.team)<0.95: return
	var line:=maxf(ball.position.z*side,offside_line(carrier.team))
	if line-depth<3.0 or line>47.5: return
	var best:=-INF
	var winner:CharacterBody3D
	var destination:=Vector3.INF
	var run_time:=0.0
	for q in active_roster:
		if q==carrier or q==user or q.team!=carrier.team or q.is_keeper or not receive_eligible(q) or absf(q.home.z)>=12.0 or q.stamina<0.30: continue
		var gap:=line-q.position.z*side
		var travel:=flat(q.position-carrier.position).length()
		if gap<0.50 or gap>7.5 or q.position.z*side-depth<0.6 or travel<4.0 or travel>28.0 or q.velocity.z*side< -0.5: continue
		diag_inc("event_depth_run_candidates",carrier.team)
		var target:=Vector3(q.position.x,0,side*minf(49.0,line+1.25))
		if clearance(target,q.team)<2.5 or clearance(q.position.lerp(target,0.5),q.team)<1.6: continue
		# A sprint may create a new passing angle rather than requiring one
		# already open. It must begin onside and be physically reachable.
		# Existing pass selection still rejects unavailable/likely offside.
		var to_feet:=flat(q.position-ball.position).normalized()
		var arrival:=lane_intercept_time(q,target)
		if to_feet.dot(carrier.facing)<0.05 or arrival>1.30: continue
		var value:float=clearance(target,q.team)*0.55-gap*0.15+q.velocity.z*side*0.18-travel*0.06-arrival*0.25
		if value>best:
			best=value
			winner=q
			destination=target
			run_time=arrival
	if not is_instance_valid(winner): return
	event_depth_runner=winner
	event_depth_used=true
	event_depth_point=destination
	event_depth_until=clock+clampf(run_time+0.10,0.35,1.25)
	diag_inc("event_depth_run_starts",carrier.team)

var measure_team_work:=false
var team_work_us:=0
func team_step(dt:float)->void:
	if not measure_team_work:
		_team_work(dt)
		return
	var start:=Time.get_ticks_usec()
	_team_work(dt)
	team_work_us+=Time.get_ticks_usec()-start
func _team_work(dt:float)->void:
	if is_instance_valid(set_piece_runs): set_piece_runs.update_flight(ball,carrier,dt)
	ai_tick+=1
	if formation_evolution_enabled or career_match or tactic_profiles[0]!="BALANCED" or tactic_profiles[1]!="BALANCED": refresh_tactical_fitness()
	update_formation_evolution()
	ai_active_count=0
	ai_tick_lod_count=0
	if ai_previous_carrier!=carrier or ai_previous_receiver!=intended_receiver:
		loose_ground_picks.clear()
		loose_ground_pick_tick=-100
		goal_side_plan.clear()
		ai_targets.clear()
		tactical_marks.clear()
		tactical_runs.clear()
		tactical_plan_tick=-100
		tactical_help.clear()
		tactical_help_tick=-100
		tactical_screen_plan.clear()
		tactical_screen_tick=-100
		arc_press_memory.clear()
		ai_previous_carrier=carrier
		ai_previous_receiver=intended_receiver
	for athlete in active_roster:
		athlete.dribble_weight=move_toward(athlete.dribble_weight,1.0 if athlete==carrier else 0.0,dt*10.0)
	request=maxf(0,request-dt)
	if cross_request and (request<=0.0 or not is_instance_valid(carrier) or carrier==user or carrier.team!=user.team):
		request=0.0
		cross_request=false
	elif request>0.0 and is_instance_valid(carrier) and (carrier==user or carrier.team!=user.team):
		request=0.0
		through_request=false
	if held_by!=carrier:
		held_by=carrier
		held_time=0
	held_time+=dt
	update_tactical_play()
	refresh_event_depth_run()
	refresh_open_box_runs()
	var team_policy:=[tactical_policy(0),tactical_policy(1)]
	var pressers := [nearest(0),nearest(1)]
	# For a genuinely free rolling ball, choose the runner who can intercept
	# its projected path, rather than the player nearest its stale position.
	# Preserve the manual player's priority and the designated pass receiver.
	if rolling_free_ball() and not (ground_pass_active and pass_awaited):
		if ai_tick-loose_ground_pick_tick>=6 or loose_ground_picks.size()!=2:
			loose_ground_pick_tick=ai_tick
			loose_ground_picks=[loose_ground_runner(0,pressers[0]),loose_ground_runner(1,pressers[1])]
		for side_index in 2:
			var choice:CharacterBody3D=loose_ground_picks[side_index]
			if is_instance_valid(choice) and receive_eligible(choice):
				# An actual manual approach always wins at contact range.
				if not (is_instance_valid(pressers[side_index]) and manual_actor(pressers[side_index]) and flat(pressers[side_index].position-ball.position).length()<1.6):
					pressers[side_index]=choice
	else:
		loose_ground_pick_tick=-100
		loose_ground_picks.clear()
	if not (rolling_free_ball() and not (ground_pass_active and pass_awaited)) and carrier==null and intended_receiver==null and ball.position.y<0.48 and flat(ball.linear_velocity).length()>2.5:
		for side_index in range(2):
			var primary:CharacterBody3D=pressers[side_index]
			if not is_instance_valid(primary) or primary==user: continue
			var v:=flat(ball.linear_velocity)
			var speed:=v.length()
			var look:=0.75
			var travel:=GroundPass.travel(speed,look) if ground_pass_active and pass_awaited else maxf(0.0,speed*look-0.5*Football.GROUND_DRAG*look*look)
			var point:=flat(ball.position)+v.normalized()*travel
			if absf(point.x)>33.7 or absf(point.z)>52.0: continue
			var best_gap:=INF
			for candidate in active_roster:
				if candidate.team!=side_index or candidate==user or candidate.is_keeper or not receive_eligible(candidate): continue
				if flat(candidate.position-ball.position).length()>20.0: continue
				var offset:=point-flat(candidate.position)
				var gap:=offset.length()-FirstTouch.approach_distance(offset,candidate.velocity,receiving_run_speed(candidate),receiving_accel(candidate,offset),look)
				if candidate==primary: gap-=1.20
				if gap<best_gap:
					best_gap=gap
					pressers[side_index]=candidate
	# Re-evaluate the support runner at 10 Hz, not every physics tick.
	# Keep manual control and the original ball trajectory unchanged.
	if carrier==null and ground_pass_active and pass_awaited and intended_receiver==null and is_instance_valid(release_player) and release_player==user and pressers[last_pass_side]==user:
		if ai_tick-loose_pass_runner_tick>=6:
			loose_pass_runner_tick=ai_tick
			loose_pass_runner=null
			var best_arrival:=INF
			for candidate in active_roster:
				if candidate.team!=last_pass_side or candidate==user or candidate.is_keeper or not receive_eligible(candidate): continue
				if flat(candidate.position-ball.position).length()>22.0: continue
				var plan:=ground_receive_plan(candidate)
				# Do not drag a midfielder 15 metres out of position after an
				# impossible pass. A nearby support can close a small residual gap.
				if float(plan.gap)>2.5: continue
				var score:float=float(plan.time)+maxf(0.0,float(plan.gap))*0.38
				if score<best_arrival:
					best_arrival=score
					loose_pass_runner=candidate
		if is_instance_valid(loose_pass_runner): pressers[last_pass_side]=loose_pass_runner
	else:
		loose_pass_runner=null
		loose_pass_runner_tick=-100
	var backup_receiver:CharacterBody3D=null
	if carrier==null and ground_pass_active and pass_awaited and is_instance_valid(intended_receiver):
		var nearest_mate:CharacterBody3D=pressers[intended_receiver.team]
		if is_instance_valid(nearest_mate) and nearest_mate!=intended_receiver and nearest_mate!=user and receive_eligible(nearest_mate):
			var nearest_gap:=flat(nearest_mate.position-ball.position).length()
			var intended_gap:=flat(intended_receiver.position-ball.position).length()
			if nearest_gap+3.5<intended_gap and nearest_gap<9.0:
				var intended_plan:=ground_receive_plan(intended_receiver)
				var backup_plan:=ground_receive_plan(nearest_mate)
				if float(intended_plan.gap)>0.8 and float(backup_plan.gap)<=0.30:
					backup_receiver=nearest_mate
	var support: Array[CharacterBody3D]=[null,null]
	var attack_help:Array[CharacterBody3D]=[]
	if is_instance_valid(carrier) and clearance(carrier.position,carrier.team)<float(team_policy[carrier.team].get("support_radius",3.4)):
		if tactical_enabled(carrier.team) and not carrier.is_keeper:
			var attack_side:float=-1.0 if carrier.team==0 else 1.0
			var line:=maxf(ball.position.z*attack_side,offside_line(carrier.team))
			if ai_tick-tactical_help_tick>=6:
				tactical_help_tick=ai_tick
				tactical_help=TeamAI.pressure_support_plan(carrier,active_roster,user,line,attack_side,team_policy[carrier.team],tactical_help)
			for helper in tactical_help:
				if is_instance_valid(helper) and active_roster.has(helper) and receive_eligible(helper):
					attack_help.append(helper)
		else:
			tactical_help.clear()
			tactical_help_tick=-100
			# Two nearby angles of support while preserving the shape of the rest.
			var contenders:Array[CharacterBody3D]=[]
			for teammate in active_roster:
				if teammate!=carrier and teammate!=user and teammate.team==carrier.team and not teammate.is_keeper and flat(teammate.position-carrier.position).length()<17.0:
					contenders.append(teammate)
			contenders.sort_custom(func(a,b):return flat(a.position-carrier.position).length_squared()<flat(b.position-carrier.position).length_squared())
			for i in range(mini(2,contenders.size())): attack_help.append(contenders[i])
	else:
		tactical_help.clear()
		tactical_help_tick=-100
	refresh_tactical_rotation(attack_help)
	if is_instance_valid(carrier):
		var defending: int=1-carrier.team
		# The user retains full manual control, including when nearest.
		var primary:CharacterBody3D=pressers[defending]
		var defensive_policy:Dictionary=team_policy[defending]
		var defensive_side:float=-1.0 if defending==0 else 1.0
		if is_instance_valid(primary) and primary!=user and not primary.is_keeper and clearance(carrier.position,carrier.team)<7.0:
			var best_press:=TeamAI.pressing_score(primary,ball.position,defensive_side)
			for candidate in active_roster:
				if candidate.team!=defending or candidate==user or candidate.is_keeper: continue
				var value:=TeamAI.pressing_score(candidate,ball.position,defensive_side)
				if value+0.65<best_press:
					best_press=value
					pressers[defending]=candidate
		var route_plan:=defensive_intercept_plan(carrier,pressers[defending])
		if not route_plan.is_empty():
			pressers[defending]=route_plan.defender
		var best_gap:=INF
		for candidate in active_roster:
			if candidate.team==defending and candidate!=pressers[defending] and candidate!=user and not candidate.is_keeper:
				var gap:=flat(candidate.position-ball.position).length()
				if gap<best_gap:
					best_gap=gap
					support[defending]=candidate
		if not route_plan.is_empty() and goal_side_candidate(route_plan.get("cover"),defending):
			support[defending]=route_plan.cover
			tactical_screen_plan.clear()
		elif tactical_enabled(defending):
			if ai_tick-tactical_screen_tick>=6 or tactical_screen_plan.get("actor")==pressers[defending]:
				tactical_screen_tick=ai_tick
				var manuals:Dictionary={}
				for actor in active_roster:
					if manual_actor(actor): manuals[actor]=true
				tactical_screen_plan=RotationAI.screen(carrier,active_roster,pressers[defending],manuals,defensive_policy,tactical_screen_plan)
			var cover:CharacterBody3D=tactical_screen_plan.get("actor")
			if is_instance_valid(cover) and goal_side_candidate(cover,defending) and cover!=pressers[defending]:
				support[defending]=cover
			else: tactical_screen_plan.clear()
		else: tactical_screen_plan.clear()
		if ai_tick-tactical_plan_tick>=6 or tactical_presser!=pressers[defending] or tactical_screen!=support[defending]:
			tactical_plan_tick=ai_tick
			tactical_presser=pressers[defending]
			tactical_screen=support[defending]
			tactical_marks=TeamAI.mark_assignments(active_roster,defending,carrier,user,tactical_presser,tactical_screen,ball.position,defensive_policy,tactical_marks if tactical_enabled(defending) else {})
			tactical_runs.clear()
	else:
		goal_side_plan.clear()
		tactical_screen_plan.clear()
		tactical_marks.clear()
		tactical_runs.clear()
	for slot in range(players.size()):
		var p:CharacterBody3D=players[slot]
		if manual_actor(p) or p.discipline_dismissed:
			continue
		ai_active_count+=1
		var side := -1.0 if p.team==0 else 1.0
		if p.is_keeper:
			keeper_step(p,side,dt)
			continue
		var box_target:Vector3=set_piece_runs.run_target(p) if is_instance_valid(set_piece_runs) else Vector3.INF
		if box_target.is_finite():
			var box_move:=flat(box_target-p.position)
			if can_request_header(p) and set_piece_runs.should_jump(p,ball):
				p.begin_header(set_piece_runs.header_direction(p),ball.position,ball.linear_velocity)
			p.drive((box_move*1.6).limit_length(),box_move.length()>2.4 and p.stamina>0.28,dt)
			if resolve_header(p): set_piece_runs.finish_flight()
			continue
		var b := ball.position
		var policy:Dictionary=team_policy[p.team]
		var target := Vector3.ZERO
		var wing := signf(p.home.x)
		var deep := absf(p.home.z)>=30
		var press: bool = p==pressers[p.team] and not (carrier==null and is_instance_valid(intended_receiver) and receive_window>0 and intended_receiver.team==p.team and intended_receiver!=p and p!=backup_receiver)
		if carrier==null and (p==intended_receiver or press) and try_ai_volley(p):
			if restart!="": return
			continue
		var cache_id:int=slot
		var far:bool=p!=carrier and p!=intended_receiver and not press and p!=support[p.team] and not attack_help.has(p) and not tactical_rotation.has(p) and flat(p.position-b).length_squared()>32.0*32.0 and flat(p.position-user.position).length_squared()>30.0*30.0
		if far and ai_targets.has(cache_id) and ai_tick%3!=cache_id%3:
			target=ai_targets[cache_id]
			var cached_move:=flat(target-p.position)
			ai_tick_lod_count+=1
			p.drive((cached_move*1.6).limit_length(),cached_move.length()>12.0 and p.stamina>0.55,dt)
			continue
		if carrier==p:
			target=dribble_lane(p,side)
			var danger := clearance(p.position,p.team)<2.9
			var open_lane:float=clearance(target,p.team)
			if cooldown<=0 and held_time>0.18 and pending_kick.is_empty():
				var in_box:=p.position.z*side>33.8 and absf(p.position.x)<24.0
				var goal_direction:=flat(Vector3(0,0,side*52.5)-p.position).normalized()
				# An open central shooting lane or a defender closing the escape lane
				# warrants a strike from distance; otherwise carry toward the box.
				var shot_depth:float=p.position.z*side
				var keeper:=team_keeper(1-p.team)
				var shot_aim:=Vector3(-2.2 if not is_instance_valid(keeper) or keeper.position.x>=0 else 2.2,0,side*52.5)
				var goal_open:bool=shot_depth>25.5 and absf(p.position.x)<15.0 and clear_shot_lane(p,shot_aim)
				var long_shot_rest:float=clock-last_long_shot[p.team]
				var edge_range:float=Balance.LONG_SHOT_MIN_DEPTH
				var forward_space:float=clearance(p.position+goal_direction*5.0,p.team)
				var should_carry:bool=shot_depth<Balance.CARRY_TO_DEPTH and forward_space>2.6 and (not danger or (shot_depth>edge_range and can_escape_rear_pressure(p,target,side)))
				var open_edge_shot:bool=not should_carry and shot_depth>edge_range and absf(p.position.x)<15 and held_time>0.68 and p.facing.dot(goal_direction)>0.60 and long_shot_rest>10.0 and ((danger and open_lane<3.5) or (goal_open and held_time>0.86) or held_time>2.2)
				if try_requested_cross(p):
					pass
				elif not in_box and try_requested_pass(p):
					pass
				elif try_open_play_cutback(p,side):
					pass
				elif try_wide_delivery(p,side):
					pass
				elif in_box and (clearance(p.position,p.team)>0.90 or shot_depth>40.0):
					schedule_ai_shot(p,shot_aim)
				elif open_edge_shot and goal_open and shot_depth>Balance.LONG_SHOT_MIN_DEPTH and clearance(p.position,p.team)>1.0:
					schedule_ai_shot(p,shot_aim,"long_shot")
				elif in_box and try_requested_pass(p):
					pass
				elif try_emergency_clearance(p,side):
					pass
				elif try_wall_return(p,side):
					pass
				elif try_identity_outlet(p,side):
					pass
				elif try_contextual_outlet(p,side,policy):
					pass
				elif try_wide_outlet(p,side):
					pass
				elif try_progressive_pass(p,side):
					pass
				elif try_ai_aerial_pass(p,side):
					pass
				elif open_edge_shot and (clearance(p.position,p.team)>0.95 or shot_depth>40.0):
					schedule_ai_shot(p,shot_aim,"long_shot")
				elif absf(p.home.z)>=27.0 and shot_depth<Balance.CLEAR_OWN_DEPTH and absf(p.position.x)>Balance.CLEAR_MIN_X and clearance(p.position,p.team)<Balance.CLEAR_PRESSURE and try_touchline_clearance(p,side):
					pass
				elif (danger and held_time>1.30 and open_lane<2.2) or (flat(p.velocity).length()<0.85 and held_time>1.0) or (held_time>3.7*attack_tempo[p.team]*float(policy.tempo) and p.position.z*side<26 and not open_advancing_carry(p,target,side)) or (request>0 and not cross_request and p.team==0):
					distribute(p,side)
					if carrier==p and pending_kick.is_empty(): try_touchline_clearance(p,side)
		elif carrier==null and p==intended_receiver and receive_window>0:
			target=intended_receive_target(p)
			if locked_route_available(p): target=route_receive_target
			prepare_arriving_receiver(p)
		elif carrier!=null and carrier.team==p.team:
			# Retain width and staggered supporting lines instead of collapsing all players onto the ball.
			var role_depth:=absf(p.home.z)
			var wide_role:bool=absf(p.home.x)>=Balance.WIDE_ROLE_X
			var advance:=17.0 if role_depth<10.0 else (9.0 if role_depth<27.0 else -12.0)
			if wide_role and role_depth>=27.0 and signf(b.x)==wing and b.z*side> -4.0:
				advance=2.0
			elif wide_role and role_depth>=27.0 and b.z*side< -8.0 and absf(b.x)<18.0:
				# Near fullback offers a real lateral safety outlet; far side
				# and central defenders retain depth for a counterattack.
				if signf(b.x)==wing or absf(b.x)<4.0:
					advance=-3.5
			if role_depth>=27.0 and (not wide_role or signf(b.x)!=wing):
				advance-=float(policy.get("rest_defence",0.0))
			if counter_active(p.team) and role_depth<27.0:
				advance+=3.0 if role_depth<10.0 else 1.8
			if role_depth<27.0:
				advance+=float(policy.get("advance_run",0.0))*(1.0 if role_depth<12.0 else 0.55)
			if formation_evolution_enabled:
				advance+=TacticalEvolution.attack_delta(p.home,b,side,str(policy.get("formation_phase",TacticalEvolution.BASE)))
			var progress:float=clampf(b.z*side+advance,-43.0,46.0)
			if role_depth<27:
				var limit:=maxf(b.z*side,offside_line(p.team))
				var timed_run:bool=role_depth<12.0 and b.z*side>5.0 and held_time<Balance.OFFSIDE_RUN_WINDOW and carrier.facing.z*side>0.25
				progress=minf(progress,limit+(Balance.OFFSIDE_RUN_MARGIN if timed_run else Balance.OFFSIDE_RECOVER_MARGIN))
			var target_x:float=p.home.x*0.92*attack_width[p.team]*float(policy.width)+b.x*0.16
			if wide_role:
				var width:=minf(32.6,lerpf(Balance.WING_MIN_X,Balance.WING_MAX_X,smoothstep(0.0,30.0,b.z*side))+float(policy.get("wing_spread",0.0)))
				target_x=wing*(width if role_depth<27.0 else (Balance.FLANK_BACK_X if signf(b.x)==wing else 25.0))
				if signf(b.x)==wing and absf(b.x)>25.0 and b.z*side>14.0 and b.z*side<34.0:
					if role_depth<27.0 and absf(b.x)<29.0:
						target_x=wing*32.0
					elif role_depth>=27.0:
						# Stagger behind the winger for a return pass.
						progress=b.z*side-6.0
						target_x=wing*27.0
			target=Vector3(target_x,0,side*progress)
			var alternate:=target+Vector3(-wing*4,0,-side*3)
			if not wide_role and clearance(alternate,p.team)>clearance(target,p.team)+1.5:
				target=alternate
			if attack_help.has(p) and tactical_help.has(p):
				target=Vector3(tactical_help[p])
				var legal_depth:=maxf(b.z*side,offside_line(p.team))-0.55
				target.z=side*minf(target.z*side,maxf(-0.55,legal_depth))
			elif attack_help.has(p):
				var helper_index:int=attack_help.find(p)
				var side_sign:float=-1.0 if helper_index==0 else 1.0
				if absf(b.x)>24.0: side_sign=-signf(b.x)
				target=b+Vector3(side_sign*(6.2 if helper_index==0 else 9.0),0,-side*(3.6 if helper_index==0 else 6.5))
				# A pressured winger needs a box runner as well as a return pass.
				if helper_index==1 and absf(b.x)>24.0 and b.z*side>24.0 and role_depth<27.0:
					var legal_depth:=maxf(b.z*side,offside_line(p.team))-1.1
					target=Vector3(signf(b.x)*12.0,0,side*minf(43.0,legal_depth))
			if (tactic_profiles[p.team]=="SHORT_PASS" or float(policy.get("protect",0.0))>0.35 or float(policy.get("support_radius",3.4))>4.0) and role_depth<27.0 and not wide_role and not attack_help.has(p):
				# Short-pass teams stay connected in small triangles without
				# removing the existing wide or safety outlets.
				var connected:=flat(target-b)
				if connected.length()>13.0: target-=connected.normalized()*minf(2.4+float(policy.get("connect",0.0)),connected.length()-13.0)
			if not tactical_help.has(p) or not attack_help.has(p): target+=support_space(p)
			# Only refine contested lanes, preserving the existing wide
			# overloads and safety outlets. Cache computations at 10 Hz.
			if not attack_help.has(p) and role_depth<27.0:
				var legal_line:=maxf(b.z*side,offside_line(p.team))
				if not tactical_runs.has(p):
					var adjusted:=target
					if clearance(target,p.team)<3.6 or target.z*side>legal_line:
						adjusted=TeamAI.support_target(target,p,carrier,active_roster,legal_line,side)
					tactical_runs[p]=adjusted-target
				target+=Vector3(tactical_runs[p])
				# Clamp each fresh target independently of the cached offset.
				if p==event_depth_runner and event_depth_point.is_finite() and clock<event_depth_until and not active_wall_runner(p):
					target=event_depth_point
					diag_inc("event_depth_run_frames",p.team)
					var actual_gap:=legal_line-p.position.z*side
					if absf(actual_gap)<=2.0: diag_inc("event_depth_run_near_frames",p.team)
					if actual_gap< -0.05: diag_inc("event_depth_run_beyond_frames",p.team)
				elif target.z*side>maxf(0.0,legal_line)-0.35:
					target.z=side*(maxf(0.0,legal_line)-0.35)
			# Keep support/one-two/real offside runs authoritative. Box targets
			# re-check the live defensive line between cached assignments.
			if open_box_runs.has(p) and not attack_help.has(p) and p!=event_depth_runner and not active_wall_runner(p):
				target=Vector3(open_box_runs[p])
				target.z=side*minf(target.z*side,maxf(ball.position.z*side,offside_line(p.team))-0.65)
			if tactical_rotation.has(p) and not attack_help.has(p) and not open_box_runs.has(p) and p!=event_depth_runner and not active_wall_runner(p):
				target=Vector3(tactical_rotation[p])
				target.z=side*minf(target.z*side,maxf(ball.position.z*side,offside_line(p.team))-0.60)
		elif press:
			target=receive_target(p)
			if bool(last_pass_intent.get("target_lock",false)):
				var contest:=aerial_contest_target(p)
				if contest.is_finite(): target=contest
			if not goal_side_plan.is_empty() and goal_side_plan.get("defender")==p and goal_side_plan.get("attacker")==carrier:
				target=goal_side_plan.point
				# Reach the chosen goal-side station before shifting to the ball.
				# An early moving target now triggers the real turn/brake plant,
				# wasting the intercept window; take the final short approach
				# only when the runner and defender are physically close.
				if flat(ball.position-target).length()<1.55 and flat(p.position-ball.position).length()<1.35:
					target=flat(ball.position)
			elif is_instance_valid(carrier) and carrier.team!=p.team:
				# Contain a running ball carrier goal-side; close the real ball
				# when the touch becomes exposed instead of sprinting into a back.
				var ball_gap:=flat(ball.position-carrier.position).length()
				var carrier_speed:=flat(carrier.velocity).length()
				var own_goal:=Vector3(0,0,-side*52.5)
				var cover_direction:=flat(own_goal-carrier.position).normalized()
				if carrier_speed>2.5 and ball_gap<0.92:
					# Pressing sides close harder near the opposing build-up,
					# while slower blocks keep the established containment.
					var approach:=0.95 if tactic_profiles[p.team]=="PRESS" and b.z*side>0.0 and p.stamina>0.48 else 1.30
					if policy.has("press_drive"):
						var trigger:=TeamAI.pressure_trigger(carrier.facing.z*side,ball_gap,carrier_speed,b.z*side)
						var press_drive:float=float(policy.press_drive) if trigger and p.stamina>float(policy.press_min_stamina) else 0.0
						approach=clampf(1.30-press_drive*0.40+float(policy.protect)*0.18+maxf(0.0,0.42-float(policy.fitness))*0.6,0.92,1.58)
					target=flat(carrier.position)+cover_direction*approach
				# Existing reachable goal-side station remains authoritative.
				# Career AI without that station can curve around a shoulder
				# or screen an attainable pass lane instead of rear pursuit.
				if career_match and goal_side_plan.is_empty():
					var curved:=arc_press_route(p,carrier)
					if not curved.is_empty(): target=curved.point
				# A close, clearly exposed side of the ball is a real legal
				# duel opportunity. The existing goal-side assignment above
				# remains authoritative; the normal physical tackle forecast
				# is still required to launch a challenge.
				if goal_side_plan.is_empty() and not manual_actor(p) and p.tackle_cooldown<=0.0 and p.stamina>0.25 and (ai_challenge.is_empty() or ai_challenge.actor!=p):
					var duel_station:=CompetitiveDuel.station(p.position,carrier.position,carrier.velocity,carrier.facing,ball.position,ball.linear_velocity)
					if duel_station.is_finite() and lane_intercept_time(p,duel_station)<=0.55:
						target=duel_station
						diag_inc("competitive_side_route_frames",p.team)
		elif p==support[p.team]:
			# Second defender screens the forward lane rather than piling onto the ball.
			target=b+Vector3(clampf(p.home.x-b.x,-4.5,4.5),0,-side*float(policy.screen))
			if not goal_side_plan.is_empty() and goal_side_plan.get("cover")==p and goal_side_plan.get("attacker")==carrier:
				target=goal_side_plan.cover_point
			elif tactical_screen_plan.get("actor")==p and Vector3(tactical_screen_plan.get("point",Vector3.INF)).is_finite():
				target=tactical_screen_plan.point
		else:
			target=TeamAI.defensive_anchor(p,b,side,policy)
			var mark:CharacterBody3D=tactical_marks.get(p)
			if is_instance_valid(mark) and mark!=carrier and flat(mark.position-target).length()<10.0:
				var predicted:=flat(mark.position+mark.velocity*0.18)
				target=target.lerp(predicted-Vector3(0,0,side*2.15),float(policy.mark))
		if active_wall_runner(p):
			var relay:CharacterBody3D=tactical_wall.relay
			var line:=maxf(ball.position.z*side,offside_line(p.team))
			# At 10Hz retain a coordinated lane rather than ping-ponging
			# from one offset to another each physics tick.
			var committed:Vector3=tactical_wall.get("run_target",Vector3.INF)
			# Hold the station selected at the real pass release. Replan
			# only if a defender closes it or the legal line recedes, never
			# drag the standing target forward with every runner movement.
			if not committed.is_finite() or (ai_tick-int(tactical_wall.get("run_tick",-100))>=12 and (committed.z*side>line-0.35 or (clearance(committed,p.team)<1.6 and flat(p.position-committed).length()>1.5))):
				tactical_wall["run_target"]=TeamAI.wall_run_target(p,relay,tactical_roster(),line,side)
				tactical_wall["run_tick"]=ai_tick
			target=Vector3(tactical_wall.run_target)
			target.z=side*minf(target.z*side,maxf(0.0,line)-0.45)
		target.x=clampf(target.x,-33,33)
		target.z=clampf(target.z,-51,51)
		ai_targets[cache_id]=target
		var move:=flat(target-p.position)
		var supporting_attack:bool=is_instance_valid(carrier) and carrier.team==p.team and move.z*side>4.0
		var sprinting:bool=(move.length()>9.5 and p.stamina>0.48) or (press and carrier!=p and p.stamina>0.20) or p==intended_receiver or (supporting_attack and p.stamina>0.45)
		# A side protecting a lead does not burn a sprint on every routine
		# supporting adjustment; a chasing side makes committed forward runs.
		if supporting_attack and p!=intended_receiver and not press and absf(p.home.z)<27.0 and policy.has("protect") and float(policy.protect)>0.45 and not active_wall_runner(p):
			sprinting=move.length()>13.0 and p.stamina>0.55
		if supporting_attack and p!=intended_receiver and absf(p.home.z)<27.0 and float(policy.get("chase",0.0))>0.45 and p.stamina>0.35:
			sprinting=true
		if press and is_instance_valid(carrier) and carrier.team!=p.team and policy.has("press_min_stamina") and goal_side_plan.is_empty() and b.z*side> -25.0:
			var exposed:=TeamAI.pressure_trigger(carrier.facing.z*side,flat(ball.position-carrier.position).length(),flat(carrier.velocity).length(),b.z*side)
			if not exposed and (float(policy.fitness)<0.48 or float(policy.protect)>0.45) and move.length()<9.5:
				sprinting=p.stamina>float(policy.press_min_stamina) and float(policy.press_drive)>0.60
		if active_wall_runner(p) and p.stamina>0.35:
			sprinting=move.length()>1.4
		if tactical_rotation.has(p) and supporting_attack and move.length()>4.0 and p.stamina>0.40:
			sprinting=true
		if not goal_side_plan.is_empty() and goal_side_plan.get("cover")==p and move.length()>3.0 and p.stamina>0.35:
			sprinting=true
		if carrier==p:
			sprinting=(clearance(p.position,p.team)>1.65 or clearance(target,p.team)>2.8) and p.stamina>0.18
		if carrier==null and (p==intended_receiver or press) and (p.header_time>0.0 or can_request_header(p)) and ball.linear_velocity.y<0.0 and ball.position.y>1.55:
			var meeting:=ai_header_meeting(p)
			if meeting.is_finite():
				if p.header_time<=0.0:
					var head_direction:=flat(Vector3(0,0,side*52.5)-meeting).normalized() if meeting.z*side>25.0 and absf(meeting.x)<19.0 else Vector3(0,0,side)
					p.begin_header(head_direction,ball.position,ball.linear_velocity)
				target=meeting
				move=flat(target-p.position)
		var drive_input:Vector3=(move*1.6).limit_length()
		if not goal_side_plan.is_empty() and goal_side_plan.get("defender")==p:
			var gap:=move.length()
			var max_speed:=receiving_run_speed(p)
			var stopping_speed:=sqrt(2.0*receiving_accel(p,move)*maxf(0.0,gap-0.06))*0.78
			drive_input=move.normalized()*clampf(stopping_speed/max_speed,0.0,1.0)
		if carrier==null and p==intended_receiver and target==route_receive_target and route_receive_remaining>0.08:
			var max_speed:=receiving_run_speed(p)
			drive_input=(move/maxf(0.12,route_receive_remaining)/max_speed).limit_length()
			sprinting=true
		if not ai_challenge.is_empty() and ai_challenge.actor==p and not bool(ai_challenge.slide):
			drive_input=Vector3(ai_challenge.direction)*0.58
			sprinting=false
		p.drive(drive_input,sprinting,dt)
		resolve_header(p)
		if restart!="": return

var referee: CharacterBody3D
var flagged := []
var restart := ""
var piece_style:="PLASE"
var piece_contact:=Vector2.ZERO
var piece_power:=0.62
var piece_yaw:=0.0
var piece_pitch:=0.0
var piece_engaged:=false
var piece_fire:=false
var piece_idle:=0.0
var ai_piece_cache:Dictionary={}
var ai_piece_cache_age:=0.0
var restart_anchors:Dictionary={}
# Adapt only after a real corner delivery is returned over the same
# goal-line flank by a defending touch, including a direct cross clearance.
# No event quota, suppressed restart or reroll.
var corner_retry:=false
var corner_short_receiver:CharacterBody3D
var last_ai_corner_clock:=-100.0
var last_ai_corner_team:=-1
var last_ai_corner_flank:=0.0
var last_ai_corner_mode:=""

func short_corner_position(team:int)->Vector3:
	var side:float=-1.0 if team==0 else 1.0
	return Vector3(signf(spot.x)*30.5,0,side*45.3)

func short_corner_option()->Dictionary:
	if not corner_retry or not is_instance_valid(corner_short_receiver) or not active_roster.has(corner_short_receiver): return {}
	var target:=flat(corner_short_receiver.position)
	var distance:=target.distance_to(flat(spot))
	# Pass only to the actual prepared teammate, if the ordinary passing
	# lane and control space are available now, not their formation anchor.
	if distance<3.0 or distance>12.0 or clearance(target,taker.team)<1.65 or passing_risk(taker,target)>0.60: return {}
	return {"aim":target,"power":ground_speed_to(target,taker.skill("pass")),"lift":0.12,"spin":0.0,"kind":"pass","mode":"short_corner","receiver":corner_short_receiver,"ground":true}

func previous_corner_blocked(team:int,flank:float)->bool:
	# Called only for a genuine goal-line exit with defender last touch.
	# A cleared cross need not lead to a registered shot before it repeats.
	return last_ai_corner_team==team and last_ai_corner_flank==flank and last_ai_corner_mode!="short_corner" and clock-last_ai_corner_clock<=5.5


var wait_time := 0.0
var taker: CharacterBody3D
var spot := Vector3.ZERO
var half := false

func snapshot(p: CharacterBody3D) -> void:
	flagged.clear()
	if restart in ["Taç","Korner","Aut"]:
		return
	var direction := -1 if p.team==0 else 1
	var defenders := []
	for q in active_roster:
		if q.team!=p.team:
			defenders.append(q.position.z*direction)
	defenders.sort()
	var limit := maxf(0,maxf(defenders[-2] if defenders.size()>=2 else 52.5,ball.position.z*direction))
	for q in active_roster:
		if q.team==p.team and q!=p and q.position.z*direction>limit+0.05:
			flagged.append(q)
	if not flagged.is_empty():
		diag_inc("offside_flagged_kicks",p.team)
		diag_inc("offside_flagged_players",p.team,flagged.size())

# Short goal presentation is confined to the existing kickoff stoppage.
# Physical player positions, score, RNG, restart wait and saved career state
# are not changed. Participants are captured before the kickoff arrangement.
var goal_reaction_members:Array[CharacterBody3D]=[]
var miss_reaction:CharacterBody3D
var goal_reaction_remaining:=0.0
var goal_camera_from:=Transform3D.IDENTITY
var goal_camera_target:=Transform3D.IDENTITY
var goal_camera_fov:=57.0
var goal_camera_active:=false
var goal_reaction_count:=0

func collect_goal_reaction(attack:int,goal_point:Vector3)->Array[Dictionary]:
	var members:Array[Dictionary]=[]
	# A shot actor is only credited to this celebration when the goal and
	# last real touch agree; an own goal gets an uncredited team response.
	var scorer:CharacterBody3D
	if last_touch==attack:
		if not active_shot.is_empty() and is_instance_valid(shot_actor) and shot_actor.team==attack and active_roster.has(shot_actor):
			scorer=shot_actor
		elif is_instance_valid(release_player) and release_player.team==attack and active_roster.has(release_player):
			scorer=release_player
	var leader:CharacterBody3D=scorer
	if not is_instance_valid(leader) or leader.is_keeper:
		leader=null
		var nearest_gap:=INF
		for athlete in active_roster:
			if athlete.team!=attack or athlete.is_keeper: continue
			var gap:=flat(athlete.position-goal_point).length_squared()
			if gap<nearest_gap:
				nearest_gap=gap
				leader=athlete
	if not is_instance_valid(leader): return members
	var direction:=flat(leader.velocity).normalized()
	if direction.is_zero_approx(): direction=flat(leader.facing)
	var projected:=leader.position+direction*0.85
	var can_slide:=leader==scorer and flat(leader.velocity).length()>=3.2 and absf(projected.x)<HALF_X-0.7 and absf(projected.z)<HALF_Z-0.7
	var late:=MatchDuration.reference_clock(regulation_clock(),match_duration_seconds)>=200.0
	var style:=Player.MotionDetail.celebration_style(can_slide,leader==scorer,late,int(score[attack])-int(score[1-attack])+1)
	members.append({"player":leader,"origin":leader.position,"heading":direction,"style":style,"slide":0.85 if style=="knee_slide" else 0.0})
	var nearby:Array[CharacterBody3D]=[]
	for athlete in active_roster:
		if athlete==leader or athlete.team!=attack or athlete.is_keeper: continue
		if flat(athlete.position-leader.position).length_squared()<=64.0: nearby.append(athlete)
	nearby.sort_custom(func(a,b): return a.position.distance_squared_to(leader.position)<b.position.distance_squared_to(leader.position))
	# A paired celebration only when a real nearby teammate is in reach.
	# Never teleport a remote teammate or alter restart body positions.
	var paired:=false
	if style=="arms_wide" and not nearby.is_empty():
		var gap:=flat(nearby[0].position-leader.position).length()
		if gap>=0.75 and gap<=1.65:
			var toward:=flat(nearby[0].position-leader.position).normalized()
			members[0].style="team_embrace"
			members[0].heading=toward
			members[0].slide=clampf((gap-0.72)*0.5,0,0.46)
			paired=true
	for i in mini(2,nearby.size()):
		var mate:=nearby[i]
		var toward:=flat(leader.position-mate.position)
		members.append({"player":mate,"origin":mate.position,"heading":toward.normalized(),"style":"team_embrace" if paired and i==0 else "team_response","slide":clampf((toward.length()-0.72)*0.5,0,0.46) if paired and i==0 else clampf(toward.length()-1.0,0,0.55)})
	return members

func begin_goal_reaction(members:Array[Dictionary],attack:int,prior_camera:Transform3D,prior_fov:float,visible_leader:bool)->void:
	if members.is_empty():
		sounds.goal_reaction(score[attack]-score[1-attack],MatchDuration.reference_clock(clock,match_duration_seconds)>=200.0)
		return
	for entry in members:
		var athlete:CharacterBody3D=entry.player
		if is_instance_valid(athlete) and athlete.begin_celebration(entry.style,entry.origin,entry.heading,entry.slide):
			goal_reaction_members.append(athlete)
	if goal_reaction_members.is_empty(): return
	goal_reaction_remaining=Player.CELEBRATION_DURATION
	goal_reaction_count+=1
	goal_camera_from=prior_camera
	goal_camera_target=prior_camera
	goal_camera_fov=prior_fov
	goal_camera_active=visible_leader and (prior_camera.origin-Vector3(members[0].origin)).length()>3.0
	if goal_camera_active:
		# No new camera or replay cut. A visible scorer earns a small eased
		# focus correction from the last gameplay camera, then blend to the
		# ordinary kickoff view. Offscreen goals keep the normal kickoff view.
		var leader_at:=Vector3(members[0].origin)
		# Credited scorer remains the focus; real nearby teammates offset
		# the shot just enough to keep an embrace in the same composition.
		var group:=Vector3.ZERO
		var near_count:=0
		for entry in members:
			if entry==members[0]: continue
			var separation:=flat(Vector3(entry.origin)-leader_at)
			if separation.length()<=4.5:
				group+=separation
				near_count+=1
		if near_count>0: group=(group/float(near_count)).limit_length(1.2)*0.35
		var aim:=leader_at+group+Vector3.UP*1.0
		goal_camera_target=prior_camera.interpolate_with(prior_camera.looking_at(aim,Vector3.UP),0.24)
		# Near the scorer, push in along the existing line of sight instead
		# of cutting to a new camera. Stay within playable pitch margins.
		var gap:=prior_camera.origin.distance_to(aim)
		if gap<13.0:
			var wanted:=aim+(prior_camera.origin-aim).normalized()*maxf(4.8,gap-3.8)
			wanted.x=clampf(wanted.x,-HALF_X+0.5,HALF_X-0.5)
			wanted.z=clampf(wanted.z,-HALF_Z+0.5,HALF_Z-0.5)
			wanted.y=maxf(1.75,wanted.y)
			if wanted.distance_squared_to(aim)>9.0:
				goal_camera_target=Transform3D(prior_camera.basis,wanted).looking_at(aim,Vector3.UP)
	var margin:int=score[attack]-score[1-attack]
	var late:bool=MatchDuration.reference_clock(clock,match_duration_seconds)>=200.0
	sounds.goal_reaction(margin,late)
	# The user marker belongs to the collision body, not the skinned rig.
	# Hide only during the user's visual reaction; restore it on every exit.
	if goal_reaction_members.has(user) and is_instance_valid(player_marker): player_marker.hide()

func clear_goal_reaction(stop_swell:bool=false)->void:
	if is_instance_valid(miss_reaction): miss_reaction.cancel_celebration()
	miss_reaction=null
	for athlete in goal_reaction_members:
		if is_instance_valid(athlete): athlete.cancel_celebration()
	if goal_reaction_members.has(user) and is_instance_valid(player_marker): player_marker.show()
	goal_reaction_members.clear()
	goal_reaction_remaining=0.0
	goal_camera_active=false
	if stop_swell: sounds.cancel_goal_swell()

func advance_goal_reaction(delta:float)->void:
	if goal_reaction_members.is_empty(): return
	if restart!="Santra" or not ball.freeze or finished:
		clear_goal_reaction(true)
		return
	goal_reaction_remaining=maxf(0.0,goal_reaction_remaining-delta)
	for athlete in goal_reaction_members:
		if is_instance_valid(athlete): athlete.celebration_step(delta)
	if goal_reaction_remaining<=0.0: clear_goal_reaction()

func frame_goal_reaction()->void:
	if not goal_camera_active or goal_reaction_remaining<=0.0: return
	var progress:=1.0-goal_reaction_remaining/Player.CELEBRATION_DURATION
	var hold_view:=goal_camera_from.interpolate_with(goal_camera_target,smoothstep(0.0,0.30,progress))
	var blend:=smoothstep(0.46,1.0,progress)
	camera.global_transform=hold_view.interpolate_with(camera.global_transform,blend)
	StadiumCameraClearance.constrain_blended(camera)
	var focus:=smoothstep(0.0,0.30,progress)*(1.0-blend)
	camera.fov=lerpf(goal_camera_fov,camera.fov,blend)-minf(4.0,goal_camera_fov*0.065)*focus

func stop_play(kind:String, team:int, location:Vector3, adapt_corner:bool=false) -> void:
	skip_replay()
	if is_instance_valid(match_replay): match_replay.clear_history()
	cancel_kick_windup()
	camera_recovery_remaining=0.0
	camera.v_offset=0.0
	clear_goal_reaction(true)
	if diagnostics_enabled and boundary_trace!=null:
		boundary_trace.finish(clock,"unresolved",ball.position,ball.linear_velocity,last_touch,"restart: "+kind)
	# Goal/goal-line/keeper events are classified at their authoritative hooks.
	# Any remaining shot at a whistle is interrupted, not falsely counted as a miss.
	if not active_shot.is_empty():
		finish_shot_contact("interrupted")
	analysis_restart(kind)
	sounds.set_stoppage(true)
	if kind in ["Ofsayt","Serbest vuruş","Santra","Penaltı"]: sounds.play("whistle")
	if career_match:
		close_touch()
	restart=kind
	referee_event({"event":"restart","clock":clock,"kind":kind,"team":team,"position":BoundaryTrace.v3(location)})
	wait_time=1.35
	flagged.clear()
	spot=Vector3(location.x,0.12,location.z)
	reset_ball(spot)
	ball.freeze=true
	var best:=INF
	for p in active_roster:
		if kind=="Santra":
			p.position=p.home
		if p.team==team and p.is_keeper==(kind=="Aut"):
			var d:=p.position.distance_to(spot)
			if d<best:
				best=d
				taker=p
	if kind=="Penaltı" and team==0 and not user.is_keeper and on_field:
		taker=user
	corner_retry=kind=="Korner" and adapt_corner
	corner_short_receiver=null
	if corner_retry:
		var short_target:=short_corner_position(team)
		var near:=INF
		for mate in active_roster:
			if mate.team!=team or mate==taker or mate==user or mate.is_keeper: continue
			var distance:=flat(mate.position-short_target).length_squared()
			if distance<near:
				near=distance
				corner_short_receiver=mate
	if kind!="Korner":
		last_ai_corner_team=-1
	arrange_restart(kind,team)
	restart_anchors.clear()
	for p in active_roster: restart_anchors[p]=flat(p.position)
	reset_set_piece()
	if is_instance_valid(set_piece_runs): set_piece_runs.prepare(active_roster,user,taker,team,spot,kind)
	if set_piece_active():
		wait_time=maxf(wait_time,2.35 if taker!=user else 1.35)
	for p in active_roster:
		p.velocity=Vector3.ZERO
		p.clear_tackle()
	controls.clear_input()
	controls.status=kind+" • "+("Mavi" if team==0 else "Kırmızı")
	notice=controls.status
	notice_time=1.5

func set_piece_active() -> bool:
	return restart in ["Korner","Serbest vuruş","Ofsayt"] and is_instance_valid(taker) and is_instance_valid(user) and taker.team==user.team and on_field

func reset_set_piece() -> void:
	ai_piece_cache={}
	ai_piece_cache_age=0.0
	piece_style="ORTA" if restart=="Korner" else "PLASE"
	piece_contact=Vector2.ZERO
	piece_power=0.62
	piece_yaw=0.0
	piece_pitch=0.0
	piece_engaged=false
	piece_fire=false
	piece_idle=0.0
	if is_instance_valid(set_piece_guide): set_piece_guide.clear_path()

func engage_piece() -> bool:
	if not set_piece_active() or piece_fire:
		return false
	piece_engaged=true
	piece_idle=18.0
	return true

func set_piece_style(style:String) -> void:
	if style in ["YERDEN","PLASE","GÜÇLÜ","ORTA"] and engage_piece():
		piece_style=style

func set_piece_contact(contact:Vector2) -> void:
	if engage_piece():
		piece_contact=contact.limit_length(1.0)

func set_piece_aim(delta:Vector2) -> void:
	if engage_piece():
		piece_yaw=clampf(piece_yaw-delta.x*0.005,-1.40,1.40)
		piece_pitch=clampf(piece_pitch-delta.y*0.004,-0.40,0.55)

func set_piece_power(power:float) -> void:
	if engage_piece():
		piece_power=clampf(power,0.20,1.0)

func set_piece_fire() -> void:
	if engage_piece():
		piece_fire=true
		wait_time=minf(wait_time,0.12)

func manual_piece_plan() -> Dictionary:
	return SetPieceTarget.plan(spot,restart_dir,piece_yaw,piece_power,piece_contact,piece_style,taker.team,restart,taker.kick_leg)

func piece_preview(dt:float) -> void:
	ai_piece_cache_age=maxf(0.0,ai_piece_cache_age-dt)
	if not is_instance_valid(taker):
		return
	if set_piece_active():
		var plan:=manual_piece_plan()
		set_piece_guide.update_path(spot,plan.velocity,plan.spin)
		var end:Vector3=set_piece_guide.endpoint
		if is_instance_valid(set_piece_runs): set_piece_runs.show_aim(end)
		if absf(end.x)<=34.0 and absf(end.z)<=52.5:
			landing_indicator.show_restart(end)
		else:
			landing_indicator.hide()
	else:
		var plan:=restart_plan(taker==user and not controls.actions.is_empty())
		var projected:=flat(plan.aim-spot).normalized()*float(plan.power)+Vector3.UP*float(plan.lift)
		landing_indicator.show_restart_target(spot,projected)

func resume_play(dt:float) -> void:
	wait_time-=dt
	previous_mode=-1
	var active:=set_piece_active()
	var direction:=restart_dir.rotated(Vector3.UP,piece_yaw) if active else restart_dir
	if active:
		var height:=4.3+piece_pitch*3.3
		var cam_pos:=spot-direction*7.3+Vector3.UP*height
		camera.fov=63.0
		StadiumCameraClearance.place_restart(camera,cam_pos,spot+direction*7.0+Vector3.UP*(0.65+piece_pitch*1.9))
	else:
		camera.fov=57
		StadiumCameraClearance.place_restart(camera,taker.position-restart_dir*6.4+Vector3.UP*(4.6 if restart in ["Korner","Taç","Aut"] else 2.9),spot+restart_dir*6+Vector3.UP*0.65)
	if can_restart_user_move() and not piece_engaged and controls.movement().length()>0.12:
		# Keep the exact behind-taker angle for the repositioning player.
		# Translate the view instead of suddenly switching to a steep tower.
		if camera.is_position_behind(user.position+Vector3.UP):
			camera.position+=flat(user.position-spot)
		camera.position+=FieldCameraComposition.correction(camera,user,ball,controls)
		StadiumCameraClearance.update_occlusion(camera)
	frame_goal_reaction()
	var manual:bool=taker==user and not controls.actions.is_empty()
	if restart=="Santra":
		var command:bool=controls.actions.has("PAS") or controls.actions.has("SERT PAS") or controls.actions.has("ARA PAS") or controls.actions.has("ORTA") or controls.actions.has("ŞUT")
		manual=taker==user and command
		if taker!=user and taker.team==user.team and on_field and (command or controls.actions.has("İSTE")):
			request=1.25
		if taker==user and not manual: return
	if active and piece_engaged:
		taker.rig.rotation.y=atan2(-direction.x,-direction.z)
		taker.piece_step(1.0-wait_time/0.12 if piece_fire else 0.0,piece_contact)
		piece_idle=maxf(0.0,piece_idle-dt)
		if not piece_fire:
			return
		if wait_time>0.0:
			return
	elif wait_time>0 or (taker==user and not manual and wait_time> -4):
		return
	skip_replay()
	clear_goal_reaction()
	ball.freeze=false
	if is_instance_valid(landing_indicator): landing_indicator.hide()
	if is_instance_valid(set_piece_guide): set_piece_guide.clear_path()
	cooldown=0
	ai_piece_cache={} # final plan sees the actual receiver/wall positions
	var plan:=manual_piece_plan() if active and piece_engaged else restart_plan(manual)
	var target:CharacterBody3D=plan.get("receiver",null)
	if active and piece_engaged:
		taker.position=flat(spot)-Vector3(plan.direction)*0.82
		taker.facing=plan.direction
		taker.rig.rotation.y=atan2(-taker.facing.x,-taker.facing.z)
		# Intended receiver selected at predicted landing rather than straight-line aim.
		if plan.kind=="pass":
			var estimate:=SetPieceTarget.forecast(spot,plan.velocity,plan.spin)
			var best:=INF
			var endpoint:=flat(Vector3(estimate.endpoint))
			var flight_seconds:=float(estimate.seconds)
			for teammate in active_roster:
				if teammate==taker or teammate.team!=taker.team or teammate.is_keeper or not receive_eligible(teammate): continue
				if absf(endpoint.x)>33.7 or absf(endpoint.z)>52.0: continue
				var predicted:=flat(teammate.position)+reachable_lead(teammate,flat(teammate.velocity)*flight_seconds,flight_seconds)
				var gap:=predicted.distance_squared_to(endpoint)
				if gap<best and lane_intercept_time(teammate,endpoint)<=flight_seconds+0.65:
					best=gap
					target=teammate
			active_pass_intent={"heading":Vector3(plan.direction),"manual":true,"action":"DURAN TOP","reason":"set_piece_lock"}
	if plan.has("mode") and restart in ["Serbest vuruş","Ofsayt","Korner"]:
		var aim_direction:=flat(Vector3(plan.aim)-spot).normalized()
		if aim_direction.length_squared()>0.01:
			taker.position=flat(spot)-aim_direction*0.82
			taker.facing=aim_direction
			taker.rig.rotation.y=atan2(-aim_direction.x,-aim_direction.z)
	if restart=="Santra":
		active_pass_intent={"heading":plan.get("intent",flat(plan.aim-spot).normalized()),"reason":"kickoff_lock","manual":bool(plan.get("manual",false)),"action":"SANTRA"}
	var accepted:=kick(taker,plan.aim,plan.power,plan.lift,float(plan.get("spin",0.0)),plan.kind,target,false,bool(plan.get("ground",false)),restart=="Santra" and bool(plan.get("manual",false)),"",active and piece_engaged and plan.kind=="pass" and is_instance_valid(target))
	active_pass_intent={}
	if not accepted:
		ball.freeze=true
		return
	if restart=="Korner":
		last_ai_corner_team=taker.team if not manual and not piece_engaged else -1
		last_ai_corner_clock=clock
		last_ai_corner_flank=signf(spot.x)
		last_ai_corner_mode=str(plan.get("mode","box_cross"))
		corner_retry=false
		corner_short_receiver=null
	if plan.has("mode"):
		referee_event({"event":"restart_kick","clock":clock,"team":taker.team,"mode":plan.mode,"kind":plan.kind,"power":plan.power,"lift":plan.lift,"target":BoundaryTrace.v3(plan.aim),"receiver":players.find(target)})
	if is_instance_valid(set_piece_runs) and restart in ["Korner","Serbest vuruş","Ofsayt"] and plan.kind=="pass":
		var initial_velocity:Vector3=flat(plan.aim-spot).normalized()*float(plan.power)+Vector3.UP*float(plan.lift)
		var flight:=SetPieceTarget.forecast(spot,initial_velocity,float(plan.get("spin",0.0)))
		set_piece_runs.begin_flight(flight.endpoint,plan.lift)
	if restart=="Serbest vuruş" and plan.lift>1.0:
		for defender in active_roster:
			if defender.team==taker.team or defender.is_keeper: continue
			var gap:=flat(defender.position-spot)
			if absf(gap.dot(restart_dir)-9.4)<0.55 and absf(gap.dot(restart_dir.cross(Vector3.UP)))<2.2:
				defender.wall_time=0.46
	if active and piece_engaged:
		taker.technique="GÜÇ" if piece_style=="GÜÇLÜ" else piece_style
		taker.anim_bridge.technique=taker.technique
	# Capture the camera that was actually visible during the accepted restart.
	# A short recovery is optional; controls and physics restart immediately.
	camera_recovery_from=camera.global_transform
	camera_recovery_fov=camera.fov
	camera_recovery_mode=controls.mode
	camera_recovery_remaining=CAMERA_RECOVERY_TIME
	restart=""
	restart_anchors.clear()
	controls.clear_actions()
	reset_set_piece()

func kickoff_plan(manual:bool)->Dictionary:
	var direction:=restart_dir
	var receiver:CharacterBody3D=null
	var charge:=0.5
	var directed:=false
	if manual:
		var input_index:=-1
		for i in range(controls.actions.size()):
			if controls.actions[i] in ["PAS","SERT PAS","ARA PAS","ORTA","ŞUT"]:
				input_index=i
				break
		var stick:Vector3=controls.kick_heading(input_index)
		if stick.length()>0.12:
			directed=true
			direction=stick.normalized()
		else:
			receiver=select_pass_receiver(taker,false,Vector3.BACK if taker.team==0 else Vector3.FORWARD)
			if is_instance_valid(receiver): direction=flat(receiver.position-spot).normalized()
		charge=controls.kick_power(input_index,controls.actions[input_index]) if input_index>=0 else controls.pass_power
	elif taker.team==user.team and on_field and request>0 and taker!=user:
		receiver=user
		direction=flat(receiver.position-spot).normalized()
	else:
		# Vary AI's safe outlet across match state without rerolling each preview.
		var options:Array[CharacterBody3D]=[]
		for mate in active_roster:
			if mate==taker or mate.team!=taker.team or mate.is_keeper: continue
			var distance:=flat(mate.position-spot).length()
			if distance>=2 and distance<=25: options.append(mate)
		if not options.is_empty():
			var index:=posmod(hash([match_rng.seed,taker.team,score[0],score[1],half]),options.size())
			receiver=options[index]
			direction=flat(receiver.position-spot).normalized()
	var distance:=lerpf(4.0,24.0,clampf(charge,0.0,1.0))
	var aim:=flat(spot)+direction*distance
	if directed:
		# A nearby teammate on the requested ray may receive the kickoff;
		# no lateral snap to a different outlet and no range-blind AI choice.
		var best:=INF
		for mate in active_roster:
			if mate==taker or mate.team!=taker.team or mate.is_keeper or not receive_eligible(mate): continue
			var offset:=flat(mate.position-spot)
			var lead:=offset+flat(mate.velocity)*clampf(offset.length()/12.0,0.15,1.10)*0.35
			if lead.length()<2.0 or lead.normalized().dot(direction)<0.985 or absf(lead.length()-distance)>5.0: continue
			var cost:=absf(lead.length()-distance)+lead.cross(direction).length()*2.0
			if cost<best:
				best=cost
				receiver=mate
	if is_instance_valid(receiver):
		aim=flat(receiver.position)+flat(receiver.velocity)*clampf(flat(receiver.position-spot).length()/12.0,0.15,1.10)*0.35
		distance=flat(aim-spot).length()
	var strength:=ground_speed_to(aim,taker.skill("pass"),false,controls.actions.has("SERT PAS") and manual)
	if manual and is_instance_valid(receiver): strength=clampf(strength*lerpf(0.82,1.12,charge),GroundPass.MIN_SPEED,GroundPass.MAX_SPEED)
	return {"aim":aim,"power":strength,"lift":0.12,"kind":"pass","receiver":receiver,"ground":true,"intent":direction,"manual":manual}

func ai_free_kick_plan()->Dictionary:
	if not ai_piece_cache.is_empty() and ai_piece_cache_age>0.0: return ai_piece_cache
	ai_piece_cache={}
	var team:int=taker.team
	var side:float=-1.0 if team==0 else 1.0
	var opponent_keeper:=team_keeper(1-team)
	var opponents:Array[CharacterBody3D]=[]
	for q in active_roster:
		if q.team!=team: opponents.append(q)
	# Indirect offside restarts cannot be shot directly.
	if restart=="Serbest vuruş":
		var shot:=AISetPiece.direct(spot,team,opponent_keeper.position.x if is_instance_valid(opponent_keeper) else 0.0,opponents,taker.skill("shot"))
		if not shot.is_empty():
			ai_piece_cache=shot
			ai_piece_cache_age=0.25
			return ai_piece_cache
	var best_pass:Dictionary={}
	var pass_score:float=-INF
	var best_cross:CharacterBody3D
	var cross_target:=Vector3.ZERO
	var cross_score:float=-INF
	var goal_depth:=spot.z*side
	for mate in active_roster:
		if mate==taker or mate.team!=team or mate.is_keeper or not receive_eligible(mate) or likely_offside(mate,team): continue
		var aim:=ground_pass_aim(taker,mate)
		var distance:=flat(aim-spot).length()
		var gain:float=(aim.z-spot.z)*side
		var open:=clearance(aim,team)
		if distance>=3.0 and distance<=31.0:
			var risk:=passing_risk(taker,aim)
			var value:=minf(open,6.0)*1.45+clampf(gain,-9.0,16.0)*0.34-distance*0.19-risk*15.0
			# Choose the least unsafe viable outlet rather than always
			# kicking along the direction in which the taker is facing.
			if value>pass_score:
				pass_score=value
				best_pass={"aim":aim,"power":ground_speed_to(aim,taker.skill("pass")),"lift":0.12,"spin":0.0,"kind":"pass","mode":"ground_pass","receiver":mate,"ground":true}
		if restart=="Serbest vuruş" and goal_depth>12.0 and (absf(spot.x)>14.0 or goal_depth<25.0) and mate.position.z*side>32.0 and absf(mate.position.x)<17.0:
			var aerial:=flat(mate.position)+flat(mate.velocity)*0.6
			aerial.x=clampf(aerial.x,-16.5,16.5)
			aerial.z=clampf(aerial.z,-49.0,49.0)
			var travel:=flat(aerial-spot).length()
			var value:=minf(clearance(aerial,team),6.0)*1.5+(aerial.z-spot.z)*side*0.26-travel*0.09
			if travel>=9.0 and travel<=38.0 and value>cross_score:
				cross_score=value
				best_cross=mate
				cross_target=aerial
	if is_instance_valid(best_cross) and (best_pass.is_empty() or cross_score>pass_score-0.5):
		var cross:=AISetPiece.cross(spot,cross_target)
		if not cross.is_empty():
			cross["receiver"]=best_cross
			ai_piece_cache=cross
	if ai_piece_cache.is_empty(): ai_piece_cache=best_pass
	if ai_piece_cache.is_empty():
		# A heavily depleted roster still makes a legal ordinary restart.
		var aim:=flat(spot)+restart_dir*9.0
		aim.x=clampf(aim.x,-32.0,32.0)
		aim.z=clampf(aim.z,-50.0,50.0)
		ai_piece_cache={"aim":aim,"power":ground_speed_to(aim,taker.skill("pass")),"lift":0.12,"kind":"pass","mode":"space_pass","ground":true}
	ai_piece_cache_age=0.25
	return ai_piece_cache

func restart_plan(manual:bool=false) -> Dictionary:
	if restart=="Santra": return kickoff_plan(manual)
	if restart in ["Serbest vuruş","Ofsayt"] and not manual: return ai_free_kick_plan()
	var dz := -1 if taker.team==0 else 1
	var aim:=pass_target(taker)
	var power:=13.0
	var lift:=0.6
	if restart=="Penaltı" or (manual and controls.actions.has("ŞUT")):
		aim=Vector3(controls.movement().x*3 if manual else 2.3,0,dz*52.5)
		power=23
		lift=5.2 if restart=="Penaltı" else 5.8
	elif restart=="Korner":
		if not manual:
			var short_plan:=short_corner_option()
			if not short_plan.is_empty(): return short_plan
		aim=Vector3(0,0,dz*45)
		power=26
		lift=7
	elif restart=="Taç":
		lift=3
	elif restart=="Aut":
		aim=Vector3(9,0,-dz*15)
		power=25
		lift=6
	return {"aim":aim,"power":power,"lift":lift,"kind":"shot" if restart=="Penaltı" or (manual and controls.actions.has("ŞUT")) else "pass"}

# The foul is logged at the actual contact; a short advantage window
# either matures on territorial gain or returns to the original spot.
var pending_advantage:Dictionary={}

func advantage_eligible(victim:CharacterBody3D,offender:CharacterBody3D,card:String,penalty:bool)->bool:
	if penalty or card!=Discipline.NONE or not is_instance_valid(offender) or victim!=carrier or victim.is_keeper or not pending_advantage.is_empty() or restart!="" or ball.freeze or not on_field or finished:
		return false
	var side:= -1.0 if victim.team==0 else 1.0
	return victim.position.z*side>5.0 and flat(victim.velocity).z*side>2.5 and flat(ball.position-victim.position).length()<0.85 and ball.position.y<0.40 and clearance(victim.position+Vector3(0,0,side*3.0),victim.team)>2.5

func advantage_step()->bool:
	if pending_advantage.is_empty(): return false
	var team:int=pending_advantage.team
	var origin:Vector3=pending_advantage.spot
	var side:= -1.0 if team==0 else 1.0
	var retained:bool=is_instance_valid(carrier) and carrier.team==team
	var forward_delivery:bool=carrier==null and (pass_awaited and last_pass_side==team or not active_shot.is_empty() and int(active_shot.team)==team)
	# An actual shot or significant progress makes the benefit real.
	if (not active_shot.is_empty() and int(active_shot.team)==team) or ((retained or forward_delivery) and (ball.position.z-origin.z)*side>=5.0):
		referee_event({"event":"advantage_played","team":team,"clock":clock})
		pending_advantage.clear()
		return false
	if (is_instance_valid(carrier) and not retained) or (clock>=float(pending_advantage.deadline) and not retained and not forward_delivery):
		referee_event({"event":"advantage_recalled","team":team,"clock":clock})
		pending_advantage.clear()
		stop_play("Serbest vuruş",team,origin)
		return true
	if clock>=float(pending_advantage.deadline):
		# Retained possession but no benefit; return before the window expires.
		pending_advantage.clear()
		stop_play("Serbest vuruş",team,origin)
		return true
	return false

func foul(victim:CharacterBody3D,offender:CharacterBody3D=null,contact_kind:String="unclassified",ball_first:bool=false,sliding:bool=false,impact:Dictionary={}) -> void:
	var dz := -1 if victim.team==0 else 1
	var penalty:bool=absf(victim.position.x)<=20.16 and victim.position.z*dz>=36
	var card:=Discipline.NONE
	if is_instance_valid(offender) and offender.team!=victim.team:
		var body:=flat(Vector3(impact.get("body",offender.position-victim.position)))
		var relative:=flat(Vector3(impact.get("actor_velocity",offender.velocity))-Vector3(impact.get("victim_velocity",victim.velocity)))
		var classification:=Discipline.classify(contact_kind,body.length(),flat(Vector3(impact.get("actor_position",offender.position))-ball.position).length(),relative.length(),-relative.dot(body.normalized()),body.normalized().dot(Vector3(impact.get("victim_facing",victim.facing))),ball_first,sliding)
		card=Discipline.resulting_card(classification,offender.discipline_yellows)
	diag_inc("foul_awarded",victim.team)
	if diagnostics_enabled:
		var cause:String=contact_kind if contact_kind in ["late_slide","rear_standing","reckless_rear"] else "unclassified"
		var row:Dictionary={"event":"foul","clock":clock,"awarded_team":victim.team,"victim":victim.jersey_number,
			"cause":cause,"card":card,"restart":"Penaltı" if penalty else "Serbest vuruş","position":BoundaryTrace.v3(victim.position),
			"ball":BoundaryTrace.v3(ball.position),"ball_first":ball_first if is_instance_valid(offender) else null,"sliding":sliding if is_instance_valid(offender) else null,
			"offender":null,"offender_team":null,"body_gap_m":null,"ball_gap_m":null,"relative_speed_mps":null,"closing_speed_mps":null,"rear_dot":null,"offender_speed_mps":null}
		if is_instance_valid(offender) and offender.team!=victim.team:
			diag_inc("foul_offender",offender.team)
			diag_inc("foul_"+cause,offender.team)
			var body:=flat(Vector3(impact.get("body",offender.position-victim.position)))
			var relative:=flat(Vector3(impact.get("actor_velocity",offender.velocity))-Vector3(impact.get("victim_velocity",victim.velocity)))
			row["offender"]=offender.jersey_number
			row["offender_team"]=offender.team
			row["body_gap_m"]=body.length()
			row["ball_gap_m"]=flat(Vector3(impact.get("actor_position",offender.position))-ball.position).length()
			row["relative_speed_mps"]=relative.length()
			row["closing_speed_mps"]=-relative.dot(body.normalized())
			row["rear_dot"]=body.normalized().dot(Vector3(impact.get("victim_facing",victim.facing)))
			row["offender_speed_mps"]=flat(Vector3(impact.get("actor_velocity",offender.velocity))).length()
		else:
			diag_inc("foul_unclassified",1-victim.team)
		if not impact.is_empty(): row["actual_preimpact"]=true
		referee_event(row)
	if card!=Discipline.NONE:
		# Actual action is applied after logging physical geometry, before restart.
		var base_card:=Discipline.YELLOW if card==Discipline.SECOND_YELLOW else card
		apply_match_card(offender,base_card)
		referee_event({"event":"card","clock":clock,"team":offender.team,"offender":offender.jersey_number,"card":card})
	if match_abandoned_by_discipline: return
	if advantage_eligible(victim,offender,card,penalty):
		pending_advantage={"team":victim.team,"spot":victim.position,"deadline":clock+1.25}
		referee_event({"event":"advantage_started","team":victim.team,"clock":clock})
		notice="Avantaj"
		notice_time=1.25
		return
	if penalty:
		stop_play("Penaltı",victim.team,Vector3(0,0,dz*41.5))
	else:
		stop_play("Serbest vuruş",victim.team,victim.position)
	if card!=Discipline.NONE:
		notice=("Sarı kart" if card==Discipline.YELLOW else ("İkinci sarı • Kırmızı" if card==Discipline.SECOND_YELLOW else "Kırmızı kart"))+" • "+("Mavi" if offender.team==0 else "Kırmızı")+" "+str(offender.jersey_number)
		notice_time=3.0
		controls.status=notice

# Last physical sample while the whole ball was still in play. Reset on
# teleports, restarts and resume, not on every candidate contact.
var last_boundary_sample:=Vector3.INF

func boundary() -> void:
	var b:=ball.position
	var outside_x:=absf(b.x)>HALF_X+Football.RADIUS
	var outside_z:=absf(b.z)>HALF_Z+Football.RADIUS
	var goal_line_first:=outside_z
	var exit_point:=b
	if not outside_x and not outside_z:
		last_boundary_sample=b
	else:
		# Classify the actual whole-ball crossing, not its later endpoint:
		# a high-speed diagonal may move past an upright or crossbar after
		# the decisive instant. The same point determines throw placement.
		var crossing:=BoundaryBalance.first_line_exit(last_boundary_sample,b,HALF_X+Football.RADIUS,HALF_Z+Football.RADIUS,Football.MAX_SPEED/float(Engine.physics_ticks_per_second)+0.20)
		if not crossing.is_empty():
			goal_line_first=bool(crossing.goal_line)
			exit_point=Vector3(crossing.point)
			if diagnostics_enabled and outside_x and outside_z:
				trace_log().event(clock,"corner_sweep",exit_point,ball.linear_velocity,last_touch,{"first_plane":"goal_line" if goal_line_first else "touchline"})
	if diagnostics_enabled:
		if absf(b.x)<=HALF_X+Football.RADIUS and absf(b.z)<=HALF_Z+Football.RADIUS:
			trace_log().sample(clock,b,ball.linear_velocity,last_touch,carrier.team if is_instance_valid(carrier) else -1)
		diagnostic_counts.min_touchline_gap=minf(diagnostic_counts.min_touchline_gap,HALF_X-absf(b.x))
		diagnostic_counts.min_goal_line_gap=minf(diagnostic_counts.min_goal_line_gap,HALF_Z-absf(b.z))
		if absf(b.x)>30.0: diag_inc("near_touchline_frames")
		if absf(b.z)>48.0: diag_inc("near_goal_line_frames")
	if not pending_advantage.is_empty() and (outside_x or outside_z):
		var awarded:int=pending_advantage.team
		var scored:bool=goal_line_first and absf(exit_point.x)<3.55 and exit_point.y<2.33 and exit_point.y>0 and (0 if exit_point.z<0 else 1)==awarded
		if not scored:
			var origin:Vector3=pending_advantage.spot
			var advance:float=(exit_point.z-origin.z)*(-1.0 if awarded==0 else 1.0)
			var beneficial:=advance>=5.0 and last_touch!=awarded
			if not beneficial:
				pending_advantage.clear()
				referee_event({"event":"advantage_recalled","team":awarded,"clock":clock})
				stop_play("Serbest vuruş",awarded,origin)
				return
		pending_advantage.clear()
	if goal_line_first:
		diag_inc("goal_line_cross",last_touch)
		var attack:=0 if exit_point.z<0 else 1
		if absf(exit_point.x)<3.55 and exit_point.y<2.33 and exit_point.y>0:
			record_replay_event("GOL")
			var net_delay:=-1.0
			var goal_velocity:Vector3=ball.linear_velocity
			for net in presentation_goal_nets:
				if is_instance_valid(net) and signf(exit_point.z)==float(net.get_meta("goal_net_side",0.0)):
					if net.call("goal_crossing",exit_point,goal_velocity):
						net_delay=float(net.get("delay"))
			var reaction:=collect_goal_reaction(attack,exit_point)
			var prior_camera:=camera.global_transform
			var prior_fov:=camera.fov
			var visible_leader:bool=not reaction.is_empty() and camera.is_position_in_frustum(Vector3(reaction[0].origin)+Vector3.UP*1.0)
			if diagnostics_enabled:
				trace_log().crossed(clock,"GOL",exit_point,ball.linear_velocity,last_touch,attack)
			if not active_shot.is_empty() and int(active_shot.team)==attack:
				publish_shot_result("goal")
			if attack==user.team and player_match_analysis.pending in ["shot","pass"]: analysis_finish("goal")
			if career_match and attack==0 and on_field:
				if user_shot_pending: career_stats.on_target+=1
				if last_kicker==user:
					career_stats.goals+=1
				elif is_instance_valid(last_kicker) and last_kicker.team==0 and last_kicker==assisted_player:
					career_stats.assists+=1
			score[attack]+=1
			diag_inc("goals",attack)
			if attack==user.team and is_instance_valid(player_marker):
				if marker_tween and marker_tween.is_valid(): marker_tween.kill()
				player_marker.scale=Vector3.ONE
				marker_tween=create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
				marker_tween.tween_property(player_marker,"scale",Vector3.ONE*1.10,0.18)
				marker_tween.tween_property(player_marker,"scale",Vector3.ONE,0.28)
			stop_play("Santra",1-attack,Vector3.ZERO)
			if net_delay>=0.0:
				sounds.goal_net_crossing(exit_point+goal_velocity*net_delay,goal_velocity.length(),net_delay)
			begin_goal_reaction(reaction,attack,prior_camera,prior_fov,visible_leader)
			controls.status="GOL! • "+controls.status
		elif last_touch!=attack:
			var retry:=previous_corner_blocked(attack,signf(exit_point.x))
			finish_shot_contact("corner")
			diag_inc("corner_awarded",attack)
			if diagnostics_enabled:
				trace_log().crossed(clock,"Korner",exit_point,ball.linear_velocity,last_touch,attack)
			stop_play("Korner",attack,Vector3(33.9 if exit_point.x>=0 else -33.9,0,signf(exit_point.z)*52.4),retry)
		else:
			var disappointed:CharacterBody3D=shot_actor if not active_shot.is_empty() and is_instance_valid(shot_actor) and shot_actor.team==attack else null
			finish_shot_contact("miss")
			diag_inc("goal_kick_awarded",1-attack)
			if diagnostics_enabled:
				trace_log().crossed(clock,"Aut",exit_point,ball.linear_velocity,last_touch,1-attack)
			stop_play("Aut",1-attack,Vector3(0,0,signf(exit_point.z)*47))
			if is_instance_valid(disappointed) and disappointed!=taker and active_roster.has(disappointed):
				if disappointed.begin_celebration("disappointed",disappointed.position,disappointed.facing):
					miss_reaction=disappointed
	elif outside_x:
		finish_shot_contact("throw")
		diag_inc("touchline_cross",last_touch)
		diag_inc("throw_awarded",1-last_touch)
		if diagnostics_enabled:
			trace_log().crossed(clock,"Taç",exit_point,ball.linear_velocity,last_touch,1-last_touch)
		stop_play("Taç",1-last_touch,Vector3(signf(exit_point.x)*34,0,clampf(exit_point.z,-52,52)))

var career_match := false
var on_field := true
var substitute:CharacterBody3D
var user_slot_index:=0
var sub_at:=0.0
var match_rng:=RandomNumberGenerator.new()
const DribbleSkill=preload("res://scripts/dribble_skill.gd")
const SkillAnimBridge=preload("res://scripts/player_anim_bridge.gd")
var skill_move:Dictionary={}
var skill_move_cooldown:=0.0
var skill_move_last:Dictionary={}
var skill_move_release_frame:=-1
var skill_exit:Dictionary={}

func skill_move_pressure(direction:Vector3,actor:CharacterBody3D=null)->Dictionary:
	if actor==null: actor=user
	var nearest:=INF
	var nearest_offset:=Vector3.INF
	var ball_gap:=INF
	var path_clearance:=INF
	var origin:=flat(ball.position)
	var end:=origin+direction*1.05
	for p in active_roster:
		if p.team==actor.team or p.discipline_dismissed: continue
		var offset:=flat(p.position-actor.position)
		if offset.length_squared()<nearest:
			nearest=offset.length_squared()
			nearest_offset=offset
		ball_gap=minf(ball_gap,flat(p.position-ball.position).length())
		var predicted:=flat(p.position+p.velocity*0.12)
		var closest:=Geometry3D.get_closest_point_to_segment(predicted,origin,end)
		var current:=flat(p.position)
		var current_contact:=Geometry3D.get_closest_point_to_segment(current,origin,end)
		# A defender already occupying the initial boot lane cannot become
		# invisible because the prediction puts him a step farther away.
		path_clearance=minf(path_clearance,minf(predicted.distance_to(closest),current.distance_to(current_contact)))
	return {"nearest_offset":nearest_offset,"ball_gap":ball_gap,"path_clearance":path_clearance}

func cancel_skill_move(reason:String="interrupted")->void:
	if reason!="completed": skill_exit.clear()
	if skill_move.is_empty(): return
	if not bool(skill_move.get("contacted",false)):
		skill_move_last={"kind":skill_move.get("kind",""),"result":reason}
	skill_move.clear()

func begin_skill_move(intent:Vector3)->bool:
	return begin_actor_skill_move(user,intent)

func begin_actor_skill_move(actor:CharacterBody3D,intent:Vector3)->bool:
	if not on_field or finished or restart!="" or actor.is_keeper or actor.discipline_dismissed or carrier!=actor or ball.freeze or actor.slide_time>0.0 or actor.header_time>0.0 or not pending_kick.is_empty() or not queued_action.is_empty() or skill_move_cooldown>0.0 or not skill_move.is_empty():
		return false
	if ball.position.y>DribbleSkill.MAX_HEIGHT or flat(ball.position-actor.position).length()>DribbleSkill.MAX_REACH or actor.stamina<0.16:
		notice="Top kontrolü gerekli" if actor.stamina>=0.16 else "Çalım için enerji düşük"
		notice_time=0.7
		return false
	var facing:=flat(actor.facing).normalized()
	if facing.length_squared()<0.1: facing=Vector3.FORWARD
	var direction:=flat(intent)
	var neutral:=direction.length()<0.12
	if neutral:
		direction=DribbleSkill.choose_neutral(facing,skill_move_pressure(facing,actor).nearest_offset)
	else: direction=direction.normalized()
	var pace:=flat(actor.velocity).length()
	var quality:float=actor.skill("dribble")
	var kind:=DribbleSkill.technique(direction,facing,actor.velocity.length())
	actor.begin_feint(direction)
	if actor.anim_bridge.active!=SkillAnimBridge.Action.FEINT:
		# A recent physical kick/slide cannot be visually overwritten. Do not
		# expose an apparently usable button while this recovery is locked.
		notice="Çalım için dengeni sağla"
		notice_time=0.55
		return false
	# The existing authored action chooses the matching visible foot style.
	kind=actor.anim_bridge.technique
	skill_move={"actor":actor,"direction":direction,"facing":facing,"kind":kind,"elapsed":0.0,"contacted":false,"neutral":neutral}
	skill_move_last={"kind":kind,"result":"preparing"}
	actor.stamina=maxf(0.0,actor.stamina-DribbleSkill.stamina_cost(kind,pace,quality)*actor.stamina_clock_scale)
	skill_move_cooldown=DribbleSkill.recovery(quality,actor.stamina)
	# The old implicit sprint-turn effect must not double a dedicated touch.
	feint_time=0.0
	notice={"body_feint":"Vücut çalımı","chop_cut":"Keskin dönüş","step_over":"Bisiklet çalımı","sole_roll":"Tabanla çekme"}.get(kind,"Çalım")
	notice_time=0.75
	return true

func advance_skill_move(dt:float)->void:
	if skill_move.is_empty(): return
	var actor:CharacterBody3D=skill_move.get("actor",user)
	if not is_instance_valid(actor): cancel_skill_move(); return
	if not on_field or carrier!=actor or ball.freeze or restart!="" or actor.slide_time>0 or actor.header_time>0 or not pending_kick.is_empty() or (not bool(skill_move.contacted) and actor.anim_bridge.active!=SkillAnimBridge.Action.FEINT):
		cancel_skill_move()
		return
	var elapsed:float=float(skill_move.elapsed)+dt
	skill_move.elapsed=elapsed
	if bool(skill_move.contacted):
		if elapsed>=DribbleSkill.DURATION: cancel_skill_move("completed")
		return
	if elapsed>DribbleSkill.CONTACT_CLOSE:
		cancel_skill_move("missed_contact")
		notice="Çalımda top kontrol edilemedi"
		notice_time=0.75
		return
	if elapsed<DribbleSkill.CONTACT_OPEN: return
	if ball.position.y>DribbleSkill.MAX_HEIGHT or flat(ball.position-actor.position).length()>DribbleSkill.MAX_REACH or not GroundPass.boot_contact(actor.position,actor.facing,actor.velocity,ball.position,ball.linear_velocity,dt): return
	var direction:Vector3=skill_move.direction
	var facing:Vector3=skill_move.facing
	var kind:String=skill_move.kind
	var pressure:=skill_move_pressure(direction,actor)
	var incoming:=flat(ball.linear_velocity)
	var foot:int=actor.skill_contact_foot(ball.position)
	var foot_factor:=weak_contact_factor(actor,foot)
	var response:=DribbleSkill.response(kind,direction,facing,flat(actor.velocity),incoming,actor.skill("dribble"),actor.stamina,pressure.path_clearance,pressure.ball_gap,foot_factor)
	var outgoing:Vector3=response.velocity
	# One physically grounded contact impulse, then let the ball coast.
	# No position correction, new possession, forced opponent movement or
	# pass/shot action is generated by a dribble.
	ball.apply_central_impulse((outgoing-incoming)*ball.mass)
	actor.anim_bridge.contact()
	actor.visual_skill_contact(ball.position)
	skill_move.contacted=true
	if not bool(response.contested):
		skill_exit={"actor":actor,"direction":direction,"remaining":DribbleSkill.EXIT_DURATION,"neutral":bool(skill_move.neutral)}
	touch_settle_owner=actor
	touch_settle_left=TOUCH_SETTLE_TIME
	last_touch=actor.team
	skill_move_last={"kind":kind,"result":"contested" if bool(response.contested) else "controlled","quality":response.quality,"direction":direction,"outgoing":outgoing,"foot":foot,"foot_factor":foot_factor}
	if bool(response.contested):
		carrier=null
		release_player=actor
		intended_receiver=null
		receive_window=0.0
		pass_awaited=false
		ground_pass_active=false
		# Release only the actual contested ball, never grant a rival control.
		touch_delay=0.12
		skill_move_release_frame=Engine.get_physics_frames()
		notice="Çalımda top boşta"
		notice_time=0.8
		skill_move.clear()

# A genuine skill touch is followed by a short physical exit step. It does
# not grant possession or suppress tackles; opposing manual input takes over.
func skill_motion(actor:CharacterBody3D,manual:Vector3,dt:float)->Vector3:
	if skill_exit.is_empty(): return manual
	if skill_exit.actor!=actor: return manual
	if carrier!=actor or restart!="" or actor.slide_time>0 or actor.header_time>0 or not pending_kick.is_empty():
		skill_exit.clear()
		return manual
	var direction:Vector3=skill_exit.direction
	if manual.length()>0.12 and manual.normalized().dot(direction)<0.35:
		skill_exit.clear()
		return manual
	var remaining:float=skill_exit.remaining
	skill_exit.remaining=remaining-dt
	if remaining<=0.0:
		skill_exit.clear()
		return manual
	# Only a short, decaying authored step; an explicit stick remains in control.
	if manual.length()>0.12: return manual
	return direction*lerpf(0.30,0.80,smoothstep(0.0,0.22,remaining))

var feint_cooldown:=0.0
var feint_time:=0.0
var feint_direction:=Vector3.ZERO
var previous_manual:=Vector3.ZERO
var attack_width: Array[float]=[1.0,1.0]
var attack_tempo: Array[float]=[1.0,1.0]
var career_stats:=Career.events()
var pass_pending:=false
var user_shot_pending:=false
var last_kicker:CharacterBody3D
var assisted_player:CharacterBody3D
var result_saved:=false
var match_kind:=""

func bench_start() -> void:
	on_field=false
	speed_button=Button.new()
	speed_button.name="BenchSpeed"
	speed_button.focus_mode=Control.FOCUS_NONE
	var broadcast_theme:=preload("res://assets/hud/broadcast_theme.tres")
	speed_button.theme=broadcast_theme
	speed_button.add_theme_stylebox_override("normal",broadcast_theme.get_stylebox("panel","BroadcastDay"))
	speed_button.add_theme_stylebox_override("hover",broadcast_theme.get_stylebox("panel","BroadcastSelected"))
	speed_button.add_theme_stylebox_override("pressed",broadcast_theme.get_stylebox("panel","BroadcastSelected"))
	speed_button.add_theme_color_override("font_color",Color("#e3f7ee"))
	speed_button.add_theme_color_override("font_hover_color",Color("#65e6ad"))
	speed_button.add_theme_color_override("font_pressed_color",Color("#65e6ad"))
	controls.add_child(speed_button)
	controls.layout_bench_speed_button()
	base_ticks=Engine.physics_ticks_per_second
	bench_speed(1)
	speed_button.pressed.connect(func():bench_speed(1 if rate==4 else rate*2))
	sub_at=clampf(165.0+(45.0-float(Career.current.trust))*0.65+match_rng.randf_range(-35.0,35.0),120.0,215.0)*MatchDuration.scale(match_duration_seconds)
	var n:=99
	for p in players:
		if p.team==0 and p.jersey_number==n:
			n=98
	substitute=Player.new()
	var c:=Career.club(Career.session.club)
	substitute.setup(0,user.home,user.is_keeper,n,{},Color(c.color))
	substitute.stamina_clock_scale=MatchDuration.reference_rate(match_duration_seconds)
	add_child(substitute)
	players[user_slot_index]=substitute
	rebuild_active_roster()
	user.position=Vector3(-36.5,0.02,2.5)
	user.collision_layer=0
	user.collision_mask=0
	controls.clear_input()
	controls.mode=1
	notice="Yedeksin • Saha kenarında bekle"
	notice_time=4

func enter_from_bench() -> void:
	if on_field or user_dismissed or not is_instance_valid(substitute) or substitute.discipline_dismissed:
		return
	bench_speed(1)
	speed_button.hide()
	var old_pos:=substitute.position
	if carrier==substitute:
		carrier=null
		ball.linear_velocity*=0.5
	if last_kicker==substitute:
		last_kicker=null
	if intended_receiver==substitute:
		intended_receiver=user
	if release_player==substitute:
		release_player=null
	flagged.erase(substitute)
	ai_targets.clear()
	players[user_slot_index]=user
	rebuild_active_roster()
	substitute.collision_layer=0
	substitute.collision_mask=0
	substitute.hide()
	substitute.queue_free()
	substitute=null
	user.position=old_pos
	user.collision_layer=2
	user.collision_mask=3
	user.velocity=Vector3.ZERO
	on_field=true
	set_skin_upload_budget(normal_skin_coalescing)
	controls.clear_input()
	controls.mode=controls.default_camera_mode
	previous_mode=-1
	notice="Oyuna girdin! Kendini göster."
	notice_time=4

func shot_style_for(p:CharacterBody3D)->String:
	if restart=="Penaltı": return "PENALTI"
	if restart in ["Korner","Serbest vuruş","Ofsayt"] and piece_engaged: return piece_style
	if releasing_windup and timed_release_style!="" and (p!=user or timed_release_action=="ŞUT"): return timed_release_style
	if p==user and queued_action=="ŞUT" and queued_style!="": return queued_style
	return "NORMAL"

func capture_shot(p:CharacterBody3D, velocity:Vector3, curl:float, style:String)->void:
	shot_actor=p
	shot_serial+=1
	shot_post_contact=false
	var direction:=Vector3.FORWARD if p.team==0 else Vector3.BACK
	var goal_center:=Vector3(0,0,direction.z*HALF_Z)
	var to_goal:=flat(goal_center-ball.position)
	var distance:=to_goal.length()
	var angle:=clampf(to_goal.normalized().dot(direction),0.0,1.0)
	# Geometric, uncalibrated shot-quality indicator. Not a measured probability
	# or external data model. Never feeds career XP, scores or ball behavior.
	var quality:=clampf(0.62*exp(-distance/15.0)*angle*angle,0.005,0.70)
	active_shot={"serial":shot_serial,"clock":clock,"team":p.team,"distance_m":distance,
		"speed_kmh":velocity.limit_length(Football.MAX_SPEED).length()*3.6,
		"spin":clampf(curl,-Tuning.BALL_SPIN_MAX,Tuning.BALL_SPIN_MAX),"style":style,"quality":quality}

var shot_actor:CharacterBody3D
func publish_shot_result(result:String, retire:bool=true)->void:
	if active_shot.is_empty(): return
	if result=="blocked" and is_instance_valid(shot_actor): shot_actor.blocked_kick()
	shot_summary=active_shot.duplicate(true)
	shot_summary["result"]=result
	if shot_actor==user and player_match_analysis.pending=="shot":
		if result=="post" and not retire: PlayerMatchAnalysis.post(player_match_analysis,ball.position)
		else: analysis_finish("out" if result=="throw" else result)
	if result in ["save","post","blocked","miss","corner"]:
		record_replay_event({"save":"KURTARIŞ","post":"DİREK","blocked":"BLOK","miss":"ŞUT","corner":"KORNER"}[result])
	if retire:
		active_shot.clear()
		shot_post_contact=false

func finish_shot_contact(result:String)->void:
	if not active_shot.is_empty():
		publish_shot_result("post" if shot_post_contact else result)

func update_match_atmosphere()->void:
	if atmosphere_mode=="sunset" and is_instance_valid(stadium_atmosphere):
		stadium_atmosphere.advance_sunset(regulation_clock()/float(maxi(1,match_duration_seconds)))
	# 200 reference seconds is minute 75 in every selected match length.
	# Gentle ramp, no extra emitters, camera shake or gameplay impact.
	var reference_elapsed:=MatchDuration.reference_clock(regulation_clock(),match_duration_seconds)
	critical_atmosphere=0.0
	if not finished and reference_elapsed>=200.0 and absi(int(score[0])-int(score[1]))<=1:
		critical_atmosphere=lerpf(0.30,0.85,smoothstep(200.0,240.0,reference_elapsed))
	sounds.set_critical(critical_atmosphere)

func update_kit_wear()->void:
	# Match duration and the actual athlete stamina determine moisture. The game
	# currently has no weather state, so no synthetic rain claim or physics change.
	for athlete in active_roster:
		if is_instance_valid(athlete):
			athlete.set_match_wear(MatchDuration.reference_clock(clock,match_duration_seconds),athlete.stamina)

func expected_goal(p:CharacterBody3D) -> float:
	var delta:=flat(Vector3(0,0,-52.5)-p.position)
	var distance:=delta.length()
	var center_angle:=clampf(delta.normalized().dot(Vector3.FORWARD),0,1)
	var pressure:=clampf(clearance(p.position,0)/3.0,0.2,1.0)
	return clampf(0.62*exp(-distance/15.0)*center_angle*center_angle*(0.55+0.45*pressure),0.005,0.70)

func record_kick(p:CharacterBody3D,kind:String) -> void:
	# A new actual football contact ends the previous attempt.
	finish_shot_contact("control")
	analysis_control(p)
	if not career_match:
		return
	if pass_pending:
		if p.team==0 and p!=user:
			career_stats.pass_completed+=1
			if pressured_pending: career_stats.pressured_completed=int(career_stats.get("pressured_completed",0))+1
			assisted_player=p
		else:
			career_stats.losses+=1
			assisted_player=null
		pass_pending=false
		pressured_pending=false
	if kind=="shot" and p==assisted_player and p!=user:
		career_stats.key_passes+=1
	user_shot_pending=p==user and kind=="shot"
	if p!=assisted_player:
		assisted_player=null
	last_kicker=p
	if p==user and on_field:
		if kind=="shot":
			career_stats.shots+=1
			career_stats.xg=float(career_stats.get("xg",0.0))+expected_goal(p)
		else:
			career_stats.pass_attempts+=1
			pass_pending=true
			pressured_pending=clearance(p.position,0)<2.8
			if pressured_pending: career_stats.pressured_passes=int(career_stats.get("pressured_passes",0))+1

func record_control(previous:CharacterBody3D) -> void:
	if diagnostics_enabled and is_instance_valid(carrier) and carrier!=previous:
		trace_log().event(clock,"control",ball.position,ball.linear_velocity,carrier.team,{"player":carrier.jersey_number})
	if is_instance_valid(carrier) and carrier!=previous and not active_shot.is_empty():
		finish_shot_contact("blocked" if carrier.team!=int(active_shot.team) and not carrier.is_keeper else "control")
	if is_instance_valid(carrier) and carrier!=previous:
		analysis_control(carrier)
	elif carrier==null and player_match_analysis.pending=="pass" and not pass_awaited:
		analysis_finish("deflected")
	if not career_match or not on_field or carrier==null or carrier==previous:
		return
	if pass_pending:
		if carrier.team==0 and carrier!=user:
			career_stats.pass_completed+=1
			if pressured_pending: career_stats.pressured_completed=int(career_stats.get("pressured_completed",0))+1
			assisted_player=carrier
		elif carrier.team==1:
			career_stats.losses+=1
			assisted_player=null
		pass_pending=false
		pressured_pending=false
	user_shot_pending=false
	if carrier.team==1:
		assisted_player=null
		last_kicker=null
	elif carrier!=last_kicker:
		last_kicker=carrier
		if carrier!=assisted_player:
			assisted_player=null
	if previous==user and carrier.team!=0:
		career_stats.losses+=1
	if carrier==user and previous!=user and (previous==null or previous.team!=0):
		career_stats.recoveries+=1

func close_touch() -> void:
	user_shot_pending=false
	if pass_pending:
		career_stats.losses+=1
	pass_pending=false
	pressured_pending=false
	last_kicker=null
	assisted_player=null

func complete_career() -> void:
	if result_saved:
		return
	close_touch()
	var report:=PlayerMatchAnalysis.clean(player_match_analysis)
	if not report.is_empty(): career_stats["match_analysis"]=report
	result_saved=Career.finish(career_stats,user.identity.get("role","ST"),score)
	controls.status="Sonuç kaydedildi • Kariyerim" if result_saved else "Kayıt başarısız • Tekrar dene"

func match_resume_snapshot() -> Dictionary:
	var observed:=PlayerMatchAnalysis.clean(player_match_analysis,true)
	var athletes:Array=[]
	for p in players:
		athletes.append({"position":p.position,"velocity":p.velocity,"stamina":p.stamina,"facing":p.facing})
		if p.sprint_recovery_locked: athletes.back()["sprint_recovery_locked"]=true
	var snapshot:Dictionary={"clock":clock,"score":score.duplicate(),"half":half,"on_field":on_field,"sub_at":sub_at,"stats":career_stats.duplicate(true),"athletes":athletes,"ball":ball.position,"velocity":ball.linear_velocity,"spin":ball.spin,"carrier":players.find(carrier),"restart":restart,"spot":spot,"taker":players.find(taker),"wait":wait_time,"restart_dir":restart_dir,"set_piece":{"style":piece_style,"contact":Vector2(piece_contact),"power":piece_power,"yaw":piece_yaw,"pitch":piece_pitch,"engaged":piece_engaged,"idle":piece_idle},"piece_runs":set_piece_runs.save_state(players) if is_instance_valid(set_piece_runs) else {},"width":attack_width.duplicate(),"tempo":attack_tempo.duplicate(),"rng":match_rng.state,"keeper_balance":{"seed":match_rng.seed,"latched":keeper_contact_latched.duplicate(),"index":keeper_contact_index.duplicate()},"tactics":tactic_profiles.duplicate(),"intended":players.find(intended_receiver),"release":players.find(release_player),"receive_window":receive_window,"ground_pass_active":ground_pass_active,"touch_delay":touch_delay,"cooldown":cooldown,"claim_lock":claim_lock,"pass_pending":pass_pending,"pressured_pending":pressured_pending,"last_kicker":players.find(last_kicker),"assisted":players.find(assisted_player),"user_shot_pending":user_shot_pending,"last_pass_distance":last_pass_distance,"pass_awaited":pass_awaited,"last_pass_side":last_pass_side,"flagged":flagged.map(func(p):return players.find(p))}
	if not observed.is_empty(): snapshot.stats["match_analysis"]=observed
	else: snapshot.stats.erase("match_analysis")
	if discipline_yellow_totals[0]+discipline_yellow_totals[1]+discipline_red_totals[0]+discipline_red_totals[1]>0 or user_dismissed:
		snapshot["discipline"]=discipline_snapshot()
	if is_instance_valid(touch_settle_owner) and touch_settle_left>0.0:
		snapshot["touch_settle"]={"owner":players.find(touch_settle_owner),"remaining":touch_settle_left}
	if match_formations.size()==2: snapshot["formation_layout"]=match_formations.duplicate()
	if match_duration_seconds!=MatchDuration.DEFAULT_SECONDS:
		snapshot["match_duration_seconds"]=match_duration_seconds
	if is_instance_valid(carrier) and carrier.is_keeper and carrier.keeper_hands:
		snapshot["keeper_hands"]=true
	# Optional tactical continuation, only for an already prepared short corner.
	# Legacy saves without this slot retain their existing ordinary corner.
	if restart=="Korner" and corner_retry and is_instance_valid(corner_short_receiver):
		snapshot["corner_short_receiver"]=players.find(corner_short_receiver)
	if first_half_added_seconds>0.0 or period_attack_side>=0:
		snapshot["period_clock"]={"first_half_added":first_half_added_seconds,"side":period_attack_side,"deadline":period_attack_deadline,"last_touch":last_touch,"safe_since":period_safe_since,"penalty_team":period_penalty_team,"penalty_wait":period_penalty_wait,"penalty_flight_deadline":period_penalty_flight_deadline}
		if not pending_advantage.is_empty(): snapshot["period_clock"]["advantage"]=pending_advantage.duplicate(true)
		if not period_last_release.is_empty(): snapshot["period_clock"]["release"]=period_last_release.duplicate(true)
		if period_attack_side>=0 and not active_shot.is_empty():
			snapshot["period_clock"]["shot"]=active_shot.duplicate(true)
			snapshot["period_clock"]["shot_actor"]=players.find(shot_actor)
			snapshot["period_clock"]["shot_post_contact"]=shot_post_contact
	# Optional presentation-only sample; older saves need neither key.
	if is_instance_valid(controls):
		snapshot["hud_possession_seconds"]=controls.hud_possession_seconds.duplicate()
		snapshot["hud_possession_start"]=controls.hud_possession_start
	return snapshot

func suspend_match() -> void:
	skip_replay()
	if not career_match or finished:
		leave_match()
		return
	Career.session["resume"]=match_resume_snapshot()
	if not Career.save_resume():
		controls.status="Maç kaydedilemedi • Tekrar dene"
		return
	if not on_field:
		bench_speed(1)
	controls.clear_input()
	SceneLoading.open.call_deferred(get_tree(),"res://career.tscn")

func restore_match() -> void:
	var d:Dictionary=Career.session.get("resume",{})
	if d.is_empty():
		return
	# Duration is locked before any bench/substitute creation, then validated
	# again here so older resumes (no field) always remain 240 active seconds.
	match_duration_seconds=MatchDuration.lock_seconds(4,d,true)
	for athlete in players:
		athlete.stamina_clock_scale=MatchDuration.reference_rate(match_duration_seconds)
	user.stamina_clock_scale=MatchDuration.reference_rate(match_duration_seconds)
	var saved_discipline:Variant=d.get("discipline",{})
	var saved_user_dismissed:bool=saved_discipline is Dictionary and bool(saved_discipline.get("user_dismissed",false))
	if (d.on_field or saved_user_dismissed) and not on_field:
		enter_from_bench()
	clock=d.clock
	score.assign(d.score)
	half=d.half
	sub_at=d.sub_at
	career_stats=Career.events()
	career_stats.merge(d.get("stats",{}),true)
	if match_duration_seconds!=MatchDuration.DEFAULT_SECONDS:
		career_stats["match_duration_seconds"]=match_duration_seconds
		career_stats["real_seconds"]=maxf(0.0,float(career_stats.get("real_seconds",float(career_stats.seconds)*MatchDuration.scale(match_duration_seconds))))
	for i in range(players.size()):
		var p=players[i]
		var a:Dictionary=d.athletes[i]
		p.position=a.position
		p.velocity=a.velocity
		p.stamina=a.stamina
		p.sprint_recovery_locked=bool(a.get("sprint_recovery_locked",p.stamina<=0.09)) and p.stamina<0.22
		p.facing=a.facing
	restore_discipline(saved_discipline)
	reset_ball(d.ball)
	var observed:=PlayerMatchAnalysis.clean(career_stats.get("match_analysis",{}),true)
	player_match_analysis=observed if not observed.is_empty() else PlayerMatchAnalysis.fresh()
	ball.linear_velocity=d.velocity
	ball.spin=d.spin
	carrier=resume_player(int(d.carrier))
	if is_instance_valid(carrier) and carrier.is_keeper:
		carrier.keeper_hands=bool(d.get("keeper_hands",false)) and d.restart==""
	restart=d.restart
	spot=d.spot
	taker=resume_player(int(d.taker))
	corner_retry=false
	corner_short_receiver=null
	if restart=="Korner" and is_instance_valid(taker):
		var short_mate:=resume_player(int(d.get("corner_short_receiver",-1)))
		if is_instance_valid(short_mate) and short_mate.team==taker.team and short_mate!=taker and short_mate!=user and not short_mate.is_keeper:
			corner_short_receiver=short_mate
			corner_retry=true
	wait_time=d.wait
	restart_dir=d.get("restart_dir",flat(spot-taker.position).normalized() if is_instance_valid(taker) else Vector3.FORWARD)
	if restart_dir.is_zero_approx(): restart_dir=Vector3.FORWARD
	reset_set_piece()
	if restart!="" and is_instance_valid(taker) and is_instance_valid(set_piece_runs):
		set_piece_runs.prepare(active_roster,user,taker,taker.team,spot,restart)
	var saved_piece:Dictionary=d.get("set_piece",{})
	if set_piece_active() and not saved_piece.is_empty():
		piece_style=str(saved_piece.get("style",piece_style))
		piece_contact=saved_piece.get("contact",Vector2.ZERO)
		piece_power=clampf(float(saved_piece.get("power",0.62)),0.20,1.0)
		piece_yaw=clampf(float(saved_piece.get("yaw",0.0)),-1.40,1.40)
		piece_pitch=clampf(float(saved_piece.get("pitch",0.0)),-0.40,0.55)
		piece_engaged=bool(saved_piece.get("engaged",false))
		piece_idle=clampf(float(saved_piece.get("idle",18.0)),0.0,18.0)
	if restart=="" and is_instance_valid(set_piece_runs): set_piece_runs.restore_state(players,d.get("piece_runs",{}))
	attack_width.assign(d.width)
	attack_tempo.assign(d.tempo)
	var keeper_resume:Dictionary=d.get("keeper_balance",{})
	if keeper_resume.get("latched",[]) is Array and keeper_resume.get("latched",[]).size()==2 and keeper_resume.get("index",[]) is Array and keeper_resume.get("index",[]).size()==2:
		match_rng.seed=int(keeper_resume.get("seed",match_rng.seed))
		keeper_contact_latched.assign(keeper_resume.latched)
		keeper_contact_index.assign(keeper_resume.index)
	match_rng.state=d.rng
	if d.get("tactics",[]) is Array and d.get("tactics",[]).size()==2:
		# Existing saves may contain an earlier match's tactical profile.
		# Preserve valid snapshots but ignore malformed/unknown keys.
		for side_index in range(2):
			var saved_profile:=str(d.tactics[side_index])
			if TACTICS.has(saved_profile): tactic_profiles[side_index]=saved_profile
	ball.freeze=restart!=""
	intended_receiver=resume_player(int(d.get("intended",-1)))
	release_player=resume_player(int(d.get("release",-1)))
	receive_window=float(d.get("receive_window",0))
	ground_pass_active=bool(d.get("ground_pass_active",false))
	var settling:Dictionary=d.get("touch_settle",{})
	touch_settle_owner=resume_player(int(settling.get("owner",-1)))
	touch_settle_left=clampf(float(settling.get("remaining",0.0)),0.0,TOUCH_SETTLE_TIME) if touch_settle_owner==carrier else 0.0
	touch_delay=float(d.get("touch_delay",0))
	cooldown=float(d.get("cooldown",0.8))
	claim_lock=float(d.get("claim_lock",0))
	pass_pending=bool(d.get("pass_pending",false))
	pressured_pending=bool(d.get("pressured_pending",false))
	last_kicker=resume_player(int(d.get("last_kicker",-1)))
	assisted_player=resume_player(int(d.get("assisted",-1)))
	user_shot_pending=bool(d.get("user_shot_pending",false))
	last_pass_distance=float(d.get("last_pass_distance",0))
	pass_awaited=bool(d.get("pass_awaited",false))
	last_pass_side=int(d.get("last_pass_side",-1))
	flagged.clear()
	for index in d.get("flagged",[]):
		var player:=resume_player(int(index))
		if player!=null: flagged.append(player)
	restore_period_clock(d.get("period_clock",{}))
	update_kit_wear()
	wear_update_at=clock+1.0
	Career.session.erase("resume")

func can_restart_user_move()->bool:
	return restart!="" and is_instance_valid(taker) and is_instance_valid(user) and on_field and not user_dismissed and user!=taker and active_roster.has(user) and not finished

func restart_legal_position(p:CharacterBody3D,requested:Vector3)->Vector3:
	var at:=flat(requested)
	at.x=clampf(at.x,-33.5,33.5)
	at.z=clampf(at.z,-52.0,52.0)
	var origin:=flat(spot)
	var attack:bool=p.team==taker.team
	var side:float=-1.0 if taker.team==0 else 1.0
	if restart=="Santra":
		# Apart from the kicker, both teams must remain in their own half.
		var own_side:float=1.0 if p.team==0 else -1.0
		at.z=own_side*maxf(0.08,at.z*own_side)
	elif restart=="Penaltı":
		if p.is_keeper and not attack:
			at.x=clampf(at.x,-3.45,3.45)
			at.z=side*52.35
			return at
		# Behind the penalty mark and outside the penalty area.
		at.z=side*minf(at.z*side,origin.z*side-0.3)
		if absf(at.x)<20.25 and at.z*side>35.7: at.z=side*35.7
	elif restart=="Aut" and not attack and absf(at.x)<20.25 and at.z*side< -35.7:
		at.z=-side*35.7
	var minimum:=0.95 if attack else (2.0 if restart=="Taç" else 9.15)
	if restart=="Penaltı": minimum=9.15
	var offset:=at-origin
	if offset.length()<minimum:
		var away:=offset.normalized()
		if away.length_squared()<0.1: away=-restart_dir
		at=origin+away*(minimum+0.03)
		at.x=clampf(at.x,-33.5,33.5)
		at.z=clampf(at.z,-52.0,52.0)
		if flat(at-origin).length()<minimum:
			# Boundary-side restarts need an inward legal alternative.
			var inward:Vector3=(-origin).normalized()
			if inward.length_squared()<0.1: inward=-restart_dir
			at=origin+inward*(minimum+0.04)
	if restart=="Santra":
		var own_side:float=1.0 if p.team==0 else -1.0
		at.z=own_side*maxf(0.08,at.z*own_side)
		if not attack and at.length()<9.15: at=at.normalized()*9.18
	if restart=="Penaltı":
		at.z=side*minf(at.z*side,origin.z*side-0.3)
		if absf(at.x)<20.25 and at.z*side>35.7: at.z=side*35.7
		if flat(at-origin).length()<9.15: at.z=origin.z-side*9.18
	return at

func restart_move_step(dt:float)->void:
	if not is_instance_valid(taker) or not ball.freeze: return
	# Resume snapshots already contain actual player positions; reconstruct
	# transient formation anchors from them instead of rewriting career data.
	if restart_anchors.is_empty():
		for p in active_roster: restart_anchors[p]=flat(p.position)
	var origin:=flat(spot)
	var side:float=-1.0 if taker.team==0 else 1.0
	for p in active_roster:
		if p==taker or goal_reaction_members.has(p) or p==miss_reaction: continue
		var attack:bool=p.team==taker.team
		var input:=Vector3.ZERO
		if lan_mode and manual_actor(p):
			input=call("lan_restart_axis",p)
		elif p==user and can_restart_user_move():
			input=controls.camera_pitch_axis(controls.movement())
		elif p!=user:
			var anchor:Vector3=restart_anchors.get(p,flat(p.position))
			var target:=anchor
			# Box lanes remain tied to the same planned airborne destination.
			# The wall holds its position; only free attackers/markers move.
			var wall:bool=not attack and restart=="Serbest vuruş" and absf((anchor-origin).dot(restart_dir)-9.4)<0.8 and absf((anchor-origin).dot(restart_dir.cross(Vector3.UP)))<2.3
			if not wall and not p.is_keeper and p!=corner_short_receiver and restart in ["Korner","Serbest vuruş","Ofsayt"]:
				var lane:int=set_piece_runs.lane_for(p) if is_instance_valid(set_piece_runs) else -1
				if lane>=0 and lane<set_piece_runs.zones.size():
					var zone:Vector3=set_piece_runs.zones[lane]
					target=anchor+(zone-anchor).limit_length(2.6 if attack else 1.5)
				elif attack and anchor.distance_to(origin)<25.0:
					# Check toward a nearby free outlet, not the frozen ball.
					target=anchor+Vector3(signf(anchor.x-origin.x)*1.8,0,side*1.1)
			elif attack and not p.is_keeper and restart in ["Taç","Aut"] and anchor.distance_to(origin)<25.0:
				target=anchor+Vector3(signf(anchor.x-origin.x)*1.5,0,side*1.8)
			target=restart_legal_position(p,target)
			input=(target-flat(p.position)).limit_length(1.0)*0.70
		# Project the desired local motion onto the legal pre-kick region,
		# retaining tangential movement and the normal physical drive path.
		var current:=flat(p.position)
		var requested:=restart_legal_position(p,current+input*2.5)
		var motion:Vector3=(requested-current)/2.5
		p.drive(motion.limit_length(),false,dt)
		# Inertial movement or player collision may cross a legal boundary
		# by centimeters. Correct only the illegal component, never the ball.
		var legal:=restart_legal_position(p,p.position)
		if flat(p.position).distance_to(legal)>0.003:
			var correction:=legal-flat(p.position)
			p.position=Vector3(legal.x,p.position.y,legal.z)
			var normal:=correction.normalized()
			var v:=flat(p.velocity)
			if v.dot(normal)<0.0:
				v-=normal*v.dot(normal)
				p.velocity=Vector3(v.x,p.velocity.y,v.z)

func resume_player(index:int) -> CharacterBody3D:
	return players[index] if index>=0 and index<players.size() and not players[index].discipline_dismissed else null

func leave_match() -> void:
	skip_replay()
	cancel_kick_windup()
	clear_goal_reaction(true)
	if career_match:
		if match_abandoned_by_discipline:
			if Career.abandon(): SceneLoading.open.call_deferred(get_tree(),"res://career.tscn")
			return
		if finished and not result_saved:
			complete_career()
			if not result_saved:
				return
		elif not finished and not Career.abandon():
			controls.status="Kayıt hatası • Tekrar dene"
			return
		SceneLoading.open.call_deferred(get_tree(),"res://career.tscn")
	else:
		SceneLoading.open.call_deferred(get_tree(),"res://entry.tscn" if experimental_first_touch or not test_match_config.is_empty() else "res://creator.tscn")


# Evaluate exactly the existing reckless-rear bands on a confirmed collider
# impact. move_and_slide may already have removed most incoming speed, making
# an actual hard rear collision look harmless by the next ordinary rule tick.
func actual_rear_impact(aggressor:CharacterBody3D,victim:CharacterBody3D,ball_point:Vector3,impact:Dictionary)->bool:
	if aggressor.team==victim.team or aggressor.slide_time>0 or impact.get("victim")!=victim: return false
	var body:=flat(Vector3(impact.body))
	var normal:=flat(Vector3(impact.normal))
	var incoming:=flat(Vector3(impact.actor_velocity))
	var relative:=incoming-flat(Vector3(impact.victim_velocity))
	var facing:=flat(Vector3(impact.victim_facing)).normalized()
	var ball_gap:=flat(Vector3(impact.actor_position)-ball_point).length()
	return body.length()<Balance.FOUL_CONTACT_RADIUS and body.length()>0.01 and normal.dot(body.normalized())>0.50 and incoming.length()>Balance.FOUL_RUN_SPEED and -relative.dot(body.normalized())>Balance.FOUL_RELATIVE_CLOSING and ball_gap>Balance.FOUL_BALL_DISTANCE and incoming.normalized().dot(-body.normalized())>0.65 and body.normalized().dot(facing)<Balance.FOUL_REAR_DOT

# The referee is evaluated first. Legal, close side impacts can disrupt
# the exposed physical ball for either participant in a user-involved duel.
# No proximity-only tackle, guaranteed transfer or referee counter.
func resolve_controlled_shoulder()->bool:
	if restart!="" or not is_instance_valid(carrier) or carrier.is_keeper or ball.freeze or ball.position.y>0.34 or claim_lock>0.0 or carrier.slide_time>0.0 or carrier.header_time>0.0: return false
	if absf(ball.position.x)>HALF_X+Football.RADIUS or absf(ball.position.z)>HALF_Z+Football.RADIUS: return false
	var victim:=carrier
	var frame:=Engine.get_physics_frames()
	for actor in active_roster:
		if actor.team==victim.team or (actor!=user and victim!=user) or actor.is_keeper or actor.duel_motion_frame!=frame or actor.slide_time>0.0 or actor.tackle_time>0.0 or (not ai_challenge.is_empty() and ai_challenge.actor==actor): continue
		for impact in actor.duel_body_contacts:
			if impact.get("victim")!=victim or actual_rear_impact(actor,victim,ball.position,impact): continue
			var response:=ContactFeel.shoulder_response(Vector3(impact.body),Vector3(impact.normal),Vector3(impact.actor_velocity),Vector3(impact.victim_velocity),Vector3(impact.victim_facing),ball.position-Vector3(impact.victim_position),ball.linear_velocity,actor.skill("physical"),victim.skill("physical"),victim.shield_weight)
			if response.is_empty(): continue
			var incoming:=flat(ball.linear_velocity)
			var outgoing:Vector3=response.velocity
			ball.apply_central_impulse((outgoing-incoming)*ball.mass)
			cancel_kick_windup()
			if victim==user: cancel_skill_move("shoulder")
			# Accepted physical shoulder response only: show victim recoil
			# and attacker brace. No new collision, impulse, ownership or clock.
			var shoulder_direction:=flat(Vector3(impact.body)).normalized()
			victim.begin_shoulder_reaction(-shoulder_direction,float(response.force),true)
			actor.begin_shoulder_reaction(shoulder_direction,float(response.force),false)
			carrier=null
			release_player=victim
			intended_receiver=null
			receive_window=0.0
			pass_awaited=false
			ground_pass_active=false
			# Victim's exposed touch rolls free. No attacker boot contact
			# was proved, so the original last-touch team stays authoritative.
			touch_delay=0.10
			skill_move_release_frame=frame
			notice="İkili mücadelede top boşta"
			notice_time=0.6
			if diagnostics_enabled:
				trace_log().event(clock,"controlled_shoulder",ball.position,ball.linear_velocity,last_touch,{"player":victim.jersey_number,"rival":actor.jersey_number,"force":response.force,"requested_v":BoundaryTrace.v3(outgoing)})
			return true
	return false

func resolve_actual_rear_impact()->bool:
	if restart!="" or not is_instance_valid(carrier) or carrier.is_keeper or ball.freeze: return false
	var victim:=carrier
	var frame:=Engine.get_physics_frames()
	for actor in active_roster:
		if actor.team==victim.team or actor.is_keeper or actor.duel_motion_frame!=frame or actor.slide_time>0 or actor.tackle_time>0 or (not ai_challenge.is_empty() and ai_challenge.actor==actor): continue
		for impact in actor.duel_body_contacts:
			if not actual_rear_impact(actor,victim,ball.position,impact): continue
			# No new reach, no new whistle bands, and no claim manipulation.
			# One actual collision is processed, then stop_play ends this phase.
			if career_match and actor==user: career_stats.fouls+=1
			diag_inc("foul_actual_impact",actor.team)
			foul(victim,actor,"reckless_rear",false,false,impact)
			return true
	return false

func reckless_rear_contact(aggressor:CharacterBody3D,victim:CharacterBody3D,ball_point:Vector3)->bool:
	if victim.is_keeper and victim.keeper_hands: return false
	return aggressor.team!=victim.team and aggressor.slide_time<=0 and flat(aggressor.position-victim.position).length()<Balance.FOUL_CONTACT_RADIUS and flat(aggressor.velocity).length()>Balance.FOUL_RUN_SPEED and flat(aggressor.velocity-victim.velocity).dot(victim.facing)>Balance.FOUL_RELATIVE_CLOSING and flat(aggressor.position-ball_point).length()>Balance.FOUL_BALL_DISTANCE and flat(aggressor.velocity).normalized().dot(victim.facing)>0.65 and flat(aggressor.position-victim.position).normalized().dot(victim.facing)<Balance.FOUL_REAR_DOT

# Real telemetry of controlled player's accepted contacts and on-field occupancy.
func analysis_active_tick(delta:float)->void:
	if lan_mode: return
	if not on_field or user_dismissed or not is_instance_valid(user): return
	var role:=str(user.identity.get("role","ST"))
	var phase:=0
	if is_instance_valid(carrier): phase=1 if carrier.team==user.team else -1
	PlayerMatchAnalysis.sample(player_match_analysis,user.position,delta,role,Career.RoleForm.spatial_score(role,user.position,user.home,ball.position,phase,carrier==user))

func analysis_release(p:CharacterBody3D,kind:String,target:Vector3)->void:
	if lan_mode: return
	if p!=user or not on_field or user_dismissed: return
	player_match_analysis.role=str(user.identity.get("role","ST"))
	var minute:=roundi(regulation_clock()/maxf(1.0,float(match_duration_seconds))*90.0)
	PlayerMatchAnalysis.begin(player_match_analysis,kind,ball.position,target,minute)

func analysis_finish(result:String)->void:
	if player_match_analysis.pending!="" and is_instance_valid(ball):
		PlayerMatchAnalysis.finish(player_match_analysis,result,ball.position)

func analysis_control(p:CharacterBody3D)->void:
	if not is_instance_valid(p) or not is_instance_valid(user): return
	if player_match_analysis.pending=="pass":
		analysis_finish("self" if p==user else ("complete" if p.team==user.team else "intercepted"))
	elif player_match_analysis.pending=="shot":
		var result:="blocked" if p.team!=user.team and not p.is_keeper else "control"
		if not player_match_analysis.shots.back().post.is_empty() and result=="control": result="post"
		analysis_finish(result)

func analysis_restart(kind:String)->void:
	if player_match_analysis.pending=="pass":
		analysis_finish("offside" if kind=="Ofsayt" else ("out" if kind in ["Taç","Aut","Korner"] else "interrupted"))
	elif player_match_analysis.pending=="shot":
		analysis_finish("corner" if kind=="Korner" else ("miss" if kind in ["Aut","Taç"] else "interrupted"))

func analysis_report_available()->bool:
	return finished and PlayerMatchAnalysis.has_measurement(player_match_analysis)

func analysis_report()->Dictionary:
	var data:=PlayerMatchAnalysis.clean(player_match_analysis)
	if data.is_empty(): return {}
	var role:=str(user.identity.get("role","ST"))
	var grade:=Career.rating(career_stats,role,signi(score[0]-score[1])) if career_match else 0.0
	var identity:Dictionary=user.identity
	var name:=(str(identity.get("first",""))+" "+str(identity.get("last",""))).strip_edges()
	var team_names:=analysis_team_names.duplicate()
	var report:Dictionary={"data":data,"stats":career_stats.duplicate(true),"role":role,"kind":match_kind,"grade":grade,"career":career_match,"score":score.duplicate(),"name":name,"team_names":team_names,"replay":replay_available(),"replay_title":match_replay.clip_title if replay_available() else ""}
	# Team counters are actual current-session values. A resumed career
	# may lack earlier team counts; never present a partial session as
	# full-match history. Personal analysis remains saved as before.
	report["team_stats"]={"shots":match_shots.duplicate(),"passes":match_passes.duplicate(),"complete":match_pass_completed.duplicate(),"yellow":discipline_yellow_totals.duplicate(),"red":discipline_red_totals.duplicate(),"scope":"Olaylar: son oturum" if analysis_team_partial else "Maç geneli",
		"throws":analysis_team_events.throw_awarded.duplicate(),"corners":analysis_team_events.corner_awarded.duplicate(),"fouls":[analysis_team_events.foul_awarded[1],analysis_team_events.foul_awarded[0]],"offsides":analysis_team_events.offside_calls.duplicate(),"penalties":analysis_team_events.penalties.duplicate()}
	if is_instance_valid(controls) and not analysis_team_partial:
		var shares:Vector2=controls.possession_share()
		if shares.x>=0.0: report.team_stats["possession"]=[roundi(shares.x*100.0),100-roundi(shares.x*100.0)]
	return report

# Account the active physics tick even when a whole-ball crossing ends it
# before movement. Keep the existing career seconds/stamina formulas intact.
func record_career_active_tick(delta:float)->void:
	if not career_match or not on_field:
		return
	career_stats.seconds+=MatchDuration.reference_clock(delta,match_duration_seconds)
	if match_duration_seconds!=MatchDuration.DEFAULT_SECONDS:
		career_stats["real_seconds"]=float(career_stats.get("real_seconds",0.0))+delta
	career_stats.distance+=flat(user.velocity).length()*delta
	career_stats.stamina_sum=float(career_stats.get("stamina_sum",0.0))+user.stamina
	career_stats.stamina_samples=int(career_stats.get("stamina_samples",0))+1
	# Actual on-pitch role evidence, weighted by normalized active time.
	var phase:=0
	if is_instance_valid(carrier): phase=1 if carrier.team==user.team else -1
	Career.RoleForm.sample(career_stats,str(user.identity.get("role","ST")),user.position,user.home,ball.position,phase,MatchDuration.reference_clock(delta,match_duration_seconds),carrier==user)

# Keep physical/replay/AI time monotonic. A first-half attack's extra
# time is excluded from the second-half regulation clock and its deadline.
const PERIOD_ATTACK_MAX_REFERENCE:=6.0
var first_half_added_seconds:=0.0
var period_attack_side:=-1
var period_attack_deadline:=0.0
var period_safe_since:=-1.0
var period_penalty_team:=-1
var period_penalty_wait:=0.0
var period_penalty_flight_deadline:=0.0
var period_last_release:Dictionary={}

func period_limit()->float:
	return float(match_duration_seconds)+first_half_added_seconds if half else float(match_duration_seconds)*0.5

func regulation_clock()->float:
	if not half and period_attack_side>=0: return minf(clock,float(match_duration_seconds)*0.5)
	return clampf(clock-first_half_added_seconds,0.0,float(match_duration_seconds))

func period_attack_cap()->float:
	return PERIOD_ATTACK_MAX_REFERENCE*MatchDuration.scale(match_duration_seconds)

func match_clock_text()->String:
	if period_attack_side>=0 and not finished:
		var extra:=maxi(0,floori((clock-period_limit())*5400.0/float(match_duration_seconds)))
		return "%d+%d:%02d"%[90 if half else 45,extra/60,extra%60]
	var displayed:=clampi(roundi(regulation_clock()*5400.0/float(match_duration_seconds)),0,5400)
	return "%02d:%02d"%[displayed/60,displayed%60]

func period_penalty_flight_cap()->float:
	return 2.5*MatchDuration.scale(match_duration_seconds)

func period_reset_attack()->void:
	period_attack_side=-1
	period_attack_deadline=0.0
	period_safe_since=-1.0
	period_penalty_team=-1
	period_penalty_wait=0.0
	period_penalty_flight_deadline=0.0

func dangerous_attack_position(team:int,position:Vector3)->bool:
	var depth:float=position.z*(-1.0 if team==0 else 1.0)
	return (depth>=25.0 and absf(position.x)<20.0) or (depth>=34.0 and absf(position.x)<=HALF_X+Football.RADIUS)

func period_release_velocity(team:int,kind:String)->Vector3:
	if int(period_last_release.get("team",-1))==team and str(period_last_release.get("kind",""))==kind and int(period_last_release.get("frame",-1))==Engine.get_physics_frames() and clock-float(period_last_release.get("clock",-100.0))<=0.025:
		return period_last_release.velocity
	return ball.linear_velocity

func threatening_shot_in_flight(team:int)->bool:
	if active_shot.is_empty() or int(active_shot.get("team",-1))!=team: return false
	var side:float=-1.0 if team==0 else 1.0
	var goal_dir:=flat(Vector3(0,0,side*52.5)-ball.position).normalized()
	var actual_velocity:=period_release_velocity(team,"shot")
	var velocity:=flat(actual_velocity)
	# Keep an actual shot travelling toward the goal, including a curling
	# ball or whole-ball crossing. A stalled or backward rebound is not a shot.
	if velocity.z*side<=2.0: return false
	if ball.position.z*side>=51.6: return absf(ball.position.x)<8.0
	if velocity.normalized().dot(goal_dir)>0.80: return true
	if ball.position.y>0.25 or absf(ball.spin)>2.0:
		var point:=forecast_crossing(ball.position,actual_velocity,side*52.5)
		return point.is_finite() and absf(point.x)<5.0
	return false

func period_progressive(team:int,position:Vector3,velocity:Vector3)->bool:
	var side:float=-1.0 if team==0 else 1.0
	var depth:=position.z*side
	if depth<12.0 or absf(position.x)>29.0: return false
	var planar:=flat(velocity)
	var goalward:=flat(Vector3(0,0,side*52.5)-position).normalized()
	return planar.z*side>2.2 and planar.normalized().dot(goalward)>0.52 and (depth>=18.0 or planar.length()>4.2)

func period_dangerous_delivery(team:int,target:Vector3,origin:Vector3=Vector3.INF)->bool:
	if not target.is_finite() or not dangerous_attack_position(team,target): return false
	var source:=ball.position if not origin.is_finite() else origin
	var side:float=-1.0 if team==0 else 1.0
	# A cutback to the penalty spot is still dangerous; a safe back-pass
	# out of the attacking third is not a renewable attack.
	return source.z*side>=12.0 and ((target.z-source.z)*side>1.0 or (target.z*side>=35.0 and absf(target.x)<16.0))

func period_pending_attack(team:int)->bool:
	if pending_kick.is_empty(): return false
	var actor:CharacterBody3D=pending_kick.get("actor")
	if not is_instance_valid(actor) or actor.team!=team or not kick_windup_valid(actor,pending_kick.kind,bool(pending_kick.get("loose",false))): return false
	var target:Vector3=pending_kick.target
	var side:float=-1.0 if team==0 else 1.0
	if pending_kick.kind=="shot":
		return ball.position.z*side>8.0 and flat(target-ball.position).normalized().dot(flat(Vector3(0,0,side*52.5)-ball.position).normalized())>0.70
	return period_dangerous_delivery(team,target)

func period_input_attack(team:int)->bool:
	# The whistle runs before normal dispatch; recognise the real released
	# input or currently held charge, without executing or synthesising it.
	if not is_instance_valid(carrier) or carrier.team!=team or carrier!=user or not on_field or flat(carrier.position-ball.position).length()>1.10: return false
	var side:float=-1.0 if team==0 else 1.0
	if ball.position.z*side<12.0: return false
	for i in controls.actions.size():
		var action:String=controls.actions[i]
		if action not in ["ŞUT","ORTA","ARA PAS","LOB"]: continue
		var direction:Vector3=flat(controls.kick_heading(i))
		if direction.length()<0.12: direction=carrier.facing
		if action=="ŞUT":
			if direction.normalized().dot(flat(Vector3(0,0,side*52.5)-ball.position).normalized())>0.64: return true
		elif direction.normalized().z*side>0.30 or dangerous_attack_position(team,ball.position):
			return true
	return (controls.shot_finger!=-1 or controls.cross_id!=-1) and dangerous_attack_position(team,ball.position)

func period_delivery_threat(team:int)->bool:
	if not pass_awaited or last_pass_side!=team: return false
	var v:=period_release_velocity(team,"pass")
	if flat(v).length()<=0.65 and ball.position.y<=0.48: return false
	var side:float=-1.0 if team==0 else 1.0
	var target:=Vector3.INF
	if (ground_pass_active or aerial_route_active) and route_receive_target.is_finite() and route_receive_remaining>0.0: target=route_receive_target
	elif int(period_last_release.get("team",-1))==team and str(period_last_release.get("kind",""))=="pass":
		target=period_last_release.target
	elif is_instance_valid(intended_receiver) and intended_receiver.team==team: target=intended_receiver.position
	if period_dangerous_delivery(team,target) and flat(target-ball.position).normalized().dot(flat(v).normalized())>0.10: return true
	if target.is_finite() and target.z*side<25.0 and v.z*side< -0.75: return false
	if dangerous_attack_position(team,ball.position):
		return v.z*side>0.45 or (absf(ball.position.x)>9.0 and v.x*ball.position.x< -2.0)
	return period_progressive(team,ball.position,v) and target.is_finite() and target.z*side>25.0

func period_loose_threat(team:int,continuing:bool)->bool:
	if not dangerous_attack_position(team,ball.position): return false
	var moving:=flat(ball.linear_velocity).length()>0.65 or ball.position.y>0.48
	var recent_shot:=int(shot_summary.get("team",-1))==team and clock-float(shot_summary.get("clock",-100.0))<2.0 and str(shot_summary.get("result","")) in ["save","post","blocked"]
	if not continuing and not recent_shot: return false
	if not continuing and not moving: return false
	for p in active_roster:
		if p.team==team and not p.is_keeper and receive_eligible(p) and flat(p.position-ball.position).length()<(2.8 if moving else 1.0):
			return true
	return false

func live_attack_threat(team:int,continuing:bool=false)->bool:
	if team not in [0,1] or restart!="" or ball.freeze or finished: return false
	if is_instance_valid(carrier):
		if carrier.team!=team or carrier.is_keeper or flat(carrier.position-ball.position).length()>1.80: return false
		if period_pending_attack(team) or period_input_attack(team): return true
		return dangerous_attack_position(team,ball.position) or dangerous_attack_position(team,carrier.position) or period_progressive(team,carrier.position,carrier.velocity)
	if threatening_shot_in_flight(team) or period_pending_attack(team): return true
	# An acknowledged pass that is safely recycling backwards is not a
	# loose rebound merely because its original kicker is still close.
	if pass_awaited and last_pass_side==team: return period_delivery_threat(team)
	return period_loose_threat(team,continuing)

func attacking_side_at_whistle()->int:
	if is_instance_valid(carrier):
		return carrier.team if live_attack_threat(carrier.team) else -1
	if not active_shot.is_empty():
		var team:=int(active_shot.get("team",-1))
		if team in [0,1] and live_attack_threat(team): return team
	if pass_awaited and last_pass_side in [0,1] and live_attack_threat(last_pass_side): return last_pass_side
	if not pending_kick.is_empty():
		var actor:CharacterBody3D=pending_kick.get("actor")
		if is_instance_valid(actor) and live_attack_threat(actor.team): return actor.team
	var rebound_team:=int(shot_summary.get("team",-1))
	if rebound_team in [0,1] and period_loose_threat(rebound_team,false): return rebound_team
	return -1

func period_safe_phase(team:int)->bool:
	if not is_instance_valid(carrier) or carrier.team!=team: return false
	if period_pending_attack(team) or period_input_attack(team): return false
	var side:float=-1.0 if team==0 else 1.0
	var depth:=carrier.position.z*side
	# Inside the box a controlled player can shoot on the next touch.
	# Outside, stationary possession or sustained retreat is a safe phase.
	if flat(carrier.velocity).z*side< -1.8: return true
	if depth>=36.0 and absf(carrier.position.x)<20.0: return false
	return flat(carrier.velocity).length()<0.85 or (flat(carrier.velocity).z*side<0.35 and absf(carrier.position.x)>22.0)

func period_recall_advantage()->void:
	if pending_advantage.is_empty(): return
	var team:int=pending_advantage.team
	var origin:Vector3=pending_advantage.spot
	pending_advantage.clear()
	referee_event({"event":"advantage_recalled","team":team,"clock":clock})
	stop_play("Serbest vuruş",team,origin)

# Ordinary restart clocks do not run. A penalty awarded before the whistle
# must be completed, with only one kick and no second attacking phase.
func period_restart_step(dt:float)->bool:
	if clock<period_limit(): return false
	if restart!="Penaltı":
		finish_current_period()
		return true
	if period_penalty_team<0:
		if not is_instance_valid(taker):
			finish_current_period()
			return true
		period_penalty_team=taker.team
		period_attack_side=taker.team
		period_penalty_wait=6.0*MatchDuration.scale(match_duration_seconds)
		period_penalty_flight_deadline=0.0
	period_penalty_wait=maxf(0.0,period_penalty_wait-dt)
	if period_penalty_wait<=0.0: wait_time=minf(wait_time,-4.1)
	return false

func period_penalty_flight_step(dt:float)->bool:
	if period_penalty_team<0: return false
	if period_penalty_flight_deadline<=0.0: period_penalty_flight_deadline=clock+period_penalty_flight_cap()
	var side:float=-1.0 if period_penalty_team==0 else 1.0
	var keeper:=team_keeper(1-period_penalty_team)
	# Only real goalkeeping and the already struck ball continue. No
	# rebound attacker, repeat kick or new free-play possession.
	if is_instance_valid(keeper): keeper_step(keeper,-side,dt)
	boundary()
	if restart!="" or is_instance_valid(carrier) or clock>=period_penalty_flight_deadline or (flat(ball.linear_velocity).z*side<=0.45 and ball.position.y<0.55):
		finish_current_period()
		return true
	controls.hud="%s   %d - %d"%[match_clock_text(),score[0],score[1]]
	camera_step(dt)
	return true

func finish_current_period()->void:
	var regulation_end:=period_limit()
	if not half:
		# Ordinary fractional overshoot of a single physics tick is not
		# additional time. Real extra active seconds remain accounted for.
		var overshoot:=maxf(0.0,clock-regulation_end)
		first_half_added_seconds=overshoot if period_attack_side>=0 or overshoot>0.05 else 0.0
		period_reset_attack()
		half=true
		for athlete in active_roster: athlete.halftime_recovery()
		stop_play("Santra",1,Vector3.ZERO)
		controls.hud="45:00   %d - %d"%score
		controls.status="İkinci yarı"
		show_half_briefing()
	else:
		period_reset_attack()
		controls.hud="90:00   %d - %d"%score
		finish_at_fulltime()

# A small optional non-modal row, outside the movement/action controls.
# It never changes the restart wait, the clock, team AI or LAN state.
func half_briefing_deadline()->float:
	return float(match_duration_seconds)*0.5+first_half_added_seconds+8.0

func hide_half_briefing()->void:
	if is_instance_valid(half_briefing):
		half_briefing.hide()
		half_briefing.queue_free()
	half_briefing=null

func answer_half_briefing(choice:String)->void:
	if not career_match or lan_mode or not half or not on_field or finished or clock>half_briefing_deadline(): return
	if Career.choose_half_briefing(choice,career_stats,score):
		controls.status="İkinci yarı • "+("Talimat atlandı" if choice=="skip" else "Saha hedefi kaydedildi")
		hide_half_briefing()

func show_half_briefing()->void:
	if not career_match or lan_mode or not on_field or not half or finished or not Career.can_half_briefing(score) or is_instance_valid(half_briefing): return
	var panel:=PanelContainer.new()
	panel.name="HalfBriefing"
	var style:=StyleBoxFlat.new()
	style.bg_color=Color("#152c40ed")
	style.border_color=Color("#537f91")
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left=8; style.content_margin_right=8
	style.content_margin_top=5; style.content_margin_bottom=5
	panel.add_theme_stylebox_override("panel",style)
	controls.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	panel.offset_left=-218; panel.offset_right=218
	panel.offset_top=130; panel.offset_bottom=186
	var column:=VBoxContainer.new()
	panel.add_child(column)
	var title:=Label.new()
	title.text="DEVRE ARASI • İSTEĞE BAĞLI SAHA HEDEFİ"
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size",14)
	column.add_child(title)
	var row:=HBoxContainer.new()
	row.alignment=BoxContainer.ALIGNMENT_CENTER
	column.add_child(row)
	for choice in [["team","3 pas • %75"],["star","2 katkı"],["honest","2 katkı • faulsüz"],["skip","Atla"]]:
		var action:=Button.new()
		action.name="HalfChoice_"+choice[0]
		action.text=choice[1]
		action.custom_minimum_size=Vector2(98,34)
		action.pressed.connect(answer_half_briefing.bind(choice[0]))
		row.add_child(action)
	half_briefing=panel

func period_clock_step(allow_new_attack:bool)->bool:
	if clock<period_limit(): return false
	if restart!="": return period_restart_step(0.0)
	# Resolve actual pending advantage before a whistle can erase it. A
	# recalled ordinary free kick is classified, not taken after expiry.
	if not pending_advantage.is_empty() and advantage_step():
		finish_current_period()
		return true
	if period_attack_side>=0:
		if clock>=period_attack_deadline:
			period_recall_advantage()
			finish_current_period()
			return true
		if not live_attack_threat(period_attack_side,true):
			if not pending_advantage.is_empty() and int(pending_advantage.team)==period_attack_side: return false
			finish_current_period()
			return true
		if period_safe_phase(period_attack_side) and pending_advantage.is_empty():
			if period_safe_since<0.0: period_safe_since=clock
			if clock-period_safe_since>=0.75*MatchDuration.scale(match_duration_seconds):
				finish_current_period()
				return true
		else: period_safe_since=-1.0
		return false
	if allow_new_attack:
		var team:=attacking_side_at_whistle()
		if team<0 and not pending_advantage.is_empty(): team=int(pending_advantage.team)
		if team>=0:
			period_attack_side=team
			period_attack_deadline=period_limit()+period_attack_cap()
			period_safe_since=-1.0
			if clock<period_attack_deadline: return false
	period_recall_advantage()
	finish_current_period()
	return true

func restore_period_clock(raw:Variant)->void:
	first_half_added_seconds=0.0
	period_reset_attack()
	if not raw is Dictionary: return
	if half:
		first_half_added_seconds=clampf(float(raw.get("first_half_added",0.0)),0.0,period_attack_cap()+period_penalty_flight_cap()+0.05)
	var team:=int(raw.get("side",-1))
	if team not in [0,1] or clock+0.001<period_limit(): return
	period_attack_side=team
	period_attack_deadline=clampf(float(raw.get("deadline",period_limit())),period_limit(),period_limit()+period_attack_cap())
	last_touch=clampi(int(raw.get("last_touch",team)),0,1)
	period_safe_since=clampf(float(raw.get("safe_since",-1.0)),-1.0,clock)
	var penalty_team:=int(raw.get("penalty_team",-1))
	if penalty_team==team:
		period_penalty_team=penalty_team
		period_penalty_wait=clampf(float(raw.get("penalty_wait",0.0)),0.0,6.0*MatchDuration.scale(match_duration_seconds))
		period_penalty_flight_deadline=clampf(float(raw.get("penalty_flight_deadline",0.0)),0.0,clock+period_penalty_flight_cap())
	var advantage:Variant=raw.get("advantage",{})
	if advantage is Dictionary and int(advantage.get("team",-1))==team and advantage.get("spot") is Vector3 and Vector3(advantage.spot).is_finite():
		pending_advantage={"team":team,"spot":advantage.spot,"deadline":clampf(float(advantage.get("deadline",clock)),clock,clock+1.25)}
	var release:Variant=raw.get("release",{})
	if release is Dictionary and int(release.get("team",-1))==team and str(release.get("kind","")) in ["pass","shot"] and release.get("target") is Vector3 and Vector3(release.target).is_finite() and release.get("velocity") is Vector3 and Vector3(release.velocity).is_finite():
		period_last_release=release.duplicate(true)
		# A resumed ball already has its saved real velocity, not an
		# outstanding PhysicsServer impulse from the previous process.
		period_last_release["frame"]=-1
	var saved_shot:Variant=raw.get("shot",{})
	if saved_shot is Dictionary and int(saved_shot.get("team",-1))==team and saved_shot.has("serial") and saved_shot.has("clock") and saved_shot.has("quality") and saved_shot.has("speed_kmh") and saved_shot.has("distance_m") and saved_shot.has("style") and saved_shot.has("spin"):
		active_shot=saved_shot.duplicate(true)
		shot_serial=maxi(shot_serial,int(active_shot.serial))
		shot_actor=resume_player(int(raw.get("shot_actor",-1)))
		shot_post_contact=bool(raw.get("shot_post_contact",false))

# Shared final-whistle path: a valid boundary event at expiry is classified
# first, but the game must not wait for (or execute) a new restart afterwards.
func finish_at_fulltime()->void:
	finish_pass_observation("fulltime")
	cancel_kick_windup()
	clear_goal_reaction(true)
	if finished:
		return
	if rate!=1 and not on_field: bench_speed(1)
	if is_instance_valid(speed_button): speed_button.hide()
	finished=true
	ball.freeze=true
	if controls.telemetry_enabled: controls.device_match_finished()
	finish_shot_contact("interrupted")
	analysis_finish("interrupted")
	update_match_atmosphere()
	controls.status="Maç bitti • PAS veya R: yeniden"
	if career_match:
		complete_career()

func replay_running()->bool:
	return is_instance_valid(match_replay) and match_replay.active

func replay_available()->bool:
	if not is_instance_valid(match_replay) or replay_running() or rate!=1: return false
	return (finished or restart!="") and match_replay.available(clock,finished)

func record_replay_event(title:String)->void:
	if not is_instance_valid(match_replay): return
	# Preserve event time and real shot telemetry now, not whichever shot
	# later happens to be in the live HUD. A goal without a recorded kick
	# has only event time: do not fabricate a speed or shooter.
	var context:Dictionary={"time":match_clock_text()}
	if not active_shot.is_empty():
		context["distance_m"]=active_shot.distance_m
		context["speed_kmh"]=active_shot.speed_kmh
		context["team"]=active_shot.team
		context["style"]=str(active_shot.get("style",""))
		if is_instance_valid(shot_actor):
			context["actor_index"]=players.find(shot_actor)
			var name:=(str(shot_actor.identity.get("first",""))+" "+str(shot_actor.identity.get("last",""))).strip_edges()
			context["actor_name"]=name if not name.is_empty() else "No %d"%shot_actor.jersey_number
	if title=="GOL":
		var attack:=0 if ball.position.z<0.0 else 1
		context["team"]=attack
		if not active_shot.is_empty() and int(active_shot.team)!=attack:
			context.erase("distance_m")
			context.erase("speed_kmh")
			context.erase("actor_index")
			context.erase("actor_name")
			context.erase("style")
	match_replay.mark_event(title,clock,players,referee,ball,context)

func start_replay()->bool:
	if not replay_available(): return false
	clear_close_detail()
	# Opt-in only. A replay requested during a natural stoppage preserves
	# its existing wait timer and resumes it after playback or skip.
	var budget:=4.0
	var live_nodes:Array=[]
	for p in players: live_nodes.append(p)
	if not live_nodes.has(user): live_nodes.append(user)
	live_nodes.append_array([referee,ball,landing_indicator,set_piece_guide,set_piece_runs])
	if not match_replay.start_playback(clock,camera,ball,live_nodes,budget,finished): return false
	for net in presentation_goal_nets:
		if is_instance_valid(net): net.call("clear_impact")
	controls.clear_input()
	return true

func skip_replay()->void:
	if replay_running(): match_replay.stop_playback()

func _physics_process(delta:float)->void:
	if match_exit_pending or pause_owns_tree: return
	# Only this callback's wall-time is attributed to scripts. Godot's
	# engine-wide process/physics monitors and presentation intervals are
	# reported separately; this is not a GPU timestamp.
	var probe:RefCounted=controls.device_probe if is_instance_valid(controls) and controls.telemetry_enabled and not controls.device_focus_lost and not controls.device_paused and not finished and not replay_running() else null
	var bench_active:=rate>1 and not on_field and not finished and not replay_running()
	if probe==null and not bench_active:
		_physics_work(delta)
		return
	var prior:=Player.measure_animation_work
	measure_team_work=probe!=null
	Player.measure_animation_work=measure_team_work
	team_work_us=0
	Player.animation_work_us=0
	Player.animation_work_calls=0
	var actual_rate:=bench_effective_rate
	var start:=Time.get_ticks_usec()
	_physics_work(delta)
	var elapsed:=Time.get_ticks_usec()-start
	var pose_elapsed:=Player.animation_work_us
	var pose_calls:=Player.animation_work_calls
	Player.measure_animation_work=prior
	measure_team_work=false
	if bench_active and rate>1 and not on_field:
		bench_governor.record_tick(delta,elapsed)
	if probe!=null and not probe.completed:
		probe.script_tick(actual_rate,delta,elapsed,team_work_us,pose_elapsed,pose_calls)
func _physics_work(delta:float)->void:
	if is_instance_valid(half_briefing) and (finished or clock>half_briefing_deadline()): hide_half_briefing()
	if replay_running():
		if (restart=="" and not finished) or not controls.actions.is_empty():
			skip_replay()
		else:
			match_replay.update_playback(delta)
			return # opt-in; game-state and restart timer deliberately unchanged
	update_match_atmosphere()
	if finished:
		sounds.set_stoppage(true)
		sounds.stop_footsteps()
		if career_match:
			if controls.actions.has("PAS") or controls.actions.has("SERT PAS") or controls.actions.has("RESET"):
				leave_match()
			controls.clear_actions()
			return
		if controls.actions.has("RESET") or controls.actions.has("PAS") or controls.actions.has("SERT PAS"):
			if is_instance_valid(match_replay): match_replay.clear_history(true)
			player_match_analysis=PlayerMatchAnalysis.fresh()
			match_shots.assign([0,0])
			match_passes.assign([0,0])
			match_pass_completed.assign([0,0])
			for key in analysis_team_events: analysis_team_events[key]=[0,0]
			score = [0,0]
			reset_match_discipline()
			clock = 0
			first_half_added_seconds=0.0
			period_reset_attack()
			shot_summary.clear()
			active_shot.clear()
			wear_update_at=0.0
			half=false
			finished = false
			stop_play("Santra",0,Vector3.ZERO)
		controls.clear_actions()
		return
	if restart!="":
		if period_restart_step(delta): return
		sounds.set_stoppage(true)
		sounds.stop_footsteps()
		for resting in active_roster:
			if resting!=taker and not resting.is_keeper and resting.stamina<0.22 and not goal_reaction_members.has(resting) and resting!=miss_reaction:
				resting.rest_pose()
		advance_goal_reaction(delta)
		if is_instance_valid(miss_reaction):
			if miss_reaction==user and controls.movement().length()>0.12:
				miss_reaction.cancel_celebration()
			else:
				miss_reaction.celebration_step(delta)
			if miss_reaction.celebration_style=="": miss_reaction=null
		restart_move_step(delta)
		piece_preview(delta)
		resume_play(delta)
		return
	sounds.set_stoppage(false)
	sounds.set_listener(user.position)
	clock += delta
	analysis_active_tick(delta)
	if is_instance_valid(match_replay): match_replay.capture(clock,players,referee,ball)
	# Physics integration may already have carried the entire ball across a
	# line before this tick. End play BEFORE a new claim, foul, offside or AI
	# kick can overwrite last_touch or replace the authoritative restart.
	if absf(ball.position.x)>HALF_X+Football.RADIUS or absf(ball.position.z)>HALF_Z+Football.RADIUS:
		record_career_active_tick(delta)
		boundary()
		# Keep the authoritative crossing classification visible for the
		# ordinary first-half boundary tick. The restart gate whistles
		# before another ball can be kicked on the next physics tick.
		if clock>=period_limit() and (half or period_attack_side>=0):
			finish_current_period()
		return
	if clock>=wear_update_at:
		update_kit_wear()
		wear_update_at=clock+1.0
	if not active_shot.is_empty() and clock-float(active_shot.clock)>8.0:
		finish_shot_contact("control")
	if is_instance_valid(landing_indicator):
		if (ground_pass_active or aerial_route_active) and pass_awaited and carrier==null and route_receive_remaining>0.08 and route_receive_target.is_finite() and (intended_receiver==user or (release_player==user and is_instance_valid(intended_receiver))):
			landing_indicator.show_receive(route_receive_target,route_receive_remaining)
		else:
			landing_indicator.update_ball(ball,delta)
	if career_match:
		if not on_field and not user_dismissed and regulation_clock()>=sub_at+clampf(float(score[0]-score[1])*8.0,-16.0,16.0)*MatchDuration.scale(match_duration_seconds):
			enter_from_bench()
		# Career seconds retain their historical 240-equivalent meaning,
		# preserving XP, rating, injury and minute display formulas.
		record_career_active_tick(delta)
	if period_penalty_flight_step(delta): return
	if period_clock_step(true): return
	# Only visual gaze follows the real ball; physical player facing and
	# competitive AI decisions are still controlled by drive/team_step.
	for athlete in active_roster:
		athlete.visual_attention_target=ball.position if athlete!=carrier else Vector3.INF
		athlete.visual_dribble_target=ball.position if athlete==carrier else Vector3.INF
	referee.drive((flat(ball.position-referee.position)+Vector3(7,0,5)).limit_length(),false,delta)
	cooldown = maxf(0,cooldown-delta)
	notice_time = maxf(0,notice_time-delta)
	var projected:Vector3=controls.camera_pitch_axis(controls.movement())
	var axis:=Vector2(projected.x,projected.z)
	if lan_mode:
		call("lan_drive_both",delta)
		if restart!="": return
	elif on_field:
		var manual := Vector3(axis.x,0,axis.y)
		user.charge_pose=(maxf(0.85,controls.shot_hold) if controls.style=="GÜÇ" else controls.shot_hold) if controls.shot_finger!=-1 and carrier==user else 0.0
		if controls.cross_id!=-1 and carrier==user:
			user.charge_pose=maxf(0.18,controls.cross_hold)
		var sprinting:bool=controls.sprint or Input.is_physical_key_pressed(KEY_SHIFT)
		skill_move_cooldown=maxf(0.0,skill_move_cooldown-delta)
		feint_cooldown=maxf(0.0,feint_cooldown-delta)
		feint_time=maxf(0.0,feint_time-delta)
		# A normal joystick turn is governed by the physical carry profile.
		# Only pressing ÇALIM starts the authored, measured skill action.
		# No random hidden turn impulse or visual-only rival defeat.
		previous_manual=manual
		var challenger:CharacterBody3D=null
		if carrier==user and skill_move.is_empty() and skill_exit.is_empty() and not sprinting and manual.length()<0.22 and flat(user.velocity).length()<2.4:
			var nearest_sq:=2.25
			for rival in active_roster:
				if rival.team==user.team: continue
				var dist:=flat(rival.position-user.position).length_squared()
				if dist<nearest_sq:
					challenger=rival
					nearest_sq=dist
		user.protect_from(challenger,ball.position)
		if carrier==user or carrier==null or carrier.team!=user.team: user.signal_time=0
		if pass_awaited:
			prepare_arriving_receiver(user)
		var chasing:bool=controls.chasing_ball()
		var motion:=chase_direction(manual) if chasing else reception_direction(manual)
		motion=skill_motion(user,motion,delta)
		user.drive(motion if chasing else press_direction(motion),sprinting or (chasing and manual.length()<=0.12) or (not chasing and reception_sprint(manual,motion)),delta)
		if sounds.footsteps_actor(user,delta):
			var turf_load:=maxf(user.locomotion.brake,smoothstep(4.5,7.4,user.locomotion.last_speed)*0.60)
			var foot_side:=1.0 if sounds.step_contact_foot==0 else -1.0
			turf_feedback.strike(user.position+user.facing.cross(Vector3.UP)*foot_side*0.12,user.facing,turf_load)
		resolve_header(user)
		if restart!="": return
		if user.slide_time>0 and not user.slide_resolved:
			resolve_user_tackle(true,user.slide_direction)
			if restart!="":
				return
	else:
		sounds.stop_footsteps()
		controls.clear_actions()
	shot_charge = controls.shot_power
	if carrier!=null:
		for q in active_roster:
			if (ai_challenge.is_empty() or ai_challenge.actor!=q) and reckless_rear_contact(q,carrier,ball.position):
				if career_match and q==user:
					career_stats.fouls+=1
				foul(carrier,q,"reckless_rear",false,false)
				return
	var previous_carrier:=carrier
	advance_skill_move(delta)
	sample_central_shot_probe(delta)
	update_carrier(delta)
	if restart!="": return
	record_central_shot_claim(previous_carrier)
	if carrier!=null:
		if offside_contact(carrier,"control"): return
		flagged.clear()
	record_control(previous_carrier)
	if advantage_step(): return
	if period_attack_side>=0 and period_clock_step(false): return
	if clock<period_limit() or period_attack_side>=0: advance_kick_windup()
	else: cancel_kick_windup()
	try_queued_kick(delta)
	if user.is_keeper: advance_manual_keeper_save(delta)
	if lan_mode:
		call("lan_actions_both")
		if restart!="": return
	var device_action_index:=0
	for action_index in range(controls.actions.size()):
		var action:String=controls.actions[action_index]
		if controls.telemetry_enabled:
			controls.device_action_read(device_action_index,action)
			device_action_index+=1
		match action:
			"ÇALIM":
				begin_skill_move(controls.kick_heading(action_index))
			"ŞUT","KURTAR":
				if can_request_header(user) and manual_air_shot_style(user) not in ["VOLE","YARIM VOLE","RÖVEŞATA"]:
					var input_heading:Vector3=controls.kick_heading(action_index)
					var heading:=flat(input_heading).normalized() if input_heading.length()>0.12 else flat(Vector3(0,0,-52.5)-user.position).normalized()
					user.begin_header(heading,ball.position,ball.linear_velocity)
					continue
				if user.is_keeper and (action=="KURTAR" or (carrier!=user and ball.linear_velocity.z>2.0)):
					request_manual_keeper_save(axis.x)
					advance_manual_keeper_save(0.0)
					continue
				if defense_active() or action=="KURTAR":
					continue
				if carrier==null or carrier==user or (not pending_kick.is_empty() and pending_kick.receiver==user):
					var shot_axis:Vector3=controls.kick_heading(action_index)
					queue_user_kick("ŞUT",shot_axis,controls.kick_power(action_index,action),controls.kick_style(action_index) if controls.has_method("kick_style") else "__CURRENT__")
				elif carrier.team==0:
					request=1.25
					through_request=false
					cross_request=false
					user.ask_ball(through_request)
					notice="Pas istedin"
					notice_time=1.0
			"MÜDAHALE","KAY":
				if action=="MÜDAHALE" and can_request_header(user):
					user.begin_header(Vector3(axis.x,0,-1),ball.position,ball.linear_velocity)
					continue
				begin_user_tackle(action=="KAY",Vector3(axis.x,0,axis.y))
				if restart!="":
					controls.clear_actions()
					return
			"İSTE":
				if is_instance_valid(carrier) and carrier!=user and carrier.team==user.team:
					request=1.25
					through_request=false
					cross_request=false
					user.ask_ball(false)
					notice="Pas istedin"
					notice_time=1.0
			"PAS","SERT PAS","ARA PAS","LOB","ORTA","ORTA İSTE":
				if carrier!=null and carrier!=user and carrier.team==0 and (pending_kick.is_empty() or pending_kick.receiver!=user):
					cross_request=action in ["ORTA","ORTA İSTE","LOB"]
					request=2.0 if cross_request else 1.25
					through_request=action=="ARA PAS"
					user.ask_ball(through_request or cross_request)
					notice="Orta istedin" if cross_request else "Pas istedin"
					notice_time=1
				elif action!="ORTA İSTE" and not defense_active():
					var aim_axis:Vector3=controls.kick_heading(action_index)
					queue_user_kick(action,aim_axis,controls.kick_power(action_index,action),controls.kick_style(action_index) if controls.has_method("kick_style") else "__CURRENT__")
			"RESET":
				if not career_match:
					reset_ball(user.position+user.facing*1.2+Vector3.UP*0.12)
	controls.clear_actions()
	sounds.pressure(absf(ball.position.z)>36 and absf(ball.position.x)<20)
	team_step(delta)
	if resolve_actual_rear_impact(): return
	resolve_controlled_shoulder()
	if on_field and restart=="": sounds.nearby_footsteps(active_roster,user,delta)
	boundary()
	if restart!="":
		if clock>=period_limit() and (half or period_attack_side>=0): finish_current_period()
		return
	if period_attack_side>=0 and period_clock_step(false): return
	var opposition:=League.opponent(str(Career.session.get("opponent",""))) if career_match else {}
	controls.hud = "%s   %d - %d  %s" % [match_clock_text(),score[0],score[1],Career.session.get("short",opposition.get("short","")) if career_match else ("DENEYSEL" if experimental_first_touch else "")]
	controls.status = notice if notice_time > 0 else ("Pas sana geliyor" if intended_receiver==user and receive_window>0 else "")
	controls.stamina = user.stamina
	controls.possession = "Top sende" if carrier==user else ("Takımında" if is_instance_valid(carrier) and carrier.team==0 else ("Rakipte" if is_instance_valid(carrier) else "Boş top"))
	camera_step(delta)
var focus:=Vector3.ZERO
var camera_base_eye:=Vector3.INF
var camera_composition_offset:=Vector3.ZERO
var previous_mode:=-1
const CAMERA_RECOVERY_TIME:=0.24
var camera_recovery_remaining:=0.0
var camera_recovery_from:=Transform3D.IDENTITY
var camera_recovery_fov:=58.0
var camera_recovery_mode:=-1
var camera_ball_height:=0.0
var camera_breath:=0.0
# A live camera mode switch should update the actual projection immediately.
# Duran top and replay own their own cameras: preferences apply after exit.
func live_camera_changed()->void:
	if restart!="" or replay_running() or finished or not on_field: return
	previous_mode=-1
	camera_recovery_remaining=0.0
	camera_step(0.0)

static func camera_tracking_lead(ball_at:Vector3,user_at:Vector3,ball_velocity:Vector3,user_velocity:Vector3,free_ball:bool)->Vector3:
	var separation:=Vector3(ball_at.x-user_at.x,0,ball_at.z-user_at.z)
	if not free_ball: return separation
	var relative:=ball_velocity-user_velocity
	relative.y=0.0
	# Small presentation-only look-ahead, fading out near the player.
	# Camera axes and physical kick direction remain unchanged.
	return separation+(relative*0.16).limit_length(2.0)*smoothstep(3.0,12.0,separation.length())

func camera_step(dt:float) -> void:
	var mode:int=controls.mode
	var lead:=camera_tracking_lead(ball.position,user.position,ball.linear_velocity,user.velocity,carrier==null and restart=="")
	var center:=user.position+lead.limit_length(16)*0.38
	var zoom_near:=clampf(lead.length()*0.20,0,6)
	var offset:=Vector3(0,10.6+zoom_near*0.84,14.7+zoom_near)
	var aim:=center+Vector3(0,0.45,-2.2)
	var lens:=lerpf(54.0,58.0,smoothstep(5.0,23.0,lead.length()))
	if mode==1:
		var zoom:=clampf(lead.length()*0.22,0,9)
		center=user.position+lead.limit_length(30)*0.5
		offset=Vector3(22+zoom,19+zoom,0)
		aim=center
		lens=lerpf(51.0,53.0,smoothstep(8.0,24.0,lead.length()))
	elif mode==2:
		center=user.position
		offset=Vector3(0.65,2.8,5.1)
		aim=center+Vector3(0,1,-4)+lead.limit_length(4)*0.26
		lens=68
	elif mode==3:
		# Wide tactical camera stays behind the playing direction: stable
		# screen-to-pitch axes, greater field coverage, no extra render pass.
		var wide_zoom:=clampf(lead.length()*0.19,0,7)
		center=user.position+lead.limit_length(32)*0.40
		offset=Vector3(0,27+wide_zoom,23+wide_zoom*0.7)
		aim=center+Vector3(0,0,-2.8)
		lens=66.0
	if not on_field:
		center=ball.position
		aim=ball.position
		offset=Vector3(22,20,0)
		lens=54
	if on_field and carrier==user:
		var box_zoom:=smoothstep(30.0,42.0,-user.position.z)
		lens-=2.0+box_zoom*2.5
		offset*=1.0-0.065*box_zoom
	if on_field and not pending_kick.is_empty() and pending_kick.actor==user and pending_kick.style==ShotTechnique.POWER_STYLE:
		# Cinematic anticipation only; no global time_scale, AI/referee
		# and opponent challenges continue during the prolonged backswing.
		lens-=2.5*sin(PI*user.anim_bridge.windup_progress())
	if on_field:
		var height_target:=clampf(ball.position.y-0.15,0,6)*0.48
		var new_mode:=previous_mode!=mode
		camera_ball_height=height_target if new_mode else lerpf(camera_ball_height,height_target,1.0-exp(-maxf(dt,0.0)*7.0))
		aim.y+=camera_ball_height
		var pace:=flat(user.velocity).length()
		var breath_target:=maxf(smoothstep(5.0,7.4,pace)*1.15,impact*0.65)
		camera_breath=0.0 if new_mode else lerpf(camera_breath,breath_target,1.0-exp(-maxf(dt,0.0)*5.0))
		lens+=clampf(camera_breath,0.0,1.15)
	else:
		camera_ball_height=0.0
		camera_breath=0.0
	impact=move_toward(impact,0,dt*6.0)
	camera.v_offset=0.045*impact*sin(impact*PI*2.0)
	var changed:=previous_mode!=mode
	var blend:=1.0 if changed or camera_recovery_remaining>0.0 else 1.0-exp(-dt*controls.camera_response_rate)
	previous_mode=mode
	# Interpolate the baseline view as a rigid eye/focus pair. Never
	# independently clamp eye or aim, which steepened the near-side view.
	var wanted_eye:=center+offset
	focus=focus.lerp(aim,blend)
	camera_base_eye=wanted_eye if not camera_base_eye.is_finite() or changed else camera_base_eye.lerp(wanted_eye,blend)
	camera.position=camera_base_eye
	camera.fov=lerpf(camera.fov,lens,blend)
	camera.look_at(focus)
	# Apply a damped screen-plane translation only. The original lens and
	# eye-to-aim vector stay identical, even when the athlete nears a HUD.
	if changed or not on_field: camera_composition_offset=Vector3.ZERO
	if on_field:
		var view:=camera.global_basis
		camera_composition_offset=(view.x*camera_composition_offset.dot(view.x)+view.y*camera_composition_offset.dot(view.y))*exp(-maxf(dt,0.0)*5.0)
		camera.position+=camera_composition_offset
		var extra:=FieldCameraComposition.correction(camera,user,ball,controls)
		camera.position+=extra
		camera_composition_offset+=extra
	StadiumCameraClearance.update_occlusion(camera)
	if camera_recovery_remaining>0.0:
		var normal_view:=camera.global_transform
		var normal_fov:=camera.fov
		# Explicit camera switches must stay instant (broadcast axes differ).
		# Far restarts also cut: an orbit across half the field obscures play.
		if mode!=camera_recovery_mode or camera_recovery_from.origin.distance_to(normal_view.origin)>24.0 or camera_recovery_from.basis.z.dot(normal_view.basis.z)<0.45:
			camera_recovery_remaining=0.0
			return
		camera_recovery_remaining=maxf(0.0,camera_recovery_remaining-dt)
		var progress:=smoothstep(0.0,1.0,1.0-camera_recovery_remaining/CAMERA_RECOVERY_TIME)
		camera.global_transform=camera_recovery_from.interpolate_with(normal_view,progress)
		StadiumCameraClearance.constrain_blended(camera)
		camera.fov=lerpf(camera_recovery_fov,normal_fov,progress)
		if on_field:
			camera.position+=FieldCameraComposition.correction(camera,user,ball,controls)
			StadiumCameraClearance.update_occlusion(camera)
		var tracked:=user.position+Vector3.UP if on_field else ball.position
		if not camera.is_position_in_frustum(tracked):
			camera.global_transform=normal_view
			camera.fov=normal_fov
			StadiumCameraClearance.update_occlusion(camera)
			camera_recovery_remaining=0.0

# Presentation only: used by the selected match atmosphere and capture tools.
func apply_atmosphere(requested:String) -> bool:
	if not is_instance_valid(stadium_atmosphere) or not stadium_atmosphere.apply_mode(requested):
		return false
	atmosphere_mode=requested
	return true

func batch_pitch() -> void:
	var groups:={}
	for child in get_children():
		if child is MeshInstance3D and child.mesh is BoxMesh:
			var color:Color=child.material_override.albedo_color
			if not groups.has(color):
				groups[color]=[]
			groups[color].append(child)
	for color in groups:
		var parts:Array=groups[color]
		if parts.size()<2:
			continue
		var batch:=MultiMeshInstance3D.new()
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=BoxMesh.new()
		mm.instance_count=parts.size()
		var source_transforms:Array[Transform3D]=[]
		var categories:Array[String]=[]
		for i in parts.size():
			var part:MeshInstance3D=parts[i]
			var trans:=part.transform.scaled_local(part.mesh.size)
			source_transforms.append(trans)
			categories.append(StadiumCameraClearance.category(part.position,part.mesh.size))
			mm.set_instance_transform(i,trans)
			part.visible=false
			part.queue_free()
		batch.multimesh=mm
		if color==Color("#e6e8cd"):
			batch.name="StadiumLampBatch"
			batch.material_override=stadium_atmosphere.lamp_material
		else:
			batch.material_override=material(color)
			if color in [Color("#485158"),Color("#303e4b"),Color("#273949"),Color("#6f7e89"),Color("#818b96")]:
				stadium_atmosphere.register_stand_material(batch.material_override,color)
		batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(batch)
		stadium_atmosphere.detail.register_occluder_batch(batch,source_transforms,categories)

var speed_button:Button
var base_ticks:int
var rate:=1
var bench_effective_rate:=1
var normal_skin_coalescing:=false
var skin_budget_elapsed:=0.0
var bench_governor:=preload("res://scripts/bench_load_governor.gd").new()
var exit_dialog:Node
var match_exit_pending:=false
var pause_owns_tree:=false
var pause_previous_ticks:=60
var pause_previous_time_scale:=1.0
var pause_previous_rate:=1
var pause_audio_states:Array[Dictionary]=[]
var pause_bus_states:Array[Dictionary]=[]
var pause_exit_target:=""
var restart_dir:=Vector3.FORWARD

func bench_speed(n:int)->void:
	if finished or on_field or not is_instance_valid(speed_button): return
	rate=clampi(n,1,4)
	bench_governor.reset(rate,Time.get_ticks_usec())
	apply_bench_rate(rate)

func apply_bench_rate(effective:int)->void:
	bench_effective_rate=clampi(effective,1,rate)
	# Fixed simulation dt is still base 1/60. Only the wall-time pace
	# changes while spectating. The requested 4× remains visible.
	Engine.physics_ticks_per_second=base_ticks*bench_effective_rate
	Engine.time_scale=float(bench_effective_rate)
	set_skin_upload_budget(bench_effective_rate>1 or normal_skin_coalescing)
	if is_instance_valid(speed_button):
		speed_button.text="Yedek • %d×"%rate if bench_effective_rate==rate else "Yedek • %d× → %d×"%[rate,bench_effective_rate]
		speed_button.tooltip_text="Hedef %d× / etkin %d×. Fizik adımı aynı; cihaz yükünde hız geçici uyarlanır."%[rate,bench_effective_rate]

func set_skin_upload_budget(enabled:bool)->void:
	for p in players:
		if is_instance_valid(p): p.set_skin_coalescing(enabled)
	if is_instance_valid(referee): referee.set_skin_coalescing(enabled)

func update_normal_skin_budget(dt:float,fps:float)->void:
	# At real 40 fps, about 20 of the 60 native pose uploads each second
	# cannot be presented at all. Combine ONLY those redundant uploads,
	# even on-field, at persistent low render rate. Never skip pose math.
	if bench_effective_rate>1 or finished: return
	skin_budget_elapsed+=clampf(dt,0.0,0.10)
	if skin_budget_elapsed<1.0: return
	skin_budget_elapsed=0.0
	var next:=normal_skin_coalescing
	if fps>0 and fps<50.0: next=true
	elif fps>=65.0: next=false
	if next!=normal_skin_coalescing:
		normal_skin_coalescing=next
		set_skin_upload_budget(next)

const CLOSE_DETAIL_ENTER:=7.5
const CLOSE_DETAIL_EXIT:=9.0
const CLOSE_DETAIL_MAX:=2
var close_detail_actors:Array[CharacterBody3D]=[]
var close_detail_timer:=0.0
var close_detail_budget:=0

func close_detail_capacity(fps:float)->int:
	# Schmitt-trigger thresholds prevent a sustained 54/56 FPS oscillation
	# from allocating/freeing an expensive second skeleton six times/sec.
	if fps<35.0: return 0
	if close_detail_budget==2: return 2 if fps>=50.0 else 1
	if close_detail_budget==1: return 2 if fps>=58.0 else 1
	return 2 if fps>=55.0 else (1 if fps>=40.0 else 0)

func close_detail_rank(actor:CharacterBody3D)->float:
	var distance:=camera.global_position.distance_to(actor.rig.global_position+Vector3.UP*0.9)
	# Keep visible decisive actions near the camera preferentially detailed;
	# all candidates must still satisfy the original distance/frustum limit.
	if actor.celebration_style!="": distance-=2.0
	elif actor.is_keeper and actor.save_time>0.0: distance-=1.5
	elif actor==user: distance-=0.80
	if close_detail_actors.has(actor): distance-=0.65
	return distance


func clear_close_detail()->void:
	for actor in close_detail_actors:
		if is_instance_valid(actor): actor.set_close_detail(false)
	close_detail_actors.clear()

func update_close_detail(delta:float,fps:float)->void:
	# Keep the expensive mesh off the distant match camera, bench fast-forward
	# and replay snapshots. Hysteresis avoids rapid skin switching at the edge.
	if not is_instance_valid(camera) or replay_running() or (rate>1 and not on_field) or finished:
		clear_close_detail()
		close_detail_budget=0
		return
	close_detail_timer+=maxf(delta,0.0)
	if close_detail_timer>=0.15:
		close_detail_timer=0.0
		close_detail_budget=close_detail_capacity(fps)
		var budget:=mini(CLOSE_DETAIL_MAX,close_detail_budget)
		var eligible:Array[CharacterBody3D]=[]
		if budget>0:
			for actor in active_roster:
				if not is_instance_valid(actor) or not actor.visible or actor.discipline_dismissed: continue
				var center:Vector3=actor.rig.global_position+Vector3.UP*0.9
				var reach:=CLOSE_DETAIL_EXIT if close_detail_actors.has(actor) else CLOSE_DETAIL_ENTER
				if camera.global_position.distance_squared_to(center)>reach*reach or not camera.is_position_in_frustum(center): continue
				eligible.append(actor)
			eligible.sort_custom(func(a,b): return close_detail_rank(a)<close_detail_rank(b))
			eligible.resize(mini(budget,eligible.size()))
		for actor in close_detail_actors.duplicate():
			if not eligible.has(actor):
				if is_instance_valid(actor): actor.set_close_detail(false)
				close_detail_actors.erase(actor)
		for actor in eligible:
			if not is_instance_valid(actor.detail_rig): actor.set_close_detail(true)
			if is_instance_valid(actor.detail_rig) and not close_detail_actors.has(actor): close_detail_actors.append(actor)
	for actor in close_detail_actors:
		if is_instance_valid(actor): actor.sync_close_detail(delta)

func _process(dt:float)->void:
	if match_exit_pending or pause_owns_tree: return
	# Keep headless deterministic fixtures at their explicit requested pace;
	# real rendering uses coalescing only on sustained missed frame slots.
	if DisplayServer.get_name()!="headless" and bench_effective_rate==1:
		update_normal_skin_budget(dt,Engine.get_frames_per_second())
	# Pose animation clocks, foot/IK control and physics still advance every
	# tick. Only repeated native Skeleton3D uploads between actual frames
	# are combined; replay capture and action contacts flush immediately.
	if bench_effective_rate>1 or normal_skin_coalescing:
		for p in players:
			if is_instance_valid(p): p.flush_skin_pose()
		if is_instance_valid(referee): referee.flush_skin_pose()
	if DisplayServer.get_name()!="headless":
		update_close_detail(dt,Engine.get_frames_per_second())
	if rate>1 and not on_field and not finished and not replay_running():
		var next:=bench_governor.frame(Time.get_ticks_usec(),Engine.physics_ticks_per_second)
		if next!=bench_effective_rate:
			apply_bench_rate(next)

func _exit_tree()->void:
	if not pause_bus_states.is_empty() or not pause_audio_states.is_empty(): restore_pause_audio()
	if pause_owns_tree:
		get_tree().paused=false
		Engine.time_scale=pause_previous_time_scale
		Engine.physics_ticks_per_second=pause_previous_ticks
		pause_owns_tree=false
	if rate!=1:
		Engine.time_scale=1
		Engine.physics_ticks_per_second=base_ticks

func pause_menu_open()->bool:
	return is_instance_valid(exit_dialog) and exit_dialog.visible

func pause_audio()->void:
	pause_audio_states.clear()
	pause_bus_states.clear()
	# In addition to pausing any active stream, mute match-only buses:
	# no cue may leak from an audio-server callback during the pause.
	for bus in ["SFX","Crowd"]:
		var index:=AudioServer.get_bus_index(bus)
		if index>=0:
			pause_bus_states.append({"index":index,"muted":AudioServer.is_bus_mute(index)})
			AudioServer.set_bus_mute(index,true)
	for child in sounds.get_children():
		if child is AudioStreamPlayer or child is AudioStreamPlayer3D or child is AudioStreamPlayer2D:
			pause_audio_states.append({"voice":child,"paused":child.stream_paused,"playing":child.playing})
			child.stream_paused=true

func restore_pause_audio()->void:
	for state in pause_audio_states:
		if is_instance_valid(state.voice): state.voice.stream_paused=state.paused
	pause_audio_states.clear()
	for state in pause_bus_states:
		if int(state.index)<AudioServer.bus_count: AudioServer.set_bus_mute(int(state.index),bool(state.muted))
	pause_bus_states.clear()

func save_pause_checkpoint()->bool:
	if not career_match or finished or Career.session.is_empty(): return true
	# Keep the existing resume sidecar format. A live paused match must not
	# be mistaken for a newly-loaded resume by any match logic.
	var had_resume:bool=Career.session.has("resume")
	var prior:Dictionary=Career.session.get("resume",{})
	Career.session["resume"]=match_resume_snapshot()
	var ok:=Career.save_resume()
	if had_resume: Career.session["resume"]=prior
	else: Career.session.erase("resume")
	return ok

func open_pause_menu()->void:
	if match_exit_pending or pause_menu_open() or not is_instance_valid(controls): return
	controls.clear_input()
	var menu:=preload("res://scripts/match_pause_menu.gd").new()
	menu.name="MatchPauseMenu"
	menu.setup(self)
	exit_dialog=menu
	add_child(menu)
	if not lan_mode:
		pause_previous_ticks=Engine.physics_ticks_per_second
		pause_previous_time_scale=Engine.time_scale
		pause_previous_rate=bench_effective_rate
		# Always present the UI at normal time, not at bench 2x/4x pace.
		Engine.time_scale=1.0
		if rate>1: Engine.physics_ticks_per_second=base_ticks
		pause_audio()
		pause_owns_tree=true
		get_tree().paused=true
		if not save_pause_checkpoint(): menu.show_error("Maç yedek kaydı yazılamadı. Devam edebilir veya ayrılmayı seçebilirsin.")

func close_pause_menu()->void:
	if not pause_menu_open(): return
	var menu:=exit_dialog
	exit_dialog=null
	menu.hide()
	menu.queue_free()
	controls.clear_input()
	if pause_owns_tree:
		Engine.time_scale=pause_previous_time_scale
		Engine.physics_ticks_per_second=pause_previous_ticks
		if match_exit_pending:
			Engine.time_scale=1.0
			if rate>1: Engine.physics_ticks_per_second=base_ticks
		elif rate>1 and not on_field:
			bench_governor.reset(rate,Time.get_ticks_usec())
			apply_bench_rate(pause_previous_rate)
		if not match_exit_pending: restore_pause_audio()
		pause_owns_tree=false
		get_tree().paused=false

func pause_exit_consequence()->String:
	if lan_mode: return "Wi-Fi bağlantısı kapanır ve rakibin maçı sonlanır. Kariyer kaydın değişmez."
	if not career_match: return "Bu test maçı sona erer. Kariyer kaydına XP, puan veya maç sonucu yazılmaz."
	if match_kind in ["starter","bench","club_cup","national"]:
		return "Maç hükmen 0-3 kaybedilir; aynı fikstürü yeniden oynayamazsın. Kişisel istatistik, XP veya prim kazanılmaz."+(" Varsa normal sözleşme maaşı korunur." if match_kind in ["starter","bench"] else "")
	if match_kind=="trial":
		return "Bu seçme hakkı tamamlanmamış sayılır. Kişisel istatistik, XP veya gelişim puanı kazanılmaz."
	return "Bu rezerv karşılaşması sonlanır. Kişisel istatistik veya XP kazanılmaz; teknik direktör güvenin düşer."

func confirm_pause_exit()->void:
	if not pause_menu_open() or not exit_dialog.confirming or match_exit_pending: return
	if get_tree().get_first_node_in_group("scene_loading_overlay")!=null:
		exit_dialog.show_error("Geçiş sürüyor; tekrar dene.")
		return
	if career_match:
		# Explicit user-confirmed forfeiture is separate from historical
		# abandon() semantics used by discipline and legacy recovery.
		if not Career.forfeit_active_match():
			exit_dialog.show_error("Kariyer kaydedilemedi. Maçtan ayrılmadın.")
			return
		match_exit_pending=true
		pause_exit_target="res://career.tscn"
		close_pause_menu()
		controls.clear_input()
		controls.status="Ayrılma kaydedildi • DURAKLAT ile geçişi tekrar dene"
		SceneLoading.open.call_deferred(get_tree(),pause_exit_target)
		return
	match_exit_pending=true
	close_pause_menu()
	leave_match()

func _notification(what:int)->void:
	if what==NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree():
		back_request()
	elif what==NOTIFICATION_APPLICATION_PAUSED and is_inside_tree() and is_instance_valid(controls) and not finished and not lan_mode:
		if replay_running(): skip_replay()
		if not pause_menu_open(): open_pause_menu()
		else: save_pause_checkpoint()

func _unhandled_key_input(event:InputEvent)->void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE and not pause_menu_open():
		get_viewport().set_input_as_handled()
		back_request()

func back_request()->void:
	if match_exit_pending:
		if not pause_exit_target.is_empty() and get_tree().get_first_node_in_group("scene_loading_overlay")==null:
			SceneLoading.open.call_deferred(get_tree(),pause_exit_target)
		return
	if pause_menu_open():
		exit_dialog.back()
		return
	if is_instance_valid(controls) and controls.has_method("close_match_analysis") and controls.close_match_analysis(): return
	if replay_running():
		skip_replay()
		return
	if finished:
		leave_match()
		return
	open_pause_menu()

func arrange_restart(kind:String,team:int)->void:
	var z:= -1.0 if team==0 else 1.0
	var origin:=flat(spot)
	var goal:=Vector3(0,0,52.5*z)
	var target:=goal
	if kind=="Korner": target.z=45*z
	if kind=="Taç": target=Vector3(0,0,clampf(origin.z+z*10,-48,48))
	restart_dir=(target-origin).normalized()
	if restart_dir.is_zero_approx(): restart_dir=Vector3(0,0,z)
	var side:=Vector3(-restart_dir.z,0,restart_dir.x)
	var wall:=0
	if kind=="Serbest vuruş" and origin.distance_to(goal)<33:
		wall=4 if absf(origin.x)<17 else 2
	var counts:=[0,0]
	var occupied:Array[Vector3]=[origin-restart_dir*0.82]
	for p in active_roster:
		var attack:bool=p.team==team
		var pos:Vector3=p.home
		if p==taker:
			pos=origin-restart_dir*0.82
		elif p.is_keeper:
			pos=Vector3(0,0,(-48 if attack else 50)*z)
			if not attack:
				pos.x=clampf(origin.x*0.075,-1.6,1.6)
				if kind=="Penaltı": pos=goal*0.996
		elif kind=="Santra":
			if not attack and pos.length()<9.2: pos=pos.normalized()*9.3
		else:
			var i:int=counts[p.team]
			counts[p.team]+=1
			var lane:float=[0,-1,1,-2,2,-3,3,-4,4,-5][i]
			if kind=="Penaltı":
				pos=Vector3(lane*2.3,0,(29 if attack else 31)*z)
			elif not attack and i<wall:
				pos=origin+restart_dir*9.4+side*(i-(wall-1)*0.5)*0.85
			elif kind=="Korner" or wall>0:
				var j:=i if attack else i-wall
				if j<5:
					pos=Vector3(lane*2.8,0,z*((43 if attack else 45)-j%2*3))
				else:
					pos=Vector3(lane*4,0,z*(32 if not attack else 22)-z*(j-5)*5)
			elif kind=="Taç" and i<3:
				pos=origin+Vector3(-signf(origin.x)*(7 if attack else 10),0,lane*8)
			else:
				pos.z=pos.z*0.62+origin.z*0.44+z*(5 if attack else 10)
				pos.x=pos.x*0.85+origin.x*0.2
			if kind=="Korner" and p==corner_short_receiver:
				pos=short_corner_position(team)
			pos.x=clampf(pos.x,-32,32)
			pos.z=clampf(pos.z,-49,49)
			var minimum:=3.0 if attack or kind=="Taç" else 9.2
			if origin.distance_to(pos)<minimum:
				var away:Vector3=(pos-origin).normalized()
				if away.is_zero_approx(): away=restart_dir
				pos=origin+away*(minimum+0.1)
				if absf(pos.x)>33 or absf(pos.z)>51:
					pos=origin+(-origin).normalized()*(minimum+0.2)
		if p!=taker:
			var initial:=pos
			for k in range(32):
				var valid:=true
				for other in occupied:
					if other.distance_to(pos)<0.79:
						valid=false
						break
				if valid and (attack or kind in ["Taç","Penaltı"] or origin.distance_to(pos)>=9.15): break
				var candidate:=initial+Vector3(cos(k*2.4),0,sin(k*2.4))*(1.1+0.32*k)
				pos=Vector3(clampf(candidate.x,-33,33),0,clampf(candidate.z,-51,51))
			occupied.append(pos)
		p.position=pos
		p.facing=restart_dir if p==taker else (origin-pos).normalized()
		p.rig.rotation.y=atan2(-p.facing.x,-p.facing.z)
