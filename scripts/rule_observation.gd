extends RefCounted
## Observational only. This stores real rule-path exposure and outcomes;
## never consulted to choose a pass, tackle, whistle, or physics response.
var candidate_counts:Dictionary={}
var candidate_reject_examples:Array[Dictionary]=[]
var run_frames:Dictionary={}
var flagged_releases:Array[Dictionary]=[]
var pending_flag:Dictionary={}
var near_frames:Dictionary={}
var contact_episodes:Dictionary={}
var closed_contacts:Array[Dictionary]=[]
var tackle_counts:Dictionary={}
var tackle_frames:Dictionary={}
var tackle_pending:Dictionary={}
var tackle_episodes:Array[Dictionary]=[]
var dropped:=0
func bump(target:Dictionary,key:String,n:int=1)->void:
	target[key]=int(target.get(key,0))+n
func candidate(context:String,rejected:bool,passer:CharacterBody3D,receiver:CharacterBody3D,margin:float,clock:float)->void:
	bump(candidate_counts,context+":evaluated")
	if rejected:
		bump(candidate_counts,context+(":offside_penalized" if context=="user_receiver_score" else ":offside_reject"))
		if candidate_reject_examples.size()<100:
			candidate_reject_examples.append({"context":context,"clock":clock,"team":passer.team,"passer":passer.jersey_number,"receiver":receiver.jersey_number,"beyond_line_m":margin,"distance_m":passer.position.distance_to(receiver.position)})
func run_frame(timed:bool,actual_margin:float,target_margin:float)->void:
	bump(run_frames,"timed" if timed else "recovery")
	if actual_margin>0.05: bump(run_frames,"actual_beyond_line")
	if actual_margin>0.68: bump(run_frames,"actual_beyond_ai_tolerance")
	if target_margin>0.05: bump(run_frames,"target_beyond_line")
func finish_flag(outcome:String,clock:float,controlling:CharacterBody3D=null)->void:
	if pending_flag.is_empty(): return
	pending_flag["outcome"]=outcome
	pending_flag["end_clock"]=clock
	if is_instance_valid(controlling):
		pending_flag["control_team"]=controlling.team
		pending_flag["control_player"]=controlling.jersey_number
	if flagged_releases.size()<160: flagged_releases.append(pending_flag.duplicate(true))
	else: dropped+=1
	pending_flag.clear()
func start_flag(p:CharacterBody3D,receiver:CharacterBody3D,flags:Array,clock:float,line:float,ball_depth:float,kind:String)->void:
	finish_flag("new_kick_before_control",clock)
	if flags.is_empty(): return
	pending_flag={"clock":clock,"team":p.team,"kicker":p.jersey_number,"kind":kind,"line":line,"ball_depth":ball_depth,
		"flagged":flags.map(func(q):return q.jersey_number),"intended":receiver.jersey_number if is_instance_valid(receiver) else null,
		"intended_flagged":is_instance_valid(receiver) and flags.has(receiver),"receiver_timeout":false}
func flag_timeout()->void:
	if not pending_flag.is_empty(): pending_flag["receiver_timeout"]=true
func flag_control(p:CharacterBody3D,flagged:bool,clock:float)->void:
	if pending_flag.is_empty(): return
	var outcome:="actual_offside_call" if flagged else ("opponent_control" if p.team!=int(pending_flag.team) else ("intended_onside_control" if pending_flag.get("intended")!=null and p.jersey_number==int(pending_flag.intended) else "other_onside_control"))
	# null intended receiver belongs to a shot/header, not an intended pass.
	if not flagged and p.team==int(pending_flag.team) and pending_flag.intended==null: outcome="other_onside_control"
	finish_flag(outcome,clock,p)
func contact_frame(key:String,row:Dictionary,reason:String)->void:
	bump(near_frames,reason)
	if not contact_episodes.has(key):
		contact_episodes[key]={"team":row.team,"offender":row.offender,"victim":row.victim,"start":row.clock,"frames":0,"reasons":{},"min_body_gap":row.body_gap,"max_relative":row.relative_speed,"max_closing":row.closing_speed,"whistle":false}
	var ep:Dictionary=contact_episodes[key]
	ep.frames+=1
	bump(ep.reasons,reason)
	ep.min_body_gap=minf(ep.min_body_gap,row.body_gap)
	ep.max_relative=maxf(ep.max_relative,row.relative_speed)
	ep.max_closing=maxf(ep.max_closing,row.closing_speed)
func mark_whistle(key:String)->void:
	if contact_episodes.has(key): contact_episodes[key].whistle=true
func close_contacts(active:Array[String],clock:float)->void:
	var gone:Array=[]
	for key in contact_episodes:
		if not active.has(key):
			var ep:Dictionary=contact_episodes[key]
			ep["end"]=clock
			var best:=-1
			var main:="unknown"
			for cause in ep.reasons:
				if int(ep.reasons[cause])>best:
					best=int(ep.reasons[cause]); main=cause
			ep["outcome"]="whistle" if ep.whistle else main
			# Keep aggregate outcomes even if detailed records reach cap.
			bump(near_frames,"episode:"+ep.outcome)
			if closed_contacts.size()<500: closed_contacts.append(ep.duplicate(true))
			else: dropped+=1
			gone.append(key)
	for key in gone: contact_episodes.erase(key)
func tackle_begin(sliding:bool,clock:float)->void:
	finish_tackle("replaced",clock)
	bump(tackle_counts,"accepted_slide" if sliding else "accepted_standing")
	tackle_pending={"start":clock,"sliding":sliding,"evals":0,"reasons":{}}
func tackle_reject(reason:String)->void:
	bump(tackle_counts,"rejected:"+reason)
func tackle_eval(reason:String)->void:
	bump(tackle_frames,reason)
	if not tackle_pending.is_empty():
		tackle_pending.evals+=1
		bump(tackle_pending.reasons,reason)
func finish_tackle(outcome:String,clock:float)->void:
	if tackle_pending.is_empty(): return
	tackle_pending["outcome"]=outcome
	tackle_pending["end"]=clock
	bump(tackle_counts,"outcome:"+outcome)
	if tackle_episodes.size()<200: tackle_episodes.append(tackle_pending.duplicate(true))
	else: dropped+=1
	tackle_pending.clear()
func finish(clock:float)->Dictionary:
	finish_flag("match_end",clock)
	close_contacts([],clock)
	finish_tackle("match_end",clock)
	return {"candidate_counts":candidate_counts,"candidate_reject_examples":candidate_reject_examples,"run_frames":run_frames,"flagged_releases":flagged_releases,"near_contact_frames_and_episodes":near_frames,"contact_episodes":closed_contacts,"tackle_counts":tackle_counts,"tackle_eval_frames":tackle_frames,"tackle_episodes":tackle_episodes,"dropped_details":dropped,"note":"Frames/episodes are exposure diagnostics, not booked fouls. Candidate rejection before other filters is not a proven viable pass."}
