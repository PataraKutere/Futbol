extends CharacterBody3D

const THIGH := 0.43
const SHIN := 0.405
const ATHLETE_SCENE = preload("res://assets/athlete.glb")
const AnimBridge=preload("res://scripts/player_anim_bridge.gd")
const Locomotion=preload("res://scripts/player_locomotion.gd")
const CloseRig=preload("res://scripts/athlete_close_rig.gd")
var detail_rig:Node3D
var detail_original_visible:=true
const CMUMotion=preload("res://scripts/cmu_motion.gd")
const ReceivePose=preload("res://scripts/receive_pose_profile.gd")
const AthleteVisuals=preload("res://scripts/athlete_visuals.gd")
const HIP_Y := 0.89
# Measured from original weighted boot rest vertices: min Y -0.0246461
# and ankle rest Y 0.055. The old ankle proxy ignored the 24.6mm sole
# below the model origin, letting planted real boots sink into grass.
const BOOT_ANKLE_SOLE := 0.0796461
const BOOT_GROUND_CLEARANCE := 0.002
static var material_cache: Dictionary = {}
static var mesh_cache: Dictionary = {}
var home := Vector3.ZERO
var team := 0
var is_keeper := false
var discipline_yellows:=0
var discipline_dismissed:=false
var discipline_direct_red:=false
var match_original_keeper:=false
var match_original_shirt:=Color.WHITE
var stamina := 1.0
var facing := Vector3(0,0,-1)
var rig: Node3D
var legs: Array[Node3D] = []
var knees: Array[Node3D] = []
var ankles: Array[Node3D] = []
var arms: Array[Node3D] = []
var elbows: Array[Node3D] = []
var phase := 0.0
var dive_time:=0.0
var jump_height:=0.0
var header_time:=0.0
var header_direction:=Vector3.ZERO
var header_resolved:=false
var header_lock:=0.0
const HEADER_DURATION:=0.64
const JUMP_SPEED:=3.15
const JUMP_GRAVITY:=9.8
var reach_radius:=0.36
var glove_side:=0.0
var save_time := 0.0
var save_side := 0.0
var gait := 0.0
var technique:=""
var kick_time := 0.0
var kick_duration := 0.36
var kick_power := 0.0
var kick_contact_distance:=0.70
var identity: Dictionary = {}
var jersey_number := 9
var kick_leg := 1 # permanent preferred foot; never mutated by weak-foot contact
var pending_contact_foot:=-1
var active_contact_foot:=-1

func set_contact_foot(index:int)->void:
	pending_contact_foot=index if index in [0,1] else -1

func striking_foot()->int:
	return active_contact_foot if active_contact_foot in [0,1] and anim_bridge.active in [AnimBridge.Action.PASS,AnimBridge.Action.SHOOT] else kick_leg
var slide_time := 0.0
var slide_recovery := 0.0
var slide_direction := Vector3.ZERO
var slide_resolved := false
var tackle_time := 0.0
var tackle_cooldown := 0.0
var shirt: Color
var shorts: Color
var kit_secondary:=Color.TRANSPARENT
var kit_pattern:=0
var club_badge:Texture2D
var athlete:Node3D
var athlete_skeleton:Skeleton3D
var athlete_mesh:MeshInstance3D
var joint_bones:Array[int]=[]
var charge_pose:=0.0
var turn_lean:=0.0
var save_height:=1.0
var dribble_weight:=0.0
# Actual rigid-body sample supplied by match; never an authority for control.
var visual_dribble_target:=Vector3.INF
var visual_dribble_tap_leg:=-1
var visual_dribble_tap_weight:=0.0
var visual_dribble_load:=0.0
var skill_impact_clock:=0.0
var pelvis_bob:=0.0
var anim_bridge:=AnimBridge.new()
var locomotion:=Locomotion.new()
# Direction changes are physical velocity phases, not animation locks.
# Ordinary driving retains its original acceleration and speed envelope.
enum TurnPhase {FREE,BRAKE,PLANT,DEPART}
var turn_phase:int=TurnPhase.FREE
var turn_elapsed:=0.0
var turn_entry_speed:=0.0
var turn_intent:=Vector3.ZERO
var turn_severity:=0.0
var turn_brake_time:=0.0
var turn_plant_time:=0.0
var upper_balance:=Vector3.ZERO
var torso_bone:=-1
var head_bone:=-1
# Visual-only ball awareness. Neither physical body facing nor contact
# direction is derived from the weighted head bone.
var visual_attention_target:=Vector3.INF
var visual_attention:=Vector2.ZERO
var visual_arm_activity:=0.0
# World-space visual stance anchors. Never write the CharacterBody or phase.
var planted:Array[bool]=[false,false]
# A stance can terminate early on a sharp cut. The contact-free toe-off
# phase remains distinct from a locked support foot until the next swing.
var plant_releasing:Array[bool]=[false,false]
var plant_release_weight:Array[float]=[0.0,0.0]
var plant_anchor:Array[Vector3]=[Vector3.ZERO,Vector3.ZERO]
var plant_forward:Array[Vector3]=[Vector3.FORWARD,Vector3.FORWARD]
var plant_previous:=Vector3.INF
var prepare_time:=0.0
var prepare_world:=Vector3.INF
var prepare_visual_world:=Vector3.INF
var prepare_leg:=-1
var prepare_visual_weight:=0.0
var prepare_kind:=0 # 1=kick, 2=foot, 3=chest, 4=thigh; visual only
var prepare_pressure:=0.0
var prepare_style:="instep_cushion"
var prepare_weight:=0.0
var receive_prepare_blend:=0.0
var pose_from:Array[Vector3]=[]
var pose_blend_time:=0.0
var pose_blend_total:=0.10
var impact_foot:=Vector3.INF
var impact_surface_local:=Vector3(0,-0.025,-0.14)
var impact_target:=Vector3.INF
var receive_leg_override:=-1
var receive_pressure:=0.0
var receive_intensity:=0.0
var receive_body_rest:=Vector3.ZERO
var receive_body_bone:=-1
var receive_body_impact:=Vector3.ZERO
var receive_body_target:=Vector3.INF
var receive_style_side:=0.0
var redirect_pose_leg:=-1
var redirect_visual_yaw:=0.0
var impact_leg:=-1
var windup_anchor:=Vector3.INF
var windup_plant_start:=Vector3.INF
var impact_pose:Array[Vector3]=[]
# A short visual support-foot plant at an accepted receive/kick contact.
# No physics root motion or new physical contact; this anchor is separate
# from the normal locomotion foot anchors.
var contact_support_leg:=-1
var contact_support_world:=Vector3.INF
var contact_support_forward:=Vector3.FORWARD
var contact_support_action:int=AnimBridge.Action.LOCOMOTION

# Cosmetic moisture only; one per-mesh instance value, never kit/material duplication.
var match_wear:=0.0
var stamina_clock_scale:=1.0
const MatchFatigue=preload("res://scripts/match_fatigue.gd")

static var kits:Dictionary={}
static var digit_sheet:ImageTexture
static var shirt_shader:Shader
# Original continuous vector outlines, rasterized once to a high resolution
# single-channel atlas. All athletes share this one texture and shader.
const DIGIT_ATLAS_WIDTH:=2048
const DIGIT_ATLAS_HEIGHT:=512
const DIGIT_CELL_WIDTH:=192
const DIGIT_PATHS:PackedStringArray=[
	"M32 21 Q18 21 18 35 L18 125 Q18 139 32 139 L68 139 Q82 139 82 125 L82 35 Q82 21 68 21 Z",
	"M29 43 L51 22 L51 139 M28 139 L75 139",
	"M18 45 L18 34 Q18 21 31 21 L69 21 Q82 21 82 35 L82 64 Q82 71 75 78 L24 119 Q18 124 18 132 L18 139 L82 139",
	"M19 21 L67 21 Q82 21 82 36 L82 64 Q82 80 66 80 L43 80 M66 80 Q82 80 82 95 L82 124 Q82 139 67 139 L19 139",
	"M68 139 L68 21 M68 21 L17 96 L84 96",
	"M81 21 L21 21 L21 78 L65 78 Q82 78 82 95 L82 123 Q82 139 65 139 L19 139",
	"M80 21 L35 21 Q18 21 18 38 L18 122 Q18 139 35 139 L65 139 Q82 139 82 122 L82 97 Q82 81 65 81 L18 81",
	"M18 21 L82 21 L39 139",
	"M33 21 L67 21 Q82 21 82 36 L82 63 Q82 80 67 80 L33 80 Q18 80 18 63 L18 36 Q18 21 33 21 Z M33 80 L67 80 Q82 80 82 96 L82 124 Q82 139 67 139 L33 139 Q18 139 18 124 L18 96 Q18 80 33 80 Z",
	"M82 79 L35 79 Q18 79 18 63 L18 38 Q18 21 35 21 L65 21 Q82 21 82 38 L82 122 Q82 139 65 139 L21 139"
]

static func make_digit_image() -> Image:
	var svg:="<svg xmlns='http://www.w3.org/2000/svg' width='%d' height='%d' viewBox='0 0 %d %d'>"%[DIGIT_ATLAS_WIDTH,DIGIT_ATLAS_HEIGHT,DIGIT_ATLAS_WIDTH,DIGIT_ATLAS_HEIGHT]
	svg+="<rect width='100%' height='100%' fill='black'/>"
	# Padding on every cell keeps each digit isolated at distant mip levels.
	for n in DIGIT_PATHS.size():
		svg+="<g transform='translate(%d 0) scale(1.92 3.2)'><path d='%s' fill='none' stroke='white' stroke-width='16' stroke-linecap='square' stroke-linejoin='round'/></g>"%[n*DIGIT_CELL_WIDTH,DIGIT_PATHS[n]]
	svg+="</svg>"
	var img:=Image.new()
	var err:=img.load_svg_from_string(svg)
	if err!=OK:
		push_error("Number atlas SVG rasterization failed: %s"%err)
		return img
	img.convert(Image.FORMAT_R8)
	img.generate_mipmaps()
	return img

static func make_digits() -> ImageTexture:
	return ImageTexture.create_from_image(make_digit_image())

func kit(tint:Color) -> ShaderMaterial:
	var secondary:=tint if is_keeper or kit_secondary==Color.TRANSPARENT else kit_secondary
	var pattern:=0 if is_keeper else kit_pattern
	var key:=[tint,jersey_number,secondary,pattern,club_badge]
	if not kits.has(key):
		var fabric:=ShaderMaterial.new()
		if not shirt_shader:
			digit_sheet=make_digits()
			shirt_shader=Shader.new()
			shirt_shader.code="""shader_type spatial;
		uniform sampler2D digits:filter_linear_mipmap,repeat_disable;
		uniform int shirt_no;
		uniform vec4 ink:source_color;
		uniform vec4 team_color:source_color;
		uniform vec4 second_color:source_color;
		uniform int kit_pattern=0;
		uniform sampler2D club_badge_tex:source_color,filter_linear_mipmap,repeat_disable;
		uniform bool has_badge=false;
		uniform float badge_aspect=1.0;
		instance uniform float match_wear : instance_index(0)=0.0;
		instance uniform float cloth_load : instance_index(2)=0.0;
		varying vec3 local;
		void vertex(){local=VERTEX;}
		void fragment(){
			// Low-contrast woven pinstripe, side panels and cuff/neck finishing.
			float band=0.5+0.5*cos((local.x+local.y*0.045)*46.0);
			float sides=smoothstep(0.13,0.21,abs(local.x));
			float footprint=max(fwidth(local.x),fwidth(local.y));
			float edge_aa=clamp(footprint,0.001,0.012);
			float sleeve=smoothstep(0.17,0.21,abs(local.x))*(1.0-smoothstep(0.006,0.010+edge_aa,abs(local.y-1.277)));
			float front=1.0-smoothstep(-0.03,0.015,local.z);
			// A gently curved front neck, higher back and double-stitch trim.
			float neck_y=1.492-0.033*front*(1.0-smoothstep(0.015,0.085,abs(local.x)));
			float collar=(1.0-smoothstep(0.07,0.108,abs(local.x)))*(1.0-smoothstep(0.006,0.012+edge_aa,abs(local.y-neck_y)));
			float shoulder=smoothstep(0.085,0.125,abs(local.x))*(1.0-smoothstep(0.210,0.259,abs(local.x)))*(1.0-smoothstep(0.003,0.006+edge_aa,abs(local.y-(1.445-0.20*abs(local.x)))));
			float side_seam=(1.0-smoothstep(0.003,0.006+edge_aa,abs(abs(local.x)-(0.172+0.016*(local.y-1.10)))))*(1.0-smoothstep(1.29,1.38,local.y));
			float bottom=1.0-smoothstep(0.004,0.010+edge_aa,abs(local.y-0.975));
			float pattern_mask=0.0;
			float aa=max(fwidth(local.x),0.002);
			if(kit_pattern==1){
				float stripe=cos(local.x*32.0);
				pattern_mask=smoothstep(-aa*32.0,aa*32.0,stripe);
			}else if(kit_pattern==2){
				pattern_mask=smoothstep(-aa,aa,local.x);
			}else if(kit_pattern==3){
				float stripe=cos((local.y-1.18)*31.0);
				pattern_mask=smoothstep(-aa*31.0,aa*31.0,stripe);
			}else if(kit_pattern==4){
				pattern_mask=sides*0.86;
			}
			// Back number panel stays primary for readable numbers on stripes.
			float number_panel=step(0.01,local.z)*(1.0-smoothstep(.13,.18,abs(local.x)))*smoothstep(1.05,1.12,local.y)*(1.0-smoothstep(1.43,1.48,local.y));
			pattern_mask*=1.0-number_panel;
			vec3 fabric_color=mix(team_color.rgb,second_color.rgb,pattern_mask);
			// Broad, subdued cloth drape; fade decorative pinstripe at distance.
			float drape=0.5+0.5*cos(local.x*23.0+local.y*8.0+local.z*12.0);
			// Radial fabric tension from arm seams into the waist, soft not
			// uniform stripes. Restrict fine folds to readable close views.
			float underarm_fold=smoothstep(0.105,0.19,abs(local.x))*(1.0-smoothstep(0.20,0.27,abs(local.x)))*smoothstep(1.08,1.20,local.y)*(1.0-smoothstep(1.34,1.43,local.y));
			float waist_fold=(1.0-smoothstep(0.04,0.15,abs(local.y-1.025)))*sides;
			float band_visibility=1.0-smoothstep(0.007,0.019,footprint);
			ALBEDO=fabric_color*(0.94+0.048*band*band_visibility+0.055*drape)*(1.0-0.09*sides);
			ALBEDO*=1.0-0.11*max(shoulder,side_seam)-0.062*underarm_fold-0.045*waist_fold;
			vec3 edge_color=kit_pattern>0 ? second_color.rgb : clamp(team_color.rgb*1.10+vec3(0.075),vec3(0.0),vec3(1.0));
			ALBEDO=mix(ALBEDO,edge_color,max(max(sleeve,collar),bottom)*0.80);
			float weave=sin(local.x*520.0)*sin(local.y*520.0);
			float weave_visibility=1.0-smoothstep(0.0007,0.0030,max(fwidth(local.x),fwidth(local.y)));
			ALBEDO*=1.0+weave*weave_visibility*0.013;
			// Subtle, broad sweat patches on upper torso and underarms; no
			// procedural high-frequency noise or separate transparency passes.
			float torso=smoothstep(1.12,1.27,local.y)*(1.0-smoothstep(1.45,1.55,local.y));
			float center=1.0-smoothstep(0.05,0.21,abs(local.x));
			float underarm=smoothstep(0.13,0.24,abs(local.x))*(1.0-smoothstep(0.27,0.34,abs(local.x)));
			float damp=clamp(match_wear,0.0,1.0)*torso*clamp(0.86*center+0.72*underarm,0.0,1.0);
			ALBEDO*=1.0-0.18*damp;
			float count=shirt_no>=10 ? 2.0 : 1.0;
			vec2 q=vec2(local.x/0.128+count*0.5,(1.395-local.y)/0.255);
			float digit=float(q.x<1.0 && count>1.0 ? shirt_no/10 : shirt_no%10);
			// Keep the sampled footprint continuous across a two-digit seam.
			// The 2048×512 R8 atlas contains ten padded 192×512 cells.
			vec2 uv=vec2((digit+fract(q.x))*192.0/2048.0,q.y);
			vec2 grad_x=dFdx(q)*vec2(192.0/2048.0,1.0);
			vec2 grad_y=dFdy(q)*vec2(192.0/2048.0,1.0);
			float mark=textureGrad(digits,uv,grad_x,grad_y).r;
			if(local.z>0.01 && q.x>=0.0 && q.x<count && q.y>0.0 && q.y<1.0){
				ALBEDO=mix(ALBEDO,ink.rgb,mark);
			}
			// Small chest mark is part of the existing shirt material, never
			// a second mesh. Only actual imported/verified club art is used.
			// Crest belongs on upper chest, not a large distorted square.
			// Fit the supplied aspect inside a 7.4 cm x 8.6 cm window.
			vec2 badge_span=vec2(min(0.074,0.086*badge_aspect),min(0.086,0.074/max(badge_aspect,0.1)));
			vec2 badge_uv=vec2((local.x+0.104)/badge_span.x,(1.405-local.y)/badge_span.y)+vec2(0.5);
			if(has_badge && local.z< -0.015 && badge_uv.x>=0.0 && badge_uv.x<=1.0 && badge_uv.y>=0.0 && badge_uv.y<=1.0){
				vec4 logo=textureGrad(club_badge_tex,badge_uv,dFdx(badge_uv),dFdy(badge_uv));
				ALBEDO=mix(ALBEDO,logo.rgb,logo.a);
			}
			// Fabric load follows actual shoulder/torso motion. World lighting
			// reveals folds instead of baking flat dark stripes onto the jersey.
			// Analytic height gradients need no normal texture, extra mesh or draw.
			float fold_visibility=1.0-smoothstep(0.006,0.024,footprint);
			float tension=clamp(cloth_load,0.0,1.0);
			float fold_phase=local.y*49.0+abs(local.x)*34.0+local.z*17.0+tension*1.7;
			float fold_height=sin(fold_phase)*underarm_fold*(0.00055+0.0022*tension)
				+sin(local.y*68.0-local.x*18.0)*waist_fold*0.0014;
			fold_height=fold_height*fold_visibility+weave*weave_visibility*0.000075;
			// Derivative surface gradient in view space: also valid on skinned
			// surfaces without a dependable UV tangent at a material seam.
			vec3 dpdx=dFdx(VERTEX);
			vec3 dpdy=dFdy(VERTEX);
			vec3 r1=cross(dpdy,NORMAL);
			vec3 r2=cross(NORMAL,dpdx);
			float det=dot(dpdx,r1);
			vec3 gradient=sign(det)*(dFdx(fold_height)*r1+dFdy(fold_height)*r2);
			NORMAL=normalize(NORMAL-gradient/max(abs(det),0.00000001));
			// Retain the established dry/wet roughness range.
			ROUGHNESS=mix(0.78,0.69,damp);
			SPECULAR=0.27;
		}"""
		fabric.shader=shirt_shader
		fabric.set_shader_parameter("digits",digit_sheet)
		fabric.set_shader_parameter("shirt_no",jersey_number)
		fabric.set_shader_parameter("ink",Color("#101d30") if tint.get_luminance()>0.62 else Color.WHITE)
		fabric.set_shader_parameter("team_color",tint)
		fabric.set_shader_parameter("second_color",secondary)
		fabric.set_shader_parameter("kit_pattern",pattern)
		fabric.set_shader_parameter("has_badge",club_badge!=null)
		if club_badge!=null:
			fabric.set_shader_parameter("club_badge_tex",club_badge)
			fabric.set_shader_parameter("badge_aspect",float(club_badge.get_width())/maxf(1.0,float(club_badge.get_height())))
		kits[key]=fabric
	return kits[key]

# Match elapsed seconds and actual stamina, not a synthetic weather clock.
# Optional weather_wetness only consumes a real wetness value if supplied.
static func wear_amount(elapsed_seconds:float, player_stamina:float, weather_wetness:float=0.0) -> float:
	var time_factor:=smoothstep(12.0,185.0,maxf(elapsed_seconds,0.0))
	var fatigue:=1.0-clampf(player_stamina,0.0,1.0)
	var sweat:=time_factor*(0.16+0.84*smoothstep(0.10,0.80,fatigue))
	return clampf(maxf(sweat,clampf(weather_wetness,0.0,1.0)*0.80),0.0,1.0)

# Call at ~1 Hz from the match. Small threshold avoids redundant render
# parameter writes; each athlete can have a different wear value while
# all matching kits still use the same cached ShaderMaterial and atlas.
func set_match_wear(elapsed_seconds:float, player_stamina:float, weather_wetness:float=0.0) -> void:
	var amount:=wear_amount(elapsed_seconds,player_stamina,weather_wetness)
	if absf(amount-match_wear)<0.006 and not (amount==0.0 and match_wear!=0.0):
		return
	match_wear=amount
	if is_instance_valid(athlete_mesh):
		athlete_mesh.set_instance_shader_parameter("match_wear",match_wear)

func mat(color: Color) -> StandardMaterial3D:
	if not material_cache.has(color):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 0.86
		material_cache[color] = m
	return material_cache[color]

func model(parent: Node3D, p: Vector3, mesh: Mesh, color: Color, scale_by := Vector3.ONE) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	if scale_by.length()<0.19:
		instance.visibility_range_end=17
		instance.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.position = p
	instance.scale = scale_by
	instance.material_override = mat(color)
	parent.add_child(instance)
	return instance

func oval(parent: Node3D, p: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	if not mesh_cache.has("oval"):
		var s := SphereMesh.new()
		s.radius = 0.5
		s.height = 1.0
		s.radial_segments = 12
		s.rings = 8
		mesh_cache["oval"] = s
	return model(parent,p,mesh_cache["oval"],color,size)

func joint(parent: Node3D, p: Vector3) -> Node3D:
	var node := Node3D.new()
	node.position = p
	parent.add_child(node)
	return node

func setup(side: int, start: Vector3, keeper: bool, number: int = 9, custom: Dictionary = {},club_color:Color=Color.TRANSPARENT,club_kit:Dictionary={}) -> void:
	identity=custom.duplicate()
	npc_visual_build=AthleteVisuals.npc_build(number,side) if custom.is_empty() else -1
	jersey_number=number
	kick_leg=0 if custom.get("foot","Sağ")=="Sol" else 1
	team = side
	home = start
	position = start
	is_keeper = keeper
	match_original_keeper=keeper
	facing = Vector3(0,0,-1 if side==0 else 1)
	shirt = Color("#2982c9") if side == 0 else Color("#b43b49")
	if club_color.a>0.0:
		shirt=club_color
	match_original_shirt=shirt
	kit_secondary=club_kit.get("secondary",Color.TRANSPARENT)
	kit_pattern=int(club_kit.get("pattern",0))
	club_badge=club_kit.get("badge",null)
	if keeper:
		shirt = Color("#d7b932") if side == 0 else Color("#59ad73")
	shorts = Color("#17283e") if side == 0 else Color("#e8e5dd")
	if not keeper and club_kit.has("shorts"): shorts=club_kit.shorts
	var skins := [Color("#bd845d"),Color("#936143"),Color("#e0ae89"),Color("#734b36")]
	var skin: Color = skins[(number+side)%skins.size()]
	var hair := [Color("#211b19"),Color("#4c3425"),Color("#806441"),Color("#342820")][posmod(number*3+side,4)] as Color
	if not custom.is_empty():
		skin=skins[clampi(int(custom.get("skin",0)),0,skins.size()-1)]
		var colors: Array[Color]=[Color("#29201b"),Color("#70503b"),Color("#b59458"),Color("#d5b46a")]
		hair=colors[clampi(int(custom.get("hair_color",0)),0,colors.size()-1)]
	# A dyed blond top does not bleach eyebrows or beard.
	var brow_color:=Color("#29201b") if int(custom.get("hair_color",0))==3 else hair
	var stature:float=float(custom.get("height",178))/178.0
	var bulk:float=clampf(sqrt(float(custom.get("weight",70))/70.0)/stature,0.81,1.19)
	var stubble:=0.0 if not custom.is_empty() else float(posmod(number+side*2,3))*0.25
	var face:int=clampi(int(custom.get("face",AthleteVisuals.ai_face(number,side))),0,7)
	var beard:int=clampi(int(custom.get("beard",0)),0,3)
	var hairstyle:int=clampi(int(custom.get("hair",AthleteVisuals.ai_hair(number,side))),0,7)
	if beard>0: stubble=0.0
	var boot_color:Color=[Color("#19242d"),Color("#333d46"),Color("#c9cdd0"),Color("#243848")][posmod(number+side*2,4)]
	var hit := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.25*bulk
	capsule.height = 1.78*stature
	hit.shape = capsule
	hit.position.y = 0.89*stature
	add_child(hit)
	collision_layer = 2
	collision_mask = 3
	rig = joint(self,Vector3.ZERO)
	rig.rotation.y = 0.0 if side==0 else PI
	rig.scale=Vector3(bulk,stature,bulk)
	athlete=ATHLETE_SCENE.instantiate()
	rig.add_child(athlete)
	athlete_skeleton=athlete.find_children("*","Skeleton3D",true,false)[0]
	torso_bone=athlete_skeleton.find_bone("torso")
	head_bone=athlete_skeleton.find_bone("head")
	athlete_mesh=athlete.find_children("*","MeshInstance3D",true,false)[0]
	var original_body:Mesh=athlete_mesh.mesh
	athlete_mesh.mesh=AthleteVisuals.npc_body(original_body,AthleteVisuals.npc_build(number,side)) if custom.is_empty() else AthleteVisuals.face_mesh(original_body,face)
	for j in athlete_mesh.mesh.get_surface_count():
		var material_name:String=athlete_mesh.mesh.surface_get_material(j).resource_name
		match material_name:
			"skin": athlete_mesh.set_surface_override_material(j,AthleteVisuals.skin(skin,brow_color,stubble,face,beard,hairstyle))
			"shirt": athlete_mesh.set_surface_override_material(j,kit(shirt))
			"socks": athlete_mesh.set_surface_override_material(j,AthleteVisuals.apparel(shirt,1))
			"shorts": athlete_mesh.set_surface_override_material(j,AthleteVisuals.apparel(shorts,0))
			"boots": athlete_mesh.set_surface_override_material(j,AthleteVisuals.boots(boot_color))
	athlete_mesh.set_instance_shader_parameter("match_wear",match_wear)
	athlete_mesh.set_instance_shader_parameter("keeper_kit",is_keeper)
	var head_attachment:=BoneAttachment3D.new()
	head_attachment.bone_name="head"
	athlete_skeleton.add_child(head_attachment)
	AthleteVisuals.add_hair(head_attachment,original_body,hairstyle,hair)
	var face_scale:Vector3=AthleteVisuals.proportional_head(face,bulk,stature)
	athlete_skeleton.set_bone_pose_scale(athlete_skeleton.find_bone("head"),face_scale)
	# Invisible joint control nodes feed the real weighted mesh (no legacy shell pieces).
	for i in [-1,1]:
		var leg:=joint(rig,Vector3(i*0.095,HIP_Y,0))
		legs.append(leg)
		var knee:=joint(leg,Vector3(0,-THIGH,0))
		knees.append(knee)
		ankles.append(joint(knee,Vector3(0,-SHIN,0)))
		var arm:=joint(rig,Vector3(i*0.215,1.39,0))
		arms.append(arm)
		arm.rotation.z=i*0.09
		elbows.append(joint(arm,Vector3(0,-0.29,0)))
		elbows[-1].rotation.x=0.15
	for side_name in ["L","R"]:
		for part in ["thigh_","shin_","foot_","upper_","lower_","hand_"]:
			joint_bones.append(athlete_skeleton.find_bone(part+side_name))
	sync_skin()

# Presentation-only mocap selection, not a physical action or saved setting.
var mocap_clip_id:=""
var mocap_weight:=0.0
var mocap_kick_frames:=0
var mocap_gait_frames:=0
var mocap_extra_frames:=0
var mocap_brake_elapsed:=1.0
var mocap_brake_strength:=0.0
var mocap_brake_latched:=false
var mocap_previous_pace:=0.0

# Upper-body reference only: contact limbs, physical root and stride IK
# remain authoritative. Captured non-football actions are explicitly
# labeled reference motions in the source manifest.
func blend_cmu_upper(clip:String,segment:String,t:float,weight:float,mirror:=false,torso_weight:=0.0)->void:
	for j in range(2):
		var base:=1+j*5
		arms[j].rotation=CMUMotion.blend_pose(arms[j].rotation,CMUMotion.sample(clip,segment,t,base+3,mirror),weight)
		elbows[j].rotation=CMUMotion.blend_pose(elbows[j].rotation,CMUMotion.sample(clip,segment,t,base+4,mirror),weight)
	if torso_weight>0.0:
		upper_balance=CMUMotion.blend_pose(upper_balance,CMUMotion.sample(clip,segment,t,0,mirror),weight*torso_weight)
	mocap_clip_id=clip
	mocap_weight=maxf(mocap_weight,weight)

func apply_cmu_motion(visual_pace:float,delta:float,action_base:bool=false)->void:
	mocap_clip_id=""
	mocap_weight=0.0
	var previous_pace:=mocap_previous_pace
	mocap_previous_pace=visual_pace
	if not action_base and (anim_bridge.active!=AnimBridge.Action.LOCOMOTION or is_keeper or slide_phase()!=SlidePhase.NONE):
		mocap_brake_elapsed=1.0
		mocap_brake_latched=false
	if discipline_dismissed or (slide_phase()!=SlidePhase.NONE and not action_base): return
	if is_keeper:
		# Real overhead grab reference only AFTER a high two-handed punch.
		# The contact frame/glove reach and ball outcome stay untouched.
		if anim_bridge.active==AnimBridge.Action.SAVE and save_form=="punch" and save_height>1.10 and not keeper_hands and save_time>0.0:
			var t:=clampf(1.0-save_time/0.38,0.0,1.0)
			var w:=0.52*smoothstep(0.20,0.38,t)*(1.0-smoothstep(0.68,0.95,t))
			if w>0.01:
				blend_cmu_upper("high_reach","motion",clampf((t-0.20)/0.75,0.0,1.0),w)
				mocap_extra_frames+=1
		elif anim_bridge.active==AnimBridge.Action.LOCOMOTION and not keeper_hands and dive_time<=0.0 and save_time<=0.0 and visual_pace>0.7 and visual_pace<4.2:
			var shuffle:=smoothstep(0.7,1.7,visual_pace)*(1.0-smoothstep(3.1,4.2,visual_pace))*0.24
			if shuffle>0.01:
				blend_cmu_upper("careful_run","motion",phase,shuffle)
				mocap_extra_frames+=1
		return
	if not action_base and anim_bridge.active==AnimBridge.Action.HEADER and header_time>0.0 and header_form!="dive":
		# A running leap supplies captured arm swing through takeoff and
		# landing. Head angle, height and the real impact are not modified.
		var t:=clampf(1.0-header_time/HEADER_DURATION,0.0,1.0)
		var w:=0.55*smoothstep(0.04,0.22,t)*(1.0-smoothstep(0.74,0.98,t))
		if w>0.01:
			blend_cmu_upper("run_leap","motion",t,w,anim_bridge.side<0)
			mocap_extra_frames+=1
		return
	if anim_bridge.active in [AnimBridge.Action.PASS,AnimBridge.Action.SHOOT] and anim_bridge.cross:
		# The actual soccer capture is a generic kick, not a proven cross.
		# Blend only arms/torso so the authored cross foot angle stays intact.
		var winding:=anim_bridge.windup_ticks>0
		var segment:="wind" if winding else "follow"
		var t:=anim_bridge.windup_progress() if winding else anim_bridge.follow_progress()
		var w:=0.62*(smoothstep(0.0,0.38,t)*(1.0-smoothstep(0.76,1.0,t)) if winding else smoothstep(0.10,0.30,t)*(1.0-smoothstep(0.74,1.0,t)))
		if w>0.01:
			blend_cmu_upper(CMUMotion.RIGHT_KICK_D,segment,t,w,striking_foot()==0,0.20)
			mocap_extra_frames+=1
			if winding: fit_windup_support()
		return
	if anim_bridge.active in [AnimBridge.Action.PASS,AnimBridge.Action.SHOOT] and not anim_bridge.cross and anim_bridge.technique in ["","NORMAL","GÜÇ","POWER","SERT"]:
		var is_pass:=anim_bridge.active==AnimBridge.Action.PASS
		var clip:=CMUMotion.RIGHT_KICK_C if is_pass else (CMUMotion.RIGHT_KICK_B if kick_power>0.72 else (CMUMotion.RIGHT_KICK_D if kick_power>=0.35 and kick_power<=0.68 else CMUMotion.RIGHT_KICK_A))
		var winding:=anim_bridge.windup_ticks>0
		var segment:="wind" if winding else "follow"
		var t:=anim_bridge.windup_progress() if winding else anim_bridge.follow_progress()
		# Recorded strike proxy retimed onto authoritative kick clock;
		# real contact IK still owns the impact frame.
		var weight:=smoothstep(0.0,0.38,t)*(1.0-smoothstep(0.76,1.0,t)) if winding else smoothstep(0.10,0.34,t)*(1.0-smoothstep(0.70,1.0,t))
		weight*=0.46 if is_pass else 0.82
		if weight<=0.0001: return
		var mirror:=striking_foot()==0
		var kick_offset:=1+striking_foot()*5
		blend_cmu_upper(clip,segment,t,weight,mirror,0.40)
		# Only swinging leg driven by capture; the support foot solver
		# remains responsible for stance and actual contact.
		legs[striking_foot()].rotation=CMUMotion.blend_pose(legs[striking_foot()].rotation,CMUMotion.sample(clip,segment,t,kick_offset,mirror),weight)
		knees[striking_foot()].rotation=CMUMotion.blend_pose(knees[striking_foot()].rotation,CMUMotion.sample(clip,segment,t,kick_offset+1,mirror),weight)
		ankles[striking_foot()].rotation=CMUMotion.blend_pose(ankles[striking_foot()].rotation,CMUMotion.sample(clip,segment,t,kick_offset+2,mirror),weight)
		if winding and windup_anchor.is_finite(): solve_ankle(1-striking_foot(),windup_anchor)
		mocap_kick_frames+=1
		if clip==CMUMotion.RIGHT_KICK_D: mocap_extra_frames+=1
		return
	# Actual measured locomotion and eligible pose states only. Incoming
	# touch preparation, wall, shielding and genuine action poses win.
	if (anim_bridge.active!=AnimBridge.Action.LOCOMOTION and not action_base) or (header_time>0 and not action_base) or wall_time>0 or charge_pose>0.02 or shield_weight>0.01 or signal_time>0 or prepare_time>0 or block_time>0:
		mocap_brake_elapsed=1.0
		return
	if visual_pace<0.18 or visual_pace>previous_pace+0.35:
		mocap_brake_elapsed=1.0
		mocap_brake_latched=false
	if locomotion.brake<0.08: mocap_brake_latched=false
	if not mocap_brake_latched and mocap_brake_elapsed>=1.0 and previous_pace>1.8 and visual_pace>0.18 and previous_pace-visual_pace>0.10 and locomotion.brake>0.12:
		mocap_brake_elapsed=0.0
		mocap_brake_latched=true
		mocap_brake_strength=smoothstep(1.8,4.0,previous_pace)
	if mocap_brake_elapsed<1.0:
		mocap_brake_elapsed=minf(1.0,mocap_brake_elapsed+maxf(0.0,delta)/0.50)
		var t:=mocap_brake_elapsed
		var w:=0.74*mocap_brake_strength*smoothstep(0.0,0.15,t)*(1.0-smoothstep(0.68,1.0,t))*smoothstep(0.18,0.70,visual_pace)
		if w>0.01:
			blend_cmu_upper("jog_stop","motion",t,w,false,0.36)
			mocap_extra_frames+=1
			return
	if visual_pace<0.55: return
	var turn_weight:=0.76*smoothstep(0.10,0.60,absf(locomotion.turn))*smoothstep(0.65,2.1,visual_pace)*smoothstep(0.05,0.62,locomotion.direction.x)*(1.0-0.7*locomotion.brake)
	if turn_weight>0.04:
		# Recorded curve turns left. Sagittal mirror supplies right turns.
		blend_cmu_upper("turn_run","cycle",locomotion.phase,turn_weight,locomotion.turn>0.0,0.34)
		mocap_extra_frames+=1
		mocap_gait_frames+=1
		return
	var careful_weight:=0.65*smoothstep(0.22,0.70,dribble_weight)*smoothstep(0.65,1.8,visual_pace)*(1.0-smoothstep(4.0,5.5,visual_pace))*smoothstep(0.35,0.85,locomotion.direction.x)*(1.0-locomotion.brake)
	if careful_weight>0.04:
		blend_cmu_upper("careful_run","cycle",locomotion.phase,careful_weight,false,0.27)
		mocap_extra_frames+=1
		mocap_gait_frames+=1
		return
	# Ordinary captured gait, existing phase and mode preserved.
	var weight:=smoothstep(0.55,2.0,visual_pace)*smoothstep(0.45,0.9,locomotion.direction.x)*(1.0-0.7*absf(locomotion.turn))*(1.0-0.75*locomotion.brake)
	weight*=0.58
	if weight<=0.01: return
	var run:=locomotion.run_blend
	for j in range(2):
		var base:=1+j*5
		var a:=CMUMotion.sample("walk","cycle",locomotion.phase,base+3).slerp(CMUMotion.sample("run","cycle",locomotion.phase,base+3),run)
		var b:=CMUMotion.sample("walk","cycle",locomotion.phase,base+4).slerp(CMUMotion.sample("run","cycle",locomotion.phase,base+4),run)
		arms[j].rotation=CMUMotion.blend_pose(arms[j].rotation,a,weight)
		elbows[j].rotation=CMUMotion.blend_pose(elbows[j].rotation,b,weight)
	mocap_clip_id="run" if run>0.5 else "walk"
	mocap_weight=weight
	mocap_gait_frames+=1

var coalesce_skin_uploads:=false
var skin_pose_pending:=false
var skin_uploads:=0
var cloth_load:=0.0
var cloth_uploads:=0
var skin_coalesced:=0

func set_skin_coalescing(enabled:bool)->void:
	if not enabled: flush_skin_pose()
	coalesce_skin_uploads=enabled

func flush_skin_pose()->void:
	if skin_pose_pending: sync_skin()

func set_close_detail(enabled:bool)->bool:
	if enabled:
		if is_instance_valid(detail_rig): return true
		if not is_instance_valid(athlete_mesh) or discipline_dismissed: return false
		flush_skin_pose()
		var detailed:=CloseRig.new()
		detailed.name="ClosePresentationRig"
		add_child(detailed)
		if not detailed.setup(self):
			remove_child(detailed)
			detailed.free()
			return false
		detail_rig=detailed
		detail_original_visible=athlete_mesh.visible
		detail_rig.sync(self,1.0/60.0)
		athlete_mesh.hide()
		return true
	if is_instance_valid(detail_rig):
		remove_child(detail_rig)
		detail_rig.free()
		detail_rig=null
		if is_instance_valid(athlete_mesh): athlete_mesh.visible=detail_original_visible
	return false

func sync_close_detail(dt:float)->void:
	if is_instance_valid(detail_rig):
		flush_skin_pose()
		detail_rig.sync(self,dt)

func sync_skin() -> void:
	skin_pose_pending=false
	# The imported glTF bones are aligned to the same local axes as the joint control nodes.
	if not is_instance_valid(athlete_skeleton):
		return
	skin_uploads+=1
	# Quantised real body load: at most 9 values, same material on both LODs.
	# Headless physics skips render-only instance uploads.
	if DisplayServer.get_name()!="headless" and is_instance_valid(athlete_mesh):
		var wanted:=snappedf(clampf(locomotion.activity*0.36+locomotion.pivot_load*0.36+absf(upper_balance.x)*0.8+absf(upper_balance.z)*0.5,0.0,1.0),0.125)
		if wanted!=cloth_load:
			cloth_load=wanted
			athlete_mesh.set_instance_shader_parameter("cloth_load",cloth_load)
			cloth_uploads+=1
	# Upper-body counterrotation on the existing weighted torso. Thighs
	# compensate its rotation so the stance leg is not dragged by shoulders.
	# Hip offset still follows the pelvis naturally; there is no second skin.
	var upper:=Quaternion.from_euler(upper_balance)
	var compensate:=upper.inverse()
	if torso_bone>=0: athlete_skeleton.set_bone_pose_rotation(torso_bone,upper)
	if head_bone>=0:
		var glance:=visual_attention if anim_bridge.active==AnimBridge.Action.LOCOMOTION and prepare_time<=0.0 and slide_phase()==SlidePhase.NONE and header_time<=0.0 else Vector2.ZERO
		athlete_skeleton.set_bone_pose_rotation(head_bone,Quaternion.from_euler(-upper_balance*0.58+Vector3(glance.y,glance.x,0.0)))
	for i in range(2):
		# Identical setter order and rotations, but no temporary joint arrays
		# or inner Variant loop on every one of 22 athletes' physics ticks.
		var first:=i*6
		athlete_skeleton.set_bone_pose_rotation(joint_bones[first],compensate*Quaternion.from_euler(legs[i].rotation))
		athlete_skeleton.set_bone_pose_rotation(joint_bones[first+1],Quaternion.from_euler(knees[i].rotation))
		athlete_skeleton.set_bone_pose_rotation(joint_bones[first+2],Quaternion.from_euler(ankles[i].rotation))
		athlete_skeleton.set_bone_pose_rotation(joint_bones[first+3],Quaternion.from_euler(arms[i].rotation))
		athlete_skeleton.set_bone_pose_rotation(joint_bones[first+4],Quaternion.from_euler(elbows[i].rotation))
		var wrist:=Quaternion.IDENTITY
		if not is_keeper and anim_bridge.active==AnimBridge.Action.LOCOMOTION and slide_phase()==SlidePhase.NONE:
			wrist=MotionDetail.wrist(elbows[i].rotation.x,arms[i].rotation.x,float(2*i-1),maxf(locomotion.activity,0.35 if celebration_style!="" else 0.0))
		athlete_skeleton.set_bone_pose_rotation(joint_bones[first+5],wrist)

enum SlidePhase { NONE, ENTRY, SCRAPE, GETUP }

func slide_phase()->SlidePhase:
	if slide_time>0.34: return SlidePhase.ENTRY
	if slide_time>0: return SlidePhase.SCRAPE
	if slide_recovery>0: return SlidePhase.GETUP
	return SlidePhase.NONE

var block_time:=0.0
var block_leg:=0

func block_contact(point:Vector3)->void:
	if is_keeper or slide_phase()!=SlidePhase.NONE or anim_bridge.active!=AnimBridge.Action.LOCOMOTION: return
	block_leg=1 if (point-position).dot(facing.cross(Vector3.UP))>0 else 0
	block_time=0.20
	pose_block(1.0)
	sync_skin()

func pose_block(weight:float)->void:
	var side:=2*block_leg-1
	legs[block_leg].rotation.x=lerpf(legs[block_leg].rotation.x,0.48,weight)
	legs[block_leg].rotation.z=lerpf(legs[block_leg].rotation.z,side*0.42,weight)
	knees[block_leg].rotation.x=lerpf(knees[block_leg].rotation.x,-0.36,weight)
	upper_balance.z=-side*0.19*weight

func begin_tackle(direction: Vector3, sliding: bool) -> bool:
	if tackle_cooldown>0 or slide_time>0 or stamina<0.12:
		return false
	var d := Vector3(direction.x,0,direction.z).normalized()
	if d==Vector3.ZERO:
		d=facing
	tackle_cooldown = 1.35 if sliding else 0.65
	tackle_time = 0.25
	if anim_bridge.trigger(AnimBridge.Action.TACKLE,0.46 if sliding else 0.25,0.8 if sliding else 0.5):
		clear_contact_support()
	if sliding:
		slide_time=0.46
		slide_recovery=0.40
		slide_direction=d
		slide_resolved=false
		stamina=maxf(0.0,stamina-0.13*stamina_clock_scale)
	else:
		stamina=maxf(0.0,stamina-0.045*stamina_clock_scale)
	return true

func tackle_contact()->void:
	if anim_bridge.active!=AnimBridge.Action.TACKLE or not anim_bridge.contact(): return
	if slide_time>0:
		legs[0].rotation.x=1.17
		knees[0].rotation.x=-0.12
	else:
		legs[kick_leg].rotation.x=0.62
		knees[kick_leg].rotation.x=-0.28
	sync_skin()

var shield_axis:=Vector3.ZERO
var shield_weight:=0.0
var signal_time:=0.0
var signal_run:=false

# A proven capsule shoulder impact can affect the weighted upper body without
# moving its collision root or modifying any physical action/contact clock.
var shoulder_reaction:=Vector3.ZERO
var shoulder_reaction_strength:=0.0
var shoulder_reaction_time:=0.0
const SHOULDER_REACTION_SECONDS:=0.28

func begin_shoulder_reaction(direction:Vector3,force:float,absorbing:bool)->void:
	if is_keeper or slide_phase()!=SlidePhase.NONE or header_time>0.0: return
	var planar:=Vector3(direction.x,0,direction.z)
	if planar.length_squared()<0.01: return
	shoulder_reaction=planar.normalized()
	var load:=clampf((force-1.6)/5.0,0.18,1.0)
	shoulder_reaction_strength=load*(1.0 if absorbing else 0.52)
	shoulder_reaction_time=SHOULDER_REACTION_SECONDS

func apply_shoulder_reaction(delta:float)->void:
	if shoulder_reaction_time<=0.0: return
	shoulder_reaction_time=maxf(0.0,shoulder_reaction_time-delta)
	if anim_bridge.active!=AnimBridge.Action.LOCOMOTION or slide_phase()!=SlidePhase.NONE or header_time>0.0 or charge_pose>0.02: return
	var t:=1.0-shoulder_reaction_time/SHOULDER_REACTION_SECONDS
	var load:=smoothstep(0.0,0.16,t)*(1.0-smoothstep(0.30,1.0,t))*shoulder_reaction_strength
	var local:=rig.global_basis.inverse()*shoulder_reaction
	var side:=clampf(local.x,-1.0,1.0)
	var fore:=clampf(-local.z,-1.0,1.0)
	upper_balance.z-=side*0.24*load
	upper_balance.y+=side*0.22*load
	upper_balance.x-=fore*0.16*load
	# Bounded damped follow-through after the accepted physical shoulder
	# impulse; the weighted torso rebounds while the feet keep their IK.
	var rebound:=sin(TAU*t)*exp(-4.2*t)*smoothstep(0.0,0.12,t)*(1.0-smoothstep(0.72,1.0,t))*shoulder_reaction_strength
	upper_balance.z-=side*0.09*rebound
	upper_balance.x-=fore*0.06*rebound
	for j in 2:
		var brace:=0.60+float(2*j-1)*side*0.28
		arms[j].rotation.z=lerpf(arms[j].rotation.z,(2*j-1)*(0.38+0.28*brace),load)
		arms[j].rotation.x=lerpf(arms[j].rotation.x,0.32+0.15*brace,load)
		elbows[j].rotation.x=lerpf(elbows[j].rotation.x,0.80+0.32*brace,load)
		# The near arm braces while the far arm counterbalances the load.
		arms[j].rotation.y=lerpf(arms[j].rotation.y,side*0.18*float(2*j-1),load)

func protect_from(opponent:CharacterBody3D,ball_point:Vector3=Vector3.INF)->void:
	shield_axis=Vector3.ZERO
	shield_weight=0.0
	if opponent==null or is_keeper or charge_pose>0 or anim_bridge.active!=AnimBridge.Action.LOCOMOTION: return
	var away:=position-opponent.position
	away.y=0
	if away.length_squared()<0.01 or away.length_squared()>2.25: return
	if facing.dot(away.normalized())< -0.35: return
	var shelter:=away.normalized()
	var ball_shelter:=1.0
	if ball_point.is_finite():
		var offset:=ball_point-position
		offset.y=0.0
		# A shield cannot drag the exposed ball through the athlete or
		# protect a ball outside the actual controlling boot pocket.
		if offset.length()>1.10 or offset.length()<0.12: return
		ball_shelter=smoothstep(0.05,0.50,offset.normalized().dot(shelter))
		if ball_shelter<=0.01: return
	var advantage:float=skill("physical")-opponent.skill("physical")+rig.scale.y-opponent.rig.scale.y
	shield_weight=clampf(0.68+advantage,0.35,1.0)*smoothstep(-0.1,0.85,facing.dot(shelter))*ball_shelter
	if shield_weight>0.01: shield_axis=shelter

func ask_ball(run:bool)->void:
	signal_run=run
	signal_time=0.68

func rest_pose()->void:
	upper_balance=Vector3(-0.61,0,0)
	for j in range(2):
		arms[j].rotation=Vector3(-0.42,0,(2*j-1)*0.12)
		elbows[j].rotation.x=0.38
	sync_skin()

func lost_control()->void:
	var cancel_pose:=anim_bridge.active in [AnimBridge.Action.RECEIVE,AnimBridge.Action.FEINT] or anim_bridge.windup_ticks>0
	if cancel_pose:
		start_pose_transition()
	cancel_kick_windup()
	clear_preparation()
	keeper_hands=false
	protect_from(null)
	charge_pose=0.0
	anim_bridge.possession_lost()
	if anim_bridge.active!=AnimBridge.Action.PASS or technique!="one_touch_redirect": clear_receive_visual()

func blocked_kick()->void:
	if anim_bridge.active==AnimBridge.Action.SHOOT:
		start_pose_transition()
		kick_time=0.0
		anim_bridge.clear()

# Goal celebrations are a render-only overlay on the existing weighted skin.
# Never call drive(), alter stamina, advance the locomotion/contact phase, or
# change the CharacterBody transform from this path. Match restart owns its
# normal clock and player positions; only the rig is temporarily presented
# at its real pre-restart location.
const CELEBRATION_DURATION:=0.90
const MotionDetail=preload("res://scripts/athlete_motion_detail.gd")
var breath_clock:=0.0
var celebration_style:=""
var celebration_elapsed:=0.0
var celebration_origin:=Vector3.ZERO
var celebration_heading:=Vector3.FORWARD
var celebration_slide:=0.0
var celebration_yaw:=0.0
var celebration_restore:Dictionary={}

func begin_celebration(style:String,origin:Vector3,heading:Vector3,slide:float=0.0)->bool:
	if is_keeper or style not in ["knee_slide","arms_wide","team_response","team_embrace","fist_pump","victory_jump","disappointed"] or not is_instance_valid(rig):
		return false
	cancel_celebration()
	var joints:Array[Vector3]=[]
	for j in range(2):
		joints.append_array([legs[j].rotation,knees[j].rotation,ankles[j].rotation,arms[j].rotation,elbows[j].rotation])
	celebration_restore={"rig":rig.transform,"upper":upper_balance,"joints":joints}
	celebration_style=style
	celebration_origin=origin
	celebration_heading=Vector3(heading.x,0,heading.z).normalized()
	if celebration_heading.is_zero_approx(): celebration_heading=facing
	celebration_yaw=atan2(-celebration_heading.x,-celebration_heading.z)
	celebration_elapsed=0.0
	celebration_slide=clampf(slide,0.0,0.85)
	celebration_step(0.0)
	return true

func celebration_step(delta:float)->void:
	if celebration_style=="": return
	celebration_elapsed=minf(CELEBRATION_DURATION,celebration_elapsed+maxf(delta,0.0))
	if celebration_elapsed>=CELEBRATION_DURATION:
		cancel_celebration()
		return
	var t:=celebration_elapsed/CELEBRATION_DURATION
	var w:=smoothstep(0.0,0.18,t)*(1.0-smoothstep(0.70,1.0,t))
	var saved:Transform3D=celebration_restore.rig
	var base_pose:Array=celebration_restore.joints
	rig.transform=saved
	var progress:=smoothstep(0.08,0.64,t)
	# Render-only translation stays bounded inside the pitch, never affecting
	# collision body, velocity, facing, contact tests or kickoff formation.
	var world_visual:=celebration_origin+celebration_heading*celebration_slide*progress
	rig.position=to_local(world_visual)
	rig.rotation.y=celebration_yaw
	var knees_down:=w if celebration_style=="knee_slide" else 0.0
	rig.position.y-=0.49*knees_down*rig.scale.y
	rig.rotation.x=-0.23*knees_down
	upper_balance=Vector3(-0.08*w,0.0,0.0)
	for j in range(2):
		var lr:=float(2*j-1)
		legs[j].rotation=Vector3(0.30*knees_down,0.0,lr*0.12*knees_down)
		knees[j].rotation=Vector3(-1.60*knees_down,0.0,0.0)
		ankles[j].rotation=Vector3(0.60*knees_down,0.0,0.0)
		var spread:=1.47 if celebration_style!="team_response" else 0.95
		var lift:=0.38 if celebration_style!="team_response" else 1.10
		arms[j].rotation=Vector3(lift*w,0.0,lr*spread*w)
		elbows[j].rotation=Vector3((0.20 if celebration_style!="team_response" else 0.78)*w,0.0,0.0)
		if celebration_style=="fist_pump" or celebration_style=="victory_jump":
			var lead:=j==kick_leg
			arms[j].rotation=Vector3(1.65 if lead else 0.57,0.0,lr*(0.70 if lead else 0.42))
			elbows[j].rotation.x=(1.45 if lead else 0.80)+0.25*sin(TAU*t) if lead else 0.75
			if celebration_style=="victory_jump":
				var crouch:=sin(PI*clampf(t/0.26,0.0,1.0))*(1.0-smoothstep(0.25,0.35,t))
				var landing:=sin(PI*clampf((t-0.64)/0.22,0.0,1.0))
				legs[j].rotation.x=0.36*maxf(crouch,landing)
				knees[j].rotation.x=-0.72*maxf(crouch,landing)
		elif celebration_style=="team_embrace":
			# Both actors face each other and close on the shared midpoint;
			# the arms reach at shoulder height and wrap, not a generic cheer.
			var wrap:=smoothstep(0.16,0.52,t)
			arms[j].rotation=Vector3(1.48,lr*0.15,lr*lerpf(0.78,0.40,wrap))
			elbows[j].rotation=Vector3(lerpf(0.18,1.05,wrap),0.0,-lr*0.15*wrap)
		elif celebration_style=="disappointed":
			arms[j].rotation=Vector3(2.08,0.0,lr*0.52)
			elbows[j].rotation=Vector3(1.40,0.0,-lr*0.18)
		# Fade the pose against the exact restart pose rather than advancing the
		# ordinary locomotion clocks during a stoppage.
		legs[j].rotation=Vector3(base_pose[j*5]).lerp(legs[j].rotation,w)
		knees[j].rotation=Vector3(base_pose[j*5+1]).lerp(knees[j].rotation,w)
		ankles[j].rotation=Vector3(base_pose[j*5+2]).lerp(ankles[j].rotation,w)
		arms[j].rotation=Vector3(base_pose[j*5+3]).lerp(arms[j].rotation,w)
		elbows[j].rotation=Vector3(base_pose[j*5+4]).lerp(elbows[j].rotation,w)
	if celebration_style=="victory_jump":
		var crouch:=sin(PI*clampf(t/0.26,0.0,1.0))
		var landing:=sin(PI*clampf((t-0.64)/0.22,0.0,1.0))
		rig.position.y+=rig.scale.y*(0.28*sin(PI*clampf((t-0.26)/0.40,0.0,1.0))-0.12*maxf(crouch,landing))
		upper_balance.x=-0.12*w
	elif celebration_style=="disappointed":
		upper_balance.x=-0.26*w
	if is_instance_valid(athlete_mesh):
		athlete_mesh.set_instance_shader_parameter("reaction_expression",-w if celebration_style=="disappointed" else w)
	sync_skin()

func cancel_celebration()->void:
	if celebration_style=="": return
	if not celebration_restore.is_empty() and is_instance_valid(rig):
		rig.transform=celebration_restore.rig
		upper_balance=celebration_restore.upper
		var saved:Array=celebration_restore.joints
		for j in range(2):
			legs[j].rotation=saved[j*5]
			knees[j].rotation=saved[j*5+1]
			ankles[j].rotation=saved[j*5+2]
			arms[j].rotation=saved[j*5+3]
			elbows[j].rotation=saved[j*5+4]
		sync_skin()
	celebration_restore.clear()
	if is_instance_valid(athlete_mesh): athlete_mesh.set_instance_shader_parameter("reaction_expression",0.0)
	celebration_style=""
	celebration_elapsed=0.0

func clear_tackle() -> void:
	shoulder_reaction=Vector3.ZERO
	shoulder_reaction_strength=0.0
	shoulder_reaction_time=0.0
	keeper_visual_extension=0.0
	keeper_visual_side=0.0
	keeper_visual_height=1.0
	visual_attention_target=Vector3.INF
	visual_attention=Vector2.ZERO
	visual_arm_activity=0.0
	clear_directional_turn()
	locomotion.clear_pivot()
	clear_contact_support()
	clear_receive_visual()
	cancel_kick_windup()
	clear_preparation()
	clear_foot_anchors()
	pose_from.clear()
	pose_blend_time=0.0
	impact_pose.clear()
	impact_leg=-1
	impact_target=Vector3.INF
	impact_foot=Vector3.INF
	cancel_celebration()
	keeper_hands=false
	keeper_hold_target=Vector3.INF
	keeper_hold_blend=0.0
	keeper_hold_rotations.clear()
	save_time=0.0
	glove_impact_pose.clear()
	glove_impact_target=Vector3.INF
	visual_dribble_target=Vector3.INF
	visual_dribble_tap_leg=-1
	visual_dribble_tap_weight=0.0
	visual_dribble_load=0.0
	wall_time=0
	block_time=0
	rig.position.z=0
	rig.position.x=0
	rig.rotation.z=0
	protect_from(null)
	signal_time=0
	charge_pose=0.0
	kick_time=0.0
	technique=""
	dive_time=0.0
	slide_time=0
	slide_recovery=0
	tackle_time=0
	tackle_cooldown=0
	slide_resolved=false
	rig.position.y=0
	rig.rotation.x=0
	anim_bridge.clear()
	upper_balance=Vector3.ZERO
	header_time=0.0
	header_resolved=false
	header_follow=0.0
	if not is_keeper: jump_height=0.0

var wall_time:=0.0
var header_form:="jump_fwd"
# Render-only, eased neck/torso reaction after the physics header resolves.
var header_follow:=0.0

func header_arc()->float:
	return sin(PI*clampf(header_time/HEADER_DURATION,0,1))

func header_reach()->float:
	if header_form!="dive": return 0.12
	var angle:=0.4*header_arc()
	return 1.69*rig.scale.y*sin(angle)+0.12*cos(angle)

func begin_header(direction:Vector3,arrival:Vector3=Vector3.ZERO,incoming:Vector3=Vector3.ZERO) -> bool:
	if is_keeper or header_lock>0.0 or slide_time>0.0 or stamina<0.12:
		return false
	var local_ball:=arrival-position
	var incoming_flat:=Vector3(incoming.x,0,incoming.z)
	header_form="jump_fwd"
	header_follow=0.0
	if arrival!=Vector3.ZERO and local_ball.y<1.69*rig.scale.y+0.24 and local_ball.dot(facing)>0.38 and velocity.dot(facing)>1.6:
		header_form="dive"
	elif incoming_flat.length()>5 and absf(incoming_flat.normalized().dot(direction.normalized()))<0.58:
		header_form="glance"
	header_time=HEADER_DURATION
	header_lock=0.98
	header_direction=direction.normalized()
	header_resolved=false
	stamina=maxf(0.0,stamina-0.035*stamina_clock_scale)
	if anim_bridge.trigger(AnimBridge.Action.HEADER,HEADER_DURATION,0.8,signf(incoming_flat.dot(facing.cross(Vector3.UP))),header_form):
		clear_contact_support()
	return true

func header_height() -> float:
	var arc:=header_arc() if header_form=="dive" else 0.0
	return position.y+1.69*rig.scale.y*cos(0.4*arc)+jump_height-0.37*arc-0.12*sin(0.4*arc)

func header_ready() -> bool:
	return header_time>0.0 and not header_resolved and jump_height>0.09

# Below the exhaustion floor, recover at ordinary running pace until there
# is enough energy to sustain another sprint. Holding the button cannot
# repeatedly enter/exit sprint on consecutive physics ticks.
var sprint_recovery_locked:=false
func halftime_recovery()->void:
	stamina=MatchFatigue.halftime(stamina,skill("stamina"))
	if stamina>=0.22: sprint_recovery_locked=false

func sprint_available()->bool:
	return stamina>=0.22 if sprint_recovery_locked else stamina>0.09

func available_run_speed()->float:
	return lerpf(5.6,7.4,smoothstep(0.08,0.46,stamina))*skill("speed") if sprint_available() else 5.0*skill("speed")

func fatigue_acceleration() -> float:
	return lerpf(0.66,1.0,smoothstep(0.08,0.46,stamina))

var keeper_hands:=false
var keeper_hold_target:=Vector3.INF
var npc_visual_build:=-1
var keeper_hold_blend:=0.0
var keeper_hold_rotations:Array[Quaternion]=[]
var save_form:="dive_low"
var glove_impact_target:=Vector3.INF
var glove_impact_pose:Array[Vector3]=[]
var glove_impact_weights:=[false,false]
var glove_impact_elapsed:=0.0
var glove_dive_scale:=1.0

# Render-only authored follow-through curves. Physics owns the save event,
# reach, latch and rebound. A keeper in the opposite goal mirrors bones in local
# space, while rig translation stays in world-aligned parent space.
var keeper_visual_extension:=0.0
var keeper_visual_side:=0.0
var keeper_visual_height:=1.0

func update_keeper_visual(delta:float)->void:
	var response:=Locomotion.response(delta,0.080)
	var target:=smoothstep(0.0,0.18,dive_time) if save_time<=0.0 and not keeper_hands else 0.0
	keeper_visual_extension=lerpf(keeper_visual_extension,target,response)
	keeper_visual_side=lerpf(keeper_visual_side,glove_side if target>0.0 else 0.0,response)
	keeper_visual_height=lerpf(keeper_visual_height,save_height if target>0.0 else 1.0,response)

func keeper_ready_pose(extension:float)->void:
	var e:=clampf(extension,0,1)
	var side:=keeper_visual_side if team==0 else -keeper_visual_side
	var lift:=clampf(keeper_visual_height-0.6,0.0,1.5)
	var stance:=0.65+0.35*e
	rig.position.y-=0.095*stance
	upper_balance.x=-0.18*stance
	upper_balance.z=-side*0.16*e
	for j in range(2):
		pose_leg(j,0.035,0.0,(2*j-1)*0.11)
		arms[j].rotation.x=0.42+e*(0.32+lift*0.45)
		arms[j].rotation.z=(2*j-1)*(0.36+e*0.22)
		elbows[j].rotation.x=0.84-0.4*e
	if e>0:
		var lead:=0 if side<0 else 1
		# Both the direction and extension are independently eased; using
		# their product double-eases the first read of the incoming shot.
		# The geometric mean preserves a readable, mirrored leading glove
		# from the first physics frame while remaining zero at rest.
		var directional:=sqrt(absf(side)*e)
		arms[lead].rotation.z+=float(2*lead-1)*0.63*directional
		arms[lead].rotation.x+=lift*0.48*directional
		elbows[lead].rotation.x=lerpf(elbows[lead].rotation.x,0.12,directional)
		# A low ball needs a readable lowered leading glove; a high ball
		# opens the upper reach instead. The physical glove proxy is not moved.
		var low:float=1.0-smoothstep(0.35,1.05,keeper_visual_height)
		arms[lead].rotation.x-=0.47*low*e
		elbows[lead].rotation.x-=0.18*low*e

func keeper_hold_pose(weight:float)->void:
	# Keep hands visibly around the carried ball during the physical hold.
	upper_balance.x=lerpf(upper_balance.x,-0.12,weight)
	for j in range(2):
		arms[j].rotation.x=lerpf(arms[j].rotation.x,0.96,weight)
		arms[j].rotation.z=lerpf(arms[j].rotation.z,(2*j-1)*0.18,weight)
		elbows[j].rotation.x=lerpf(elbows[j].rotation.x,1.38,weight)


# Follow the real, already secured rigid body with the weighted hands. This
# is an analytic two-link arm solve only; the spring/claim still belongs to
# match.gd. A ball outside anatomical reach cannot gain a phantom catch.
func fit_keeper_hold(dt:float)->void:
	var valid:=keeper_hands and save_time<=0.0 and anim_bridge.active==AnimBridge.Action.LOCOMOTION and keeper_hold_target.is_finite() and position.distance_to(keeper_hold_target)<1.35
	keeper_hold_blend=move_toward(keeper_hold_blend,1.0 if valid else 0.0,maxf(dt,0.0)*12.0)
	if not valid:
		# A lost ball relaxes the last IK pose over time. Authored save or
		# distribution clips win immediately instead of fighting this layer.
		if keeper_hold_blend>0.0 and keeper_hold_rotations.size()==4 and anim_bridge.active==AnimBridge.Action.LOCOMOTION and save_time<=0.0:
			for j in 2:
				arms[j].rotation=Quaternion.from_euler(arms[j].rotation).slerp(keeper_hold_rotations[j*2],keeper_hold_blend).get_euler()
				elbows[j].rotation=Quaternion.from_euler(elbows[j].rotation).slerp(keeper_hold_rotations[j*2+1],keeper_hold_blend).get_euler()
		elif keeper_hold_blend<=0.0: keeper_hold_rotations.clear()
		return
	if keeper_hold_rotations.size()!=4:
		keeper_hold_rotations=[Quaternion.from_euler(arms[0].rotation),Quaternion.from_euler(elbows[0].rotation),Quaternion.from_euler(arms[1].rotation),Quaternion.from_euler(elbows[1].rotation)]
	var torso:=Transform3D(Basis(Quaternion.from_euler(upper_balance)),athlete_skeleton.get_bone_rest(torso_bone).origin)
	var center:=torso.affine_inverse()*athlete_skeleton.to_local(keeper_hold_target)
	for j in 2:
		var shoulder:=athlete_skeleton.get_bone_rest(joint_bones[j*6+3]).origin
		var upper_len:=athlete_skeleton.get_bone_rest(joint_bones[j*6+4]).origin.length()
		var forearm_len:=athlete_skeleton.get_bone_rest(joint_bones[j*6+5]).origin.length()
		# Cupped palms approach opposite ball surfaces, with wrist centers
		# outside the sphere and the hand extending over its surface.
		var target:=center+Vector3(float(2*j-1)*0.115,0.015,0.055)
		var toward:=target-shoulder
		if toward.length_squared()<0.012: continue
		var axis:=toward.normalized()
		var reach:=clampf(toward.length(),absf(upper_len-forearm_len)+0.025,upper_len+forearm_len-0.008)
		var pole:=Vector3(float(2*j-1)*0.65,-0.85,0.25)
		pole=(pole-axis*axis.dot(pole)).normalized()
		if pole.length_squared()<0.5: continue
		var along:=(upper_len*upper_len+reach*reach-forearm_len*forearm_len)/(2.0*reach)
		var elbow:=axis*along+pole*sqrt(maxf(0.0,upper_len*upper_len-along*along))
		var up_dir:=elbow.normalized()
		var low_dir:=(axis*reach-elbow).normalized()
		var hinge:=up_dir.cross(low_dir).normalized()
		if hinge.length_squared()<0.5: continue
		var upper_basis:=Basis(hinge,-up_dir,hinge.cross(-up_dir)).orthonormalized()
		var lower_basis:=Basis(hinge,-low_dir,hinge.cross(-low_dir)).orthonormalized()
		keeper_hold_rotations[j*2]=upper_basis.get_rotation_quaternion()
		keeper_hold_rotations[j*2+1]=(upper_basis.inverse()*lower_basis).get_rotation_quaternion()
		arms[j].rotation=Quaternion.from_euler(arms[j].rotation).slerp(keeper_hold_rotations[j*2],keeper_hold_blend).get_euler()
		elbows[j].rotation=Quaternion.from_euler(elbows[j].rotation).slerp(keeper_hold_rotations[j*2+1],keeper_hold_blend).get_euler()


func begin_save(lateral:float,speed:float=0.0,corner:float=0.0,secured:bool=false,hit:bool=true,response:String="",contact_world:Vector3=Vector3.INF)->void:
	if not is_keeper:
		anim_bridge.trigger(AnimBridge.Action.SAVE,0.38,0.8,lateral)
		return
	save_side=lateral
	save_time=0.38
	glove_impact_target=contact_world if hit else Vector3.INF
	glove_impact_pose.clear()
	glove_impact_weights=[false,false]
	glove_impact_elapsed=0.0
	glove_dive_scale=lerpf(0.34,1.0,smoothstep(0.20,1.20,absf(contact_world.x-position.x))) if glove_impact_target.is_finite() else 1.0
	keeper_hands=secured and hit
	keeper_hold_target=contact_world if keeper_hands else Vector3.INF
	keeper_hold_blend=0.0
	keeper_hold_rotations.clear()
	save_form="dive_low" if save_height<1.05 else "dive_high"
	if keeper_hands: save_form="chest_catch" if response=="chest_catch" else "smother_1v1"
	elif response=="punch": save_form="punch"
	elif response=="corner" and save_height>1.05: save_form="high_one_hand_tip"
	elif save_height>1.76 and absf(corner)>1.85: save_form="high_one_hand_tip"
	elif save_height>1.10 and speed>21 and absf(corner)<1.75: save_form="punch"
	if anim_bridge.trigger(AnimBridge.Action.SAVE,0.38,0.8,lateral,save_form):
		if hit: anim_bridge.contact()
		rig.position.y=pelvis_bob+jump_height
		keeper_ready_pose(0.0)
		if keeper_hands: keeper_hold_pose(1.0)
		save_pose(1.0)
		sync_skin()
		if glove_impact_target.is_finite():
			fit_save_gloves(glove_impact_target)

# Solve the existing weighted arm chain at an accepted real contact only.
# The active glove meets the surface rather than a generic diving direction.
# Outside anatomical reach the glove reaches its limit; no ball/body move.
func fit_save_gloves(contact:Vector3)->void:
	flush_skin_pose()
	if not is_instance_valid(athlete_skeleton): return
	athlete_skeleton.force_update_all_bone_transforms()
	var torso:=athlete_skeleton.get_bone_global_pose(torso_bone)
	var target:=torso.affine_inverse()*athlete_skeleton.to_local(contact)
	var two:=save_form in ["smother_1v1","punch","chest_catch"]
	var local_side:=save_side if team==0 else -save_side
	var lead:=0 if local_side<0 else 1
	var primary:=athlete_skeleton.get_bone_rest(joint_bones[lead*6+3]).origin
	var other:=athlete_skeleton.get_bone_rest(joint_bones[(1-lead)*6+3]).origin
	# In a low central block the nominal lead glove may already be beyond
	# the shot; the other hand can actually reach the accepted point.
	if target.distance_to(primary)>0.69 and target.distance_to(other)+0.13<target.distance_to(primary): lead=1-lead
	for j in 2:
		glove_impact_pose.append_array([arms[j].rotation,elbows[j].rotation])
		if not two and j!=lead: continue
		var shoulder:=athlete_skeleton.get_bone_rest(joint_bones[j*6+3]).origin
		var upper_len:=athlete_skeleton.get_bone_rest(joint_bones[j*6+4]).origin.length()
		var lower_len:=athlete_skeleton.get_bone_rest(joint_bones[j*6+5]).origin.length()+0.075
		var toward:=target-shoulder
		if toward.length()<0.15 or upper_len<0.1 or lower_len<0.1: continue
		var axis:=toward.normalized()
		var radius:=0.11/maxf(0.1,rig.scale.y)
		var surface:=toward-axis*radius
		var distance:=clampf(surface.length(),absf(upper_len-lower_len)+0.03,upper_len+lower_len-0.006)
		var plane:=Vector3.FORWARD-axis*axis.dot(Vector3.FORWARD)
		if plane.length_squared()<0.015: plane=Vector3.DOWN-axis*axis.dot(Vector3.DOWN)
		plane=plane.normalized()
		var along:=(upper_len*upper_len+distance*distance-lower_len*lower_len)/(2.0*distance)
		var elbow:=axis*along+plane*sqrt(maxf(0.0,upper_len*upper_len-along*along))
		var upper_dir:=elbow.normalized()
		var lower_dir:=(axis*distance-elbow).normalized()
		var x:=upper_dir.cross(lower_dir).normalized()
		if x.length_squared()<0.5: continue
		var upper_basis:=Basis(x,-upper_dir,x.cross(-upper_dir)).orthonormalized()
		var lower_basis:=Basis(x,-lower_dir,x.cross(-lower_dir)).orthonormalized()
		arms[j].rotation=upper_basis.get_euler()
		elbows[j].rotation=(upper_basis.inverse()*lower_basis).get_euler()
		glove_impact_pose[j*2]=arms[j].rotation
		glove_impact_pose[j*2+1]=elbows[j].rotation
		glove_impact_weights[j]=true
	sync_skin()

func blend_save_gloves(dt:float)->void:
	if glove_impact_pose.size()!=4: return
	glove_impact_elapsed+=dt
	if save_time<=0.0 or anim_bridge.active!=AnimBridge.Action.SAVE or glove_impact_elapsed>=0.115:
		glove_impact_pose.clear()
		return
	var w:=1.0-smoothstep(0.0,0.115,glove_impact_elapsed)
	for j in 2:
		if not glove_impact_weights[j]: continue
		arms[j].rotation=Quaternion.from_euler(arms[j].rotation).slerp(Quaternion.from_euler(glove_impact_pose[j*2]),w).get_euler()
		elbows[j].rotation=Quaternion.from_euler(elbows[j].rotation).slerp(Quaternion.from_euler(glove_impact_pose[j*2+1]),w).get_euler()

func save_pose(weight:float)->void:
	var t:=clampf(1.0-save_time/0.38,0,1)
	# Contact pose -> landing/absorption -> rising; a catch keeps its hands
	# together, while a parry folds the arm in after the ball has left.
	var phases:=AnimBridge.save_phases(t)
	var landing:=phases.y
	var recovery:=phases.z
	var reach:=weight*phases.x
	var base_height:=rig.position.y
	var local_side:=save_side if team==0 else -save_side
	var leading:=0 if local_side<0 else 1
	var low:=save_form=="dive_low"
	var two:=save_form in ["smother_1v1","punch","chest_catch"]
	var tip:=save_form=="high_one_hand_tip"
	var tuck:=save_form=="smother_1v1"
	var chest:=save_form=="chest_catch"
	rig.rotation.z=0.0 if two else -local_side*reach*(0.83 if low else 0.51)*glove_dive_scale
	rig.position.x=0.0 if two else save_side*reach*0.24*glove_dive_scale
	rig.position.y=lerpf(base_height,pelvis_bob+jump_height-(0.42 if tuck else (0.12 if chest else (0.30 if low else 0.0))),reach)
	var low_collection:=1.0-smoothstep(0.24,0.65,save_height) if tuck and glove_impact_target.is_finite() else 0.0
	rig.position.y-=0.18*low_collection*reach
	upper_balance.x=lerpf(upper_balance.x,(-0.58-0.18*low_collection if tuck else -0.12),reach)-0.18*landing
	if not two:
		rig.rotation.z-=local_side*0.25*landing*glove_dive_scale
		rig.position.y-=0.13*landing
	for j in range(2):
		var lead:=j==leading
		var lift:=0.54 if low else 1.28
		var spread:=1.38 if lead else 0.72
		if two:
			lift=0.82 if tuck else (1.17 if chest else 1.94)
			spread=0.16
		elif tip:
			lift=2.44 if lead else 0.56
			spread=0.78 if lead else 0.55
		arms[j].rotation.x=lerpf(arms[j].rotation.x,lift,reach)
		arms[j].rotation.z=lerpf(arms[j].rotation.z,(2*j-1)*spread,reach)
		elbows[j].rotation.x=lerpf(elbows[j].rotation.x,0.48 if tuck else (0.84 if chest else 0.09),reach)+0.50*recovery*reach
		if chest:
			# Chest absorption keeps the feet beneath the body; no fake dive.
			legs[j].rotation.x=lerpf(legs[j].rotation.x,0.22,reach)
			knees[j].rotation.x=lerpf(knees[j].rotation.x,-0.42,reach)
		if not tuck and not chest:
			var trailing:=0.72 if lead else 1.0
			legs[j].rotation.x=lerpf(legs[j].rotation.x,0.36*trailing,landing)
			knees[j].rotation.x=lerpf(knees[j].rotation.x,-0.88*trailing,landing)
			ankles[j].rotation.x=lerpf(ankles[j].rotation.x,0.25*trailing,landing)
			arms[j].rotation.y=lerpf(arms[j].rotation.y,float(2*j-1)*0.18,landing)
		if tuck:
			knees[j].rotation.x=lerpf(knees[j].rotation.x,-1.05,reach)
			legs[j].rotation.x=lerpf(legs[j].rotation.x,0.64,reach)
			if low_collection>0.01:
				# Grounded smother: fit bent stance to the lowered pelvis.
				var hip_before:=Quaternion.from_euler(legs[j].rotation)
				var knee_before:=Quaternion.from_euler(knees[j].rotation)
				pose_leg(j,0.08,0.0,(2*j-1)*0.12)
				var w:=low_collection*reach
				legs[j].rotation=hip_before.slerp(Quaternion.from_euler(legs[j].rotation),w).get_euler()
				knees[j].rotation=knee_before.slerp(Quaternion.from_euler(knees[j].rotation),w).get_euler()

func release_pose(style:String,w:float)->void:
	var roll:=style=="roll_short"
	arms[kick_leg].rotation.x=lerpf(0.45,0.87 if roll else 2.12,w)
	arms[1-kick_leg].rotation.z=(1-2*kick_leg)*0.86*w
	upper_balance=Vector3(-0.52 if roll else -0.12,(2*kick_leg-1)*0.32,0)*w
	if roll: knees[1-kick_leg].rotation.x=-0.62*w

func clear_receive_visual()->void:
	receive_leg_override=-1
	receive_pressure=0.0
	receive_intensity=0.0
	receive_body_rest=Vector3.ZERO
	receive_body_bone=-1
	receive_body_impact=Vector3.ZERO
	receive_body_target=Vector3.INF
	receive_style_side=0.0
	redirect_pose_leg=-1
	redirect_visual_yaw=0.0

# Use identical geometry for the physical response and rendered contact.
func receiving_foot(contact_world:Vector3)->int:
	var lateral:=rig.to_local(contact_world).x
	return 0 if lateral< -0.08 else (1 if lateral>0.08 else kick_leg)

func skill_contact_foot(contact_world:Vector3)->int:
	var lateral:=rig.to_local(contact_world).x
	if absf(lateral)<0.08: return 1 if anim_bridge.side>0 else 0
	return 0 if lateral<0.0 else 1

func begin_receive(incoming:Vector3,softness:float,technique_name:String="instep_cushion",contact_world:Vector3=Vector3.INF,pressure_gap:float=INF,desired:Vector3=Vector3.ZERO) -> void:
	var relative:=ReceivePose.flat(incoming-velocity)
	var speed:=relative.length()
	var side:=clampf(relative.normalized().dot(facing.cross(Vector3.UP)),-1,1)
	var chosen:=technique_name
	if chosen=="auto_ground":
		chosen=ReceivePose.ground_style(incoming,velocity,facing,contact_world-position if contact_world.is_finite() else facing,pressure_gap,desired)
	var duration:=0.26
	match chosen:
		"chest_trap": duration=0.34
		"thigh_control": duration=0.32
		"pressure_cushion": duration=0.30
		"turn_cushion","inside_cushion","outside_cushion": duration=0.28
	if anim_bridge.trigger(AnimBridge.Action.RECEIVE,duration,clampf(speed/23.0,0.2,1.0)*(1.0-softness*0.3),side,chosen):
		start_pose_transition()
		clear_preparation()
		clear_foot_anchors()
		clear_receive_visual()
		anim_bridge.contact()
		receive_pressure=ReceivePose.pressure_weight(pressure_gap)
		receive_intensity=smoothstep(5.0,23.0,speed)
		receive_style_side=side
		if contact_world.is_finite():
			var local:=rig.to_local(contact_world)
			receive_leg_override=receiving_foot(contact_world)
			if absf(local.x)>0.06: receive_style_side=signf(local.x)
			if chosen=="turn_cushion" and desired.length()>0.22:
				var turn_side:=desired.dot(facing.cross(Vector3.UP))
				if absf(turn_side)>0.12: receive_style_side=signf(turn_side)
			if chosen in ["chest_trap","thigh_control"]:
				fit_body_receive(chosen,contact_world,receive_leg_override)
		pose_receive_contact(1.0)
		if contact_world.is_finite() and chosen not in ["chest_trap","thigh_control"]:
			var yaw_offset:=0.0
			if chosen=="inside_cushion": yaw_offset=float(2*receive_leg_override-1)*0.22
			elif chosen=="outside_cushion": yaw_offset=float(1-2*receive_leg_override)*0.22
			solve_ball_contact(receive_leg_override,contact_world,yaw_offset)
		sync_skin()
		if contact_world.is_finite() and chosen not in ["chest_trap","thigh_control"]:
			plant_contact_support(1-receive_leg_override)

# Fit an anatomical surface point to the accepted contact on this same tick.
# The point is a bounded local proxy on the actual skinned torso/thigh bone;
# visual fitting never moves the physical athlete or ball, and distant/unfit
# contact remains measurable instead of pulling the ball onto a bone.
func fit_body_receive(style:String,contact_world:Vector3,index:int)->void:
	var local:=rig.to_local(contact_world)
	var hip:=Vector3(0,HIP_Y,0)
	if style=="thigh_control": hip+=Quaternion.from_euler(upper_balance)*Vector3(legs[index].position.x,0,0)
	var hip_world:=rig.to_global(hip)
	var toward:=contact_world-hip_world
	if toward.length_squared()<0.001: return
	var desired:=rig.to_local(contact_world-toward.normalized()*0.11)-hip
	receive_body_target=contact_world
	if style=="chest_trap":
		var lateral:=clampf(desired.x,-0.13,0.13)
		var height:=clampf(sqrt(maxf(0.04,desired.length_squared()-lateral*lateral-0.135*0.135)),0.23,0.56)
		receive_body_rest=Vector3(lateral,height,-0.135)
		receive_body_bone=torso_bone
		receive_body_impact=ReceivePose.bounded_arc(receive_body_rest,desired,Vector3(-0.52,-0.55,-0.36),Vector3(0.30,0.55,0.36))
	else:
		var along:=clampf(sqrt(maxf(0.025,desired.length_squared()-0.065*0.065)),0.16,0.36)
		receive_body_rest=Vector3(0,-along,-0.065)
		receive_body_bone=joint_bones[index*6]
		receive_body_impact=ReceivePose.bounded_arc(receive_body_rest,desired,Vector3(0.0,-0.40,-0.52),Vector3(1.68,0.40,0.52))

func receive_surface_world()->Vector3:
	flush_skin_pose()
	if receive_body_bone<0 or not receive_body_target.is_finite(): return Vector3.INF
	athlete_skeleton.force_update_all_bone_transforms()
	return athlete_skeleton.to_global(athlete_skeleton.get_bone_global_pose(receive_body_bone)*receive_body_rest)

func begin_feint(direction:Vector3) -> void:
	var side:=direction.dot(facing.cross(Vector3.UP))
	var kind:="body_feint"
	if direction.dot(facing)<-0.35: kind="chop_cut"
	elif velocity.length()>5.2: kind="step_over"
	elif velocity.length()<2.2 and absf(side)>0.68: kind="sole_roll"
	if anim_bridge.trigger(AnimBridge.Action.FEINT,0.24,0.8,1.0 if side>=0 else -1.0,kind):
		start_pose_transition()
		clear_foot_anchors()

func visual_skill_contact(contact_world:Vector3)->void:
	if anim_bridge.active!=AnimBridge.Action.FEINT or anim_bridge.impact_frame<0 or not contact_world.is_finite(): return
	var foot:=skill_contact_foot(contact_world)
	skill_impact_clock=0.0
	solve_ball_contact(foot,contact_world)
	sync_skin()

func piece_step(progress:float,contact:Vector2)->void:
	var t:=clampf(progress,0,1)
	var step:=smoothstep(0,0.84,t)
	rig.position.z=0.42*(1-step)
	rig.position.y=0.035*sin(t*PI)
	pose_leg(1-kick_leg,lerpf(0.30,0.05,step),0.065*sin(step*PI))
	pose_leg(kick_leg,-0.24*sin(PI*t),0.12*sin(PI*t))
	arms[1-kick_leg].rotation.x=-0.7*step
	upper_balance=Vector3(-0.12*step,contact.x*0.24*step,contact.y*0.1*step)
	sync_skin()

func kick_follow_time(power:float,kind:String,style:String,cross:bool)->float:
	if cross: return lerpf(0.30,0.38,power)
	if style=="one_touch_redirect": return 0.19
	if style=="RÖVEŞATA": return 0.54
	if style=="YARIM VOLE": return lerpf(0.30,0.38,power)
	return lerpf(0.20,0.28,power) if kind=="pass" else lerpf(0.27,0.42,power)

func begin_kick_windup(power:float,kind:String,style:String,cross:bool,ticks:int)->bool:
	var selected_foot:=pending_contact_foot if pending_contact_foot in [0,1] else kick_leg
	pending_contact_foot=-1
	if slide_time>0 or header_time>0 or is_keeper: return false
	var action:=AnimBridge.Action.PASS if kind=="pass" else AnimBridge.Action.SHOOT
	if not anim_bridge.begin_windup(action,ticks,kick_follow_time(power,kind,style,cross),power,style): return false
	active_contact_foot=selected_foot
	start_pose_transition()
	clear_preparation()
	var support:=1-striking_foot()
	windup_plant_start=ankle_world(support)
	windup_anchor=plant_anchor[support] if planted[support] else windup_plant_start
	# Preserve the real support if already planted. Otherwise settle a
	# raised swing boot onto the pitch early in preparation, never freeze
	# it midair. Clamp only visual placement, not player movement.
	if windup_anchor.is_finite():
		windup_anchor.y=grounded_ankle_y()
	clear_foot_anchors()
	anim_bridge.cross=cross
	kick_power=power
	technique=style
	return true

func cancel_kick_windup()->void:
	if anim_bridge.windup_total>0 and anim_bridge.impact_frame<0:
		anim_bridge.clear()
		kick_time=0.0
		clear_preparation()
		clear_foot_anchors()
	windup_anchor=Vector3.INF
	windup_plant_start=Vector3.INF

func windup_pose()->void:
	var t:=anim_bridge.windup_progress()
	var build:=smoothstep(0.0,0.65,t)
	var through:=smoothstep(0.42,1.0,t)
	var swing:=lerpf(-0.52-0.25*kick_power-(0.31 if technique=="POWER" else 0.0),0.42,through)
	legs[striking_foot()].rotation.x=lerpf(legs[striking_foot()].rotation.x,swing,build)
	knees[striking_foot()].rotation.x=lerpf(knees[striking_foot()].rotation.x,lerpf(-0.83,-0.25,through),build)
	ankles[striking_foot()].rotation.y=(1-2*striking_foot())*0.28*build
	arms[1-striking_foot()].rotation.z=(1-2*striking_foot())*0.55*build
	var stance_load:=sin(PI*t)*build
	var side_sign:=float(2*striking_foot()-1)
	upper_balance.z=lerpf(upper_balance.z,side_sign*(0.14*build+0.15*stance_load),build)
	upper_balance.x=lerpf(upper_balance.x,-0.12*build-0.08*kick_power*stance_load,build)
	var turn:=0.15 if anim_bridge.active==AnimBridge.Action.PASS else 0.31
	if anim_bridge.cross: turn=0.41
	if technique=="DIŞ": turn*=-0.7
	upper_balance.y=lerpf(upper_balance.y,-side_sign*turn*stance_load,build)
	arms[striking_foot()].rotation.x=lerpf(arms[striking_foot()].rotation.x,-0.22*stance_load,build)
	elbows[1-striking_foot()].rotation.x=lerpf(elbows[1-striking_foot()].rotation.x,0.92*stance_load,build)
	fit_windup_support()

func fit_windup_support()->void:
	if not windup_anchor.is_finite(): return
	var support:=1-striking_foot()
	var t:=anim_bridge.windup_progress()
	var target:=windup_anchor
	if windup_plant_start.is_finite():
		target=windup_plant_start.lerp(windup_anchor,smoothstep(0.0,0.62,t))
	# If the moving body outruns its planted boot, settle the next
	# natural grounded support position. Do not retain impossible IK.
	if not solve_ankle(support,target):
		windup_anchor=Vector3.INF
		windup_plant_start=Vector3.INF

var kick_visual_yaw:=0.0

func begin_kick(power: float, contact_distance:float=0.70,kind:String="shot",style:String="",cross:bool=false,contact_world:Vector3=Vector3.INF,outgoing_world:Vector3=Vector3.ZERO) -> void:
	var length:=kick_follow_time(power,kind,style,cross)
	var action:=AnimBridge.Action.PASS if kind=="pass" else AnimBridge.Action.SHOOT
	var timed:=anim_bridge.windup_total>0 and anim_bridge.windup_ticks==0 and anim_bridge.impact_frame<0 and anim_bridge.active==action
	var selected_foot:=pending_contact_foot
	pending_contact_foot=-1
	if not timed and not anim_bridge.trigger(action,length,power,0.0,style):
		return
	if selected_foot in [0,1]:
		active_contact_foot=selected_foot
	elif not timed or active_contact_foot not in [0,1]:
		active_contact_foot=kick_leg
	if timed:
		anim_bridge.technique=style
		anim_bridge.power=power
	var accepted_support:=windup_anchor if timed else Vector3.INF
	windup_anchor=Vector3.INF
	windup_plant_start=Vector3.INF
	start_pose_transition()
	clear_receive_visual()
	clear_preparation()
	clear_foot_anchors()
	rig.position.z=0
	anim_bridge.cross=cross
	anim_bridge.contact()
	technique=style
	kick_duration=length
	kick_time=length
	kick_power=power
	kick_contact_distance=clampf(contact_distance,0.35,1.40)
	kick_visual_yaw=0.0
	if outgoing_world.length_squared()>0.01 and not is_keeper:
		var local_heading:=rig.global_basis.inverse()*outgoing_world.normalized()
		kick_visual_yaw=clampf(atan2(-local_heading.x,-local_heading.z),-0.75,0.75)
	if is_keeper and style in ["roll_short","throw_out"]:
		release_pose(style,1)
		sync_skin()
		return
	# A redirect is one actual contact, not a trap followed by a new kick.
	# Use nearest visual foot and the real outgoing heading without changing
	# the player's permanent preferred kicking foot or the physical pass.
	if style=="one_touch_redirect":
		var local:=rig.to_local(contact_world) if contact_world.is_finite() else Vector3.ZERO
		redirect_pose_leg=0 if local.x< -0.08 else (1 if local.x>0.08 else kick_leg)
		if outgoing_world.length_squared()>0.01:
			var outgoing_local:=rig.global_basis.inverse()*outgoing_world.normalized()
			redirect_visual_yaw=clampf(atan2(-outgoing_local.x,-outgoing_local.z),-0.65,0.65)
		pose_one_touch(0.0,1.0)
		if contact_world.is_finite(): solve_ball_contact(redirect_pose_leg,contact_world,redirect_visual_yaw*0.28)
		sync_skin()
		if contact_world.is_finite() and not is_keeper: plant_contact_support(1-redirect_pose_leg)
		return
	# Same frame as the impulse: support leg planted, striking boot reaches
	# the low ball, followed by distinct swing-through and recovery.
	if style=="RÖVEŞATA":
		overhead_pose(0.0,1.0)
		if contact_world.is_finite(): solve_ball_contact(striking_foot(),contact_world)
		sync_skin()
		return
	pose_leg(1-striking_foot(),0.05,0.0)
	pose_leg(striking_foot(),clampf(kick_contact_distance-0.18,0.12,0.52),0.15 if style=="YARIM VOLE" else 0.035)
	ankles[striking_foot()].rotation.x-=0.12
	arms[1-striking_foot()].rotation.x=-0.70
	arms[striking_foot()].rotation.x=0.35
	elbows[1-striking_foot()].rotation.x=0.42
	upper_balance=Vector3(-0.04,(1-2*striking_foot())*0.10,0.05*(2*striking_foot()-1))
	if accepted_support.is_finite() and not is_keeper:
		solve_ankle(1-striking_foot(),accepted_support)
	if contact_world.is_finite():
		solve_ball_contact(striking_foot(),contact_world,MotionDetail.kick_yaw(style,striking_foot()),MotionDetail.kick_surface(style,striking_foot()))
	sync_skin()
	if contact_world.is_finite() and not is_keeper: plant_contact_support(1-striking_foot())

# Original authored overhead/scissor-style recovery. Only render rig turns
# backwards; root/velocity/ball remain authoritative in the match.
func overhead_pose(t:float,w:float)->void:
	var foot:=striking_foot()
	var support:=1-foot
	var recovery:=smoothstep(0.26,1.0,t)
	var arc:=1.0-recovery
	rig.rotation.x=lerpf(rig.rotation.x,1.18*arc,w)
	rig.position.y=lerpf(rig.position.y,0.27*arc+0.08*sin(PI*t),w)
	upper_balance.x=lerpf(upper_balance.x,0.15*arc,w)
	legs[foot].rotation.x=lerpf(legs[foot].rotation.x,lerpf(2.25,0.45,recovery),w)
	knees[foot].rotation.x=lerpf(knees[foot].rotation.x,-0.24-0.48*recovery,w)
	ankles[foot].rotation.x=lerpf(ankles[foot].rotation.x,-0.50*arc,w)
	legs[support].rotation.x=lerpf(legs[support].rotation.x,0.85*arc,w)
	knees[support].rotation.x=lerpf(knees[support].rotation.x,-1.18*arc,w)
	ankles[support].rotation.x=lerpf(ankles[support].rotation.x,-0.15*arc,w)
	for j in 2:
		arms[j].rotation.z=lerpf(arms[j].rotation.z,float(2*j-1)*0.95*arc,w)
		arms[j].rotation.x=lerpf(arms[j].rotation.x,-0.48*arc,w)
		elbows[j].rotation.x=lerpf(elbows[j].rotation.x,0.55*arc,w)

# Two-link sagittal leg IK. Feet alternate planted and swing phases.
func pose_leg(index: int, forward: float, lift: float, lateral:float=0.0,ankle_height:float=0.055) -> void:
	var down := HIP_Y-ankle_height-lift+rig.position.y/maxf(0.1,rig.scale.y)
	# Add lateral foot placement before solving the sagittal chain. Lateral
	# rotation remains bounded, and the ankle counterrotates onto the grass.
	var roll:=clampf(atan2(lateral,maxf(down,0.1)),-0.42,0.42)
	var lifted_down:=Vector2(lateral,down).length()
	var distance := clampf(Vector2(forward,lifted_down).length(),0.15,THIGH+SHIN-0.002)
	var bend := acos(clampf((distance*distance-THIGH*THIGH-SHIN*SHIN)/(2*THIGH*SHIN),-1,1))
	var hip := atan2(forward,lifted_down)+acos(clampf((THIGH*THIGH+distance*distance-SHIN*SHIN)/(2*THIGH*distance),-1,1))
	legs[index].rotation.x = hip
	knees[index].rotation.x = -bend
	ankles[index].rotation.x = -hip+bend
	legs[index].rotation.z=roll
	ankles[index].rotation.z=-roll

func pose_receive_contact(weight:float)->void:
	var receive_leg:int=receive_leg_override if receive_leg_override>=0 else (0 if anim_bridge.side< -0.12 else (1 if anim_bridge.side>0.12 else kick_leg))
	var t:=anim_bridge.progress()
	var phases:=AnimBridge.contact_phases(t)
	var absorb:=phases.x
	var recover:=phases.z
	var loaded:=phases.y*(1.0-recover)*weight
	var intensity:=maxf(anim_bridge.power,receive_intensity)
	var pressure:=receive_pressure
	if anim_bridge.technique=="chest_trap":
		# Fit the front of the chest at impact, then retract to absorb the
		# descending ball. Arm bracing and stance recover with real clock.
		var start:=receive_body_impact if receive_body_bone>=0 else Vector3(-0.28,anim_bridge.side*0.24,0.0)
		var recoil:=Vector3(0.19+0.07*pressure,receive_style_side*0.10,receive_style_side*0.08*pressure)
		upper_balance=upper_balance.lerp(start.lerp(recoil,absorb).lerp(Vector3.ZERO,recover),weight)
		for j in 2:
			var hip_before:Vector3=legs[j].rotation
			var knee_before:Vector3=knees[j].rotation
			var ankle_before:Vector3=ankles[j].rotation
			pose_leg(j,lerpf(-0.03,0.08,absorb),0.0,(2*j-1)*(0.08+0.06*pressure))
			legs[j].rotation=hip_before.lerp(legs[j].rotation,weight)
			knees[j].rotation=knee_before.lerp(knees[j].rotation,weight)
			ankles[j].rotation=ankle_before.lerp(ankles[j].rotation,weight)
			arms[j].rotation.z=lerpf(arms[j].rotation.z,(2*j-1)*(0.92-0.35*absorb+0.14*pressure),weight)
			arms[j].rotation.x=lerpf(arms[j].rotation.x,-0.26+0.58*absorb,weight)
			elbows[j].rotation.x=lerpf(elbows[j].rotation.x,0.46+0.36*absorb+0.12*pressure,weight)
		return
	if anim_bridge.technique=="thigh_control":
		var target:=receive_body_impact if receive_body_bone>=0 else Vector3(1.35,0.0,receive_style_side*0.18)
		var lower:=Vector3(0.37,0.0,receive_style_side*0.08)
		legs[receive_leg].rotation=legs[receive_leg].rotation.lerp(target.lerp(lower,absorb),weight)
		knees[receive_leg].rotation.x=lerpf(knees[receive_leg].rotation.x,lerpf(-1.24,-0.38,absorb),weight)
		ankles[receive_leg].rotation.x=lerpf(ankles[receive_leg].rotation.x,lerpf(-0.12,0.13,absorb),weight)
		var support:=1-receive_leg
		var old_leg:Vector3=legs[support].rotation
		var old_knee:Vector3=knees[support].rotation
		var old_ankle:Vector3=ankles[support].rotation
		pose_leg(support,0.02,0.0,(2*support-1)*(0.06+pressure*0.05))
		legs[support].rotation=old_leg.lerp(legs[support].rotation,weight)
		knees[support].rotation=old_knee.lerp(knees[support].rotation,weight)
		ankles[support].rotation=old_ankle.lerp(ankles[support].rotation,weight)
		upper_balance.x=lerpf(upper_balance.x,lerpf(0.0,-0.19-pressure*0.04,absorb),weight)
		arms[receive_leg].rotation.x=lerpf(arms[receive_leg].rotation.x,-0.52+0.46*absorb,weight)
		arms[support].rotation.z=lerpf(arms[support].rotation.z,(2*support-1)*(0.77+0.14*pressure-0.35*absorb),weight)
		elbows[support].rotation.x=lerpf(elbows[support].rotation.x,0.62+0.20*pressure,weight)
		return
	# Foot at real contact is solved afterwards by the existing two-link IK.
	# Follow-through differentiates soft inside/outside, pressure and turns.
	var style:=anim_bridge.technique
	var outside:=style=="outside_cushion"
	var inside:=style=="inside_cushion"
	var turning:=style=="turn_cushion"
	var braced:=style=="pressure_cushion"
	var lateral:=receive_style_side
	var old_hip:Vector3=legs[receive_leg].rotation
	var old_knee:Vector3=knees[receive_leg].rotation
	var old_ankle:Vector3=ankles[receive_leg].rotation
	var forward:=lerpf(0.20+0.18*intensity,0.08,absorb)
	var lift:=lerpf(0.045+0.045*intensity,0.02,absorb)
	var spread:=0.10*lateral
	if outside: spread=lateral*lerpf(0.20,0.29,absorb)
	elif inside: spread=lateral*lerpf(0.14,-0.05,absorb)
	elif braced: forward+=0.06*intensity*(1.0-absorb)
	elif turning: spread=lateral*0.18*absorb
	pose_leg(receive_leg,forward,lift,spread)
	var yaw:=float(1-2*receive_leg)*0.42
	if outside: yaw=-yaw
	if turning: yaw=clampf(yaw+lateral*0.42*absorb,-0.72,0.72)
	ankles[receive_leg].rotation.y=yaw
	legs[receive_leg].rotation=old_hip.lerp(legs[receive_leg].rotation,weight)
	knees[receive_leg].rotation=old_knee.lerp(knees[receive_leg].rotation,weight)
	ankles[receive_leg].rotation=old_ankle.lerp(ankles[receive_leg].rotation,weight)
	var support:=1-receive_leg
	# Load the opposite hip while the contacting boot absorbs momentum.
	# Existing contact/support IK runs after these secondary pose changes.
	upper_balance.z=lerpf(upper_balance.z,float(2*support-1)*(0.15+0.12*intensity),loaded)
	arms[support].rotation.x=lerpf(arms[support].rotation.x,-0.26-0.24*intensity,loaded)
	arms[support].rotation.z=lerpf(arms[support].rotation.z,(2*support-1)*(0.43+0.25*pressure+0.13*intensity),weight)
	arms[receive_leg].rotation.x=lerpf(arms[receive_leg].rotation.x,lerpf(-0.32,0.30,absorb),weight)
	elbows[support].rotation.x=lerpf(elbows[support].rotation.x,0.50+0.48*pressure,weight)
	var lean_x:float=lerpf(-0.06*intensity,0.13*intensity,absorb)
	if braced: lean_x-=0.18*pressure
	upper_balance.x=lerpf(upper_balance.x,lean_x,weight)
	if turning or outside or inside:
		var twist:=lateral*(0.45 if turning else (0.19 if outside else -0.18))*absorb
		upper_balance.y=lerpf(upper_balance.y,twist,weight)
		upper_balance.z=lerpf(upper_balance.z,-lateral*0.13*intensity,weight)

func pose_one_touch(t:float,w:float)->void:
	var foot:=redirect_pose_leg if redirect_pose_leg>=0 else kick_leg
	var support:=1-foot
	var sign_side:=float(2*foot-1)
	var travel:=smoothstep(0.0,0.55,t)
	pose_leg(support,0.02,0.0,sign_side*-0.08)
	var hip:Vector3=legs[foot].rotation
	var knee:Vector3=knees[foot].rotation
	var ankle:Vector3=ankles[foot].rotation
	pose_leg(foot,lerpf(0.23,0.43,travel),lerpf(0.03,0.09,travel),sign_side*0.12)
	ankles[foot].rotation.y=clampf(sign_side*0.32+redirect_visual_yaw*0.5,-0.65,0.65)
	legs[foot].rotation=hip.lerp(legs[foot].rotation,w)
	knees[foot].rotation=knee.lerp(knees[foot].rotation,w)
	ankles[foot].rotation=ankle.lerp(ankles[foot].rotation,w)
	upper_balance.y=lerpf(upper_balance.y,redirect_visual_yaw*0.44*travel,w)
	upper_balance.x=lerpf(upper_balance.x,-0.07,w)
	arms[support].rotation.z=lerpf(arms[support].rotation.z,-sign_side*0.60,w)
	arms[foot].rotation.x=lerpf(arms[foot].rotation.x,lerpf(-0.20,0.46,travel),w)

# Three-dimensional, bounded two-bone IK. The weighted skeleton uses the
# same thigh/shin lengths and torso counterrotation as the control nodes.
func ankle_world(index:int)->Vector3:
	flush_skin_pose()
	var bone:=joint_bones[index*6+2]
	return athlete_skeleton.to_global(athlete_skeleton.get_bone_global_pose(bone).origin)

func solve_ankle(index:int,target_world:Vector3,foot_yaw:float=0.0)->bool:
	var desired:=rig.to_local(target_world)
	var hip:=Vector3(0,HIP_Y,0)+Quaternion.from_euler(upper_balance)*Vector3(legs[index].position.x,0,0)
	var offset:=desired-hip
	var length:=offset.length()
	if length<0.12 or length>THIGH+SHIN+0.075: return false
	var distance:=minf(length,THIGH+SHIN-0.002)
	var axis:=offset.normalized()
	var forward:=Vector3.FORWARD-axis*axis.dot(Vector3.FORWARD)
	if forward.length_squared()<0.01: forward=Vector3.DOWN-axis*axis.dot(Vector3.DOWN)
	forward=forward.normalized()
	var along:=(THIGH*THIGH+distance*distance-SHIN*SHIN)/(2.0*distance)
	var knee:=axis*along+forward*sqrt(maxf(0.0,THIGH*THIGH-along*along))
	var x:=axis.cross(forward).normalized()
	var y:=-knee.normalized()
	var basis:=Basis(x,y,x.cross(y)).orthonormalized()
	var bend:=acos(clampf((distance*distance-THIGH*THIGH-SHIN*SHIN)/(2.0*THIGH*SHIN),-1,1))
	legs[index].rotation=basis.get_euler()
	knees[index].rotation=Vector3(-bend,0,0)
	var shin:=basis*Basis(Vector3.RIGHT,-bend)
	ankles[index].rotation=(shin.inverse()*Basis(Vector3.UP,foot_yaw)).get_euler()
	return true

func clear_foot_anchors()->void:
	planted[0]=false
	planted[1]=false
	plant_releasing=[false,false]
	plant_release_weight=[0.0,0.0]
	plant_previous=Vector3.INF

func grounded_ankle_y()->float:
	# Flat pitch; no physics/raycast or root movement. The tiny body-floor
	# margin is removed in actual ground contact. Preserve preview elevations.
	var base_y:=global_position.y-clampf(position.y,-0.04,0.04)
	return base_y+BOOT_ANKLE_SOLE*rig.scale.y+BOOT_GROUND_CLEARANCE

func update_foot_anchors(pace:float)->void:
	# Synthetic pose previews and stopped/teleported bodies retain base gait.
	var moved:=0.0 if not plant_previous.is_finite() else Vector2(position.x-plant_previous.x,position.z-plant_previous.z).length()
	plant_previous=position
	if is_keeper or pace<0.35 or moved<0.002 or moved>0.35 or anim_bridge.active!=AnimBridge.Action.LOCOMOTION or slide_phase()!=SlidePhase.NONE or header_time>0.0 or wall_time>0 or (prepare_time>0 and prepare_kind==1):
		planted[0]=false
		planted[1]=false
		plant_releasing[0]=false
		plant_releasing[1]=false
		return
	for j in range(2):
		var stance:=fposmod(locomotion.phase+float(j)*0.5,1.0)<locomotion.stance
		# Preserve the foot assigned to the original physical dribble contact
		# clock; the other support foot remains eligible for stance locking.
		var tap:=dribble_weight*pow(maxf(0.0,cos((phase+float(j)*0.5)*TAU)),4.0)
		# Receiving preparation reserves only the striking boot; the
		# opposing foot still transfers real world support during the run.
		var preparing_foot:=prepare_kind in [2,4] and prepare_leg==j and (prepare_time>0.0 or receive_prepare_blend>0.08)
		if not stance or tap>0.35 or preparing_foot:
			planted[j]=false
			plant_releasing[j]=false
			plant_release_weight[j]=0.0
			continue
		var hip:=Vector3(0,HIP_Y,0)+Quaternion.from_euler(upper_balance)*Vector3(legs[j].position.x,0,0)
		var thigh:=Basis.from_euler(legs[j].rotation)
		var shin:=thigh*Basis.from_euler(knees[j].rotation)
		var gait_target:=rig.to_global(hip+thigh*Vector3(0,-THIGH,0)+shin*Vector3(0,-SHIN,0))
		if not planted[j] and not plant_releasing[j]:
			# Horizontal placement follows the real gait, while the measured
			# sole rests on the pitch rather than beneath it. The world height
			# stays fixed for the full stance, even through a loaded turn.
			plant_anchor[j]=Vector3(gait_target.x,grounded_ankle_y(),gait_target.z)
			var foot_forward:=rig.global_basis*shin*Basis.from_euler(ankles[j].rotation)*Vector3.FORWARD
			plant_forward[j]=Vector3(foot_forward.x,0,foot_forward.z).normalized()
			planted[j]=true
		var local_heading:=rig.global_basis.inverse()*plant_forward[j]
		var yaw:=atan2(-local_heading.x,-local_heading.z)
		var reach:=rig.to_local(plant_anchor[j]).distance_to(hip)
		var reach_fade:=1.0-smoothstep(THIGH+SHIN+0.002,THIGH+SHIN+0.035,reach)
		var yaw_fade:=1.0-smoothstep(0.65,0.85,absf(yaw))
		var hold:=minf(reach_fade,yaw_fade)
		# An anchored stance must be solved in full. Blending joint angles
		# while calling the foot support can drag the boot off a fixed anchor.
		# At the geometric limit explicitly start toe-off: blend the actual
		# ankle target (not individual joint angles), and never re-plant the
		# same foot before its next swing. The former support legitimately
		# transfers as the foot moves toward the procedural recovery step.
		if hold<0.999 and not plant_releasing[j]:
			planted[j]=false
			plant_releasing[j]=true
			plant_release_weight[j]=hold
		if plant_releasing[j]:
			plant_release_weight[j]=minf(hold,plant_release_weight[j])
			var w:=plant_release_weight[j]
			if w<0.035: continue
			var recovery_target:=gait_target.lerp(plant_anchor[j],w)
			# Interpolate spatially along the actual stance plane and keep
			# the boot level; the next airborne swing owns true lift.
			solve_ankle(j,recovery_target,yaw*w)
			continue
		if not solve_ankle(j,plant_anchor[j],yaw):
			planted[j]=false
			plant_releasing[j]=true
			plant_release_weight[j]=0.0

func clear_preparation()->void:
	prepare_time=0.0
	prepare_world=Vector3.INF
	prepare_visual_world=Vector3.INF
	prepare_leg=-1
	prepare_visual_weight=0.0
	prepare_kind=0
	prepare_weight=0.0
	receive_prepare_blend=0.0
	prepare_style="instep_cushion"
	prepare_pressure=0.0

func prepare_kick_pose(contact_world:Vector3,weight:float=0.65)->void:
	if contact_world.is_finite() and anim_bridge.active==AnimBridge.Action.LOCOMOTION and slide_time<=0:
		if prepare_kind!=1: clear_preparation()
		prepare_world=contact_world
		prepare_kind=1
		prepare_time=0.12
		prepare_weight=clampf(weight,0,1)

func prepare_receive_pose(contact_world:Vector3,weight:float=0.45,incoming:Vector3=Vector3.ZERO,pressure_gap:float=INF)->void:
	if contact_world.is_finite() and anim_bridge.active==AnimBridge.Action.LOCOMOTION and slide_time<=0 and header_time<=0 and not is_keeper:
		var fresh:=prepare_kind not in [2,3,4] or (prepare_time<=0.0 and receive_prepare_blend<=0.01)
		if fresh:
			receive_prepare_blend=0.0
			prepare_leg=-1
		var plan:=ReceivePose.anticipate(position,contact_world,incoming,velocity)
		prepare_world=plan.point
		prepare_style=plan.style
		prepare_kind=3 if prepare_style=="chest_trap" else (4 if prepare_style=="thigh_control" else 2)
		prepare_visual_world=ReceivePose.preview_ground_point(position,contact_world,incoming,velocity) if prepare_kind==2 else prepare_world
		var local:=rig.to_local(prepare_visual_world)
		if prepare_kind==2:
			prepare_style=ReceivePose.ground_style(incoming,velocity,facing,prepare_visual_world-position,pressure_gap)
		# Hold the chosen foot through small target movements around the
		# centreline; switching becomes appropriate only for a real new side.
		if prepare_leg<0:
			if absf(local.x)>0.12: prepare_leg=0 if local.x<0.0 else 1
			elif velocity.length()>1.0: prepare_leg=0 if locomotion.foot(0).y>locomotion.foot(1).y else 1
			else: prepare_leg=kick_leg
		elif absf(local.x)>0.23: prepare_leg=0 if local.x<0.0 else 1
		prepare_time=0.12
		prepare_pressure=ReceivePose.pressure_weight(pressure_gap)
		prepare_weight=clampf(weight,0,1)

func clear_contact_support()->void:
	contact_support_leg=-1
	contact_support_world=Vector3.INF
	contact_support_action=AnimBridge.Action.LOCOMOTION

func plant_contact_support(index:int)->void:
	if index<0 or index>1: return
	athlete_skeleton.force_update_all_bone_transforms()
	var ankle:=ankle_world(index)
	# A support foot must be close to the ground, not caught mid-air in a
	# sprint/tackle. Do not force an aerial stance into an impossible IK target.
	if not ankle.is_finite() or absf(ankle.y-global_position.y)>0.16: return
	if absf(ankle.y-grounded_ankle_y())<0.08:
		var target:=Vector3(ankle.x,grounded_ankle_y(),ankle.z)
		if solve_ankle(index,target):
			ankle=target
			# The striking leg and its registered physics contact are
			# untouched; only the opposing boot is corrected in this frame.
			sync_skin()
	contact_support_leg=index
	contact_support_world=ankle
	contact_support_forward=facing
	contact_support_action=anim_bridge.active

func blend_contact_support()->void:
	if contact_support_leg<0: return
	if anim_bridge.active!=contact_support_action or anim_bridge.impact_frame<0:
		clear_contact_support()
		return
	var t:=anim_bridge.follow_progress()
	if t>=0.42:
		clear_contact_support()
		return
	var heading:=rig.global_basis.inverse()*contact_support_forward
	var yaw:=atan2(-heading.x,-heading.z)
	var index:=contact_support_leg
	var before_hip:Vector3=legs[index].rotation
	var before_knee:Vector3=knees[index].rotation
	var before_ankle:Vector3=ankles[index].rotation
	# Release before the body outruns the plant or turns far enough that
	# locking the boot would twist its ankle. Existing recovery pose wins.
	if absf(yaw)>0.70 or not solve_ankle(index,contact_support_world,yaw):
		clear_contact_support()
		return
	var w:=1.0-smoothstep(0.14,0.42,t)
	legs[index].rotation=Quaternion.from_euler(before_hip).slerp(Quaternion.from_euler(legs[index].rotation),w).get_euler()
	knees[index].rotation=Quaternion.from_euler(before_knee).slerp(Quaternion.from_euler(knees[index].rotation),w).get_euler()
	ankles[index].rotation=Quaternion.from_euler(before_ankle).slerp(Quaternion.from_euler(ankles[index].rotation),w).get_euler()

func start_pose_transition()->void:
	clear_contact_support()
	impact_pose.clear()
	impact_leg=-1
	impact_target=Vector3.INF
	impact_foot=Vector3.INF
	pose_from.clear()
	for j in range(2):
		pose_from.append_array([legs[j].rotation,knees[j].rotation,ankles[j].rotation,arms[j].rotation,elbows[j].rotation])
	pose_blend_time=pose_blend_total

func blend_contact_followthrough()->void:
	if impact_leg<0 or impact_pose.size()!=3: return
	var is_feint:=anim_bridge.active==AnimBridge.Action.FEINT
	var progress:=clampf(skill_impact_clock/0.095,0.0,1.0)*0.32 if is_feint else anim_bridge.follow_progress()
	if anim_bridge.active not in [AnimBridge.Action.PASS,AnimBridge.Action.SHOOT,AnimBridge.Action.RECEIVE,AnimBridge.Action.FEINT] or progress>=0.32:
		impact_pose.clear()
		impact_leg=-1
		return
	var weight:=smoothstep(0.0,0.32,progress)
	var joints:Array[Node3D]=[legs[impact_leg],knees[impact_leg],ankles[impact_leg]]
	for j in range(3):
		joints[j].rotation=Quaternion.from_euler(impact_pose[j]).slerp(Quaternion.from_euler(joints[j].rotation),weight).get_euler()

func blend_secondary_pose(delta:float)->void:
	# Contact leg is authoritative at impact. Blend only secondary arms
	# through the first 100ms; never defer the physical impulse.
	if pose_blend_time<=0 or pose_from.size()!=10: return
	pose_blend_time=maxf(0.0,pose_blend_time-delta)
	var t:=smoothstep(0.0,1.0,1.0-pose_blend_time/pose_blend_total)
	for j in range(2):
		arms[j].rotation=Quaternion.from_euler(pose_from[j*5+3]).slerp(Quaternion.from_euler(arms[j].rotation),t).get_euler()
		elbows[j].rotation=Quaternion.from_euler(pose_from[j*5+4]).slerp(Quaternion.from_euler(elbows[j].rotation),t).get_euler()
	if pose_blend_time<=0: pose_from.clear()

func solve_ball_contact(index:int,contact_world:Vector3,yaw_offset:float=0.0,boot_surface:Vector3=Vector3(0,-0.025,-0.14))->void:
	# Fit the selected original boot surface to the actual ball sphere.
	# Only the render rig moves; an unreachable contact stays measurable.
	var local:=rig.to_local(contact_world)
	var boot_yaw:=atan2(-local.x,-local.z)
	var yaw:=clampf(boot_yaw+yaw_offset,-0.65,0.65)
	var sole:=boot_surface
	var approach:=Vector3(contact_world.x-position.x,0,contact_world.z-position.z).normalized()
	var surface:=contact_world-approach*0.11
	var ankle_target:=surface-rig.global_basis*Basis(Vector3.UP,yaw)*sole
	impact_target=contact_world
	var fitted:=solve_ankle(index,ankle_target,yaw)
	# The side surface may be just beyond anatomical reach. Fall back to
	# the toe rather than stretching the leg or moving the body/ball.
	if not fitted and sole!=Vector3(0,-0.025,-0.14):
		sole=Vector3(0,-0.025,-0.14)
		ankle_target=surface-rig.global_basis*Basis(Vector3.UP,yaw)*sole
		fitted=solve_ankle(index,ankle_target,yaw)
	impact_surface_local=sole
	if fitted:
		impact_leg=index
		impact_pose.assign([legs[index].rotation,knees[index].rotation,ankles[index].rotation])
	var hip:=Vector3(0,HIP_Y,0)+Quaternion.from_euler(upper_balance)*Vector3(legs[index].position.x,0,0)
	var thigh:=Basis.from_euler(legs[index].rotation)
	var shin:=thigh*Basis.from_euler(knees[index].rotation)
	impact_foot=rig.to_global(hip+thigh*Vector3(0,-THIGH,0)+shin*(Vector3(0,-SHIN,0)+Basis.from_euler(ankles[index].rotation)*sole))

func dribble_offset(heading:Vector3, pace:float) -> Vector3:
	var run:=clampf(pace/7.4,0,1)
	var cycle:=phase*TAU
	var side:=heading.cross(Vector3.UP)
	var lead:=lerpf(0.46,0.76,run)/skill("dribble")
	return heading*(lead+0.09*run*(1.0-stamina)+0.065*run*sin(2.0*cycle))+side*(0.12*run*cos(cycle))

func blend_dribble_boot(pace:float)->void:
	visual_dribble_tap_leg=-1
	visual_dribble_tap_weight=0.0
	if is_keeper or dribble_weight<0.50 or not visual_dribble_target.is_finite() or pace<0.35 or anim_bridge.active!=AnimBridge.Action.LOCOMOTION or slide_phase()!=SlidePhase.NONE or header_time>0.0 or prepare_time>0.0 or shield_weight>0.12: return
	var offset:=visual_dribble_target-position
	if offset.y>0.24 or Vector2(offset.x,offset.z).length()>0.84: return
	var local:=rig.to_local(visual_dribble_target)
	var foot:=0 if cos(phase*TAU)>0.0 else 1
	var pulse:=pow(absf(cos(phase*TAU)),4.0)*dribble_weight
	# The old contact clock stays intact. Keep the other foot's world anchor.
	# The approaching boot fits only a reachable grounded ball sample.
	if pulse<0.40 or (absf(local.x)>0.25 and local.x*float(2*foot-1)<0): return
	var side:=float(2*foot-1)
	var old_hip:=Quaternion.from_euler(legs[foot].rotation)
	var old_knee:=Quaternion.from_euler(knees[foot].rotation)
	var old_ankle:=Quaternion.from_euler(ankles[foot].rotation)
	var yaw:=clampf(atan2(-local.x,-local.z)+0.18*side,-0.65,0.65)
	var approach:=Vector3(offset.x,0,offset.z).normalized()
	var target:=visual_dribble_target-approach*0.11-rig.global_basis*Basis(Vector3.UP,yaw)*Vector3(0,-0.025,-0.14)
	if not solve_ankle(foot,target,yaw): return
	var w:=smoothstep(0.40,0.92,pulse)*0.86
	legs[foot].rotation=old_hip.slerp(Quaternion.from_euler(legs[foot].rotation),w).get_euler()
	knees[foot].rotation=old_knee.slerp(Quaternion.from_euler(knees[foot].rotation),w).get_euler()
	ankles[foot].rotation=old_ankle.slerp(Quaternion.from_euler(ankles[foot].rotation),w).get_euler()
	visual_dribble_tap_leg=foot
	visual_dribble_tap_weight=w

func update_visual_attention(delta:float,ordinary_pose:bool,pace:float)->void:
	var desired:=Vector2.ZERO
	if ordinary_pose and visual_attention_target.is_finite() and dribble_weight<0.20:
		var offset:=visual_attention_target-position
		var planar:=Vector2(offset.x,offset.z).length()
		if planar>1.6 and planar<42.0:
			# Watch the ball, not the camera. Bounded yaw is independent of
			# locomotion, and sprinting has a smaller natural glance.
			var local:=rig.global_basis.inverse()*offset
			var angle:=atan2(-local.x,-local.z)
			var range_weight:=lerpf(1.0,0.55,smoothstep(3.0,7.0,pace))
			desired.x=clampf(angle,-0.52,0.52)*range_weight
			# Tracking a high lob needs a real upward neck pitch; the
			# old symmetric 7.5 degree cap looked at the ground instead.
			var vertical:=atan2(local.y-1.45,planar)
			desired.y=clampf(vertical,-0.16,0.32)*range_weight
	if ordinary_pose and visual_dribble_target.is_finite() and dribble_weight>0.50:
		var ball_local:=rig.to_local(visual_dribble_target)
		if ball_local.length()<1.25:
			desired.x=clampf(atan2(-ball_local.x,-ball_local.z),-0.16,0.16)*0.6
			desired.y=-lerpf(0.16,0.06,smoothstep(2.0,6.0,pace))
	visual_attention=visual_attention.lerp(desired,Locomotion.response(delta,0.24))

# Optional scoped CPU measurement from the current match callback. No
# wall-clock reads in ordinary gameplay when the device probe is disabled.
static var measure_animation_work:=false
static var animation_work_us:=0
static var animation_work_calls:=0
func animate(delta:float,pace:float,actual_motion:Vector3=Vector3.INF)->void:
	var measured_start:=Time.get_ticks_usec() if measure_animation_work else 0
	cancel_celebration()
	anim_bridge.update(delta,pace,dribble_weight)
	gait=move_toward(gait,clampf(pace/3.0,0,1),delta*5.0)
	var physics_run:=clampf(pace/7.4,0,1)
	var cycles:=lerpf(0.90,2.65,physics_run)
	# Existing ball-touch and feint clock is deliberately bit-for-bit preserved.
	phase=fposmod(phase+delta*cycles*gait,1.0)
	var planar:=Vector3(actual_motion.x,0,actual_motion.z) if actual_motion.is_finite() else Vector3(velocity.x,0,velocity.z)
	var visual_pace:=planar.length() if actual_motion.is_finite() else pace
	var actual_heading:=planar.normalized() if planar.length()>0.08 else facing
	var local_heading:=Vector2(actual_heading.dot(facing),actual_heading.dot(facing.cross(Vector3.UP)))
	locomotion.update(delta,visual_pace,local_heading,clampf(-turn_lean/0.18,-1,1),rig.scale.z,actual_heading)
	var pose_response:=Locomotion.response(delta)
	breath_clock=fposmod(breath_clock+maxf(delta,0.0),120.0)
	var ordinary_pose:=not is_keeper and anim_bridge.active==AnimBridge.Action.LOCOMOTION and slide_phase()==SlidePhase.NONE and header_time<=0.0 and prepare_time<=0.0 and receive_prepare_blend<=0.01 and charge_pose<=0.02 and shield_weight<=0.01
	update_visual_attention(delta,ordinary_pose,visual_pace)
	# Render stance communicates physical acceleration, never creates speed.
	var departure:=locomotion.departure_load if ordinary_pose else 0.0
	var planted_turn:=0.0
	if ordinary_pose and turn_phase==TurnPhase.PLANT and visual_pace>0.35:
		planted_turn=smoothstep(0.35,2.5,visual_pace)*turn_severity

	var run_blend:=locomotion.run_blend
	var motion:=locomotion.activity
	var control_posture:=smoothstep(0.45,0.85,dribble_weight)*motion if ordinary_pose and visual_dribble_target.is_finite() else 0.0
	var ball_load:=0.0
	if control_posture>0.01:
		var local_ball:=rig.to_local(visual_dribble_target)
		if local_ball.length()<1.15:
			ball_load=clampf(local_ball.x/0.40,-1.0,1.0)*control_posture
	# Put the balance over the supporting side while the other boot works
	# the actual ball. Damped load avoids a torso snap between foot taps.
	visual_dribble_load=lerpf(visual_dribble_load,ball_load,Locomotion.response(delta,0.16))
	# Keep the last arm momentum for a fraction of a stride after braking.
	# Feet, movement and physical contact cadence keep their existing clock.
	visual_arm_activity=lerpf(visual_arm_activity,motion,Locomotion.response(delta,0.12))
	var arm_motion:=maxf(motion,visual_arm_activity) if ordinary_pose else motion
	var brake:=locomotion.brake
	var gait_turn:=locomotion.turn
	var pivot:=locomotion.pivot_load if not is_keeper and anim_bridge.active==AnimBridge.Action.LOCOMOTION and slide_phase()==SlidePhase.NONE and header_time<=0.0 and prepare_time<=0.0 and charge_pose<=0.02 and shield_weight<=0.01 else 0.0
	var pivot_side:=locomotion.pivot_side
	# A little hip lowering keeps planned foot targets within actual leg reach.
	# Shoulders lean/counter-turn independently; stance legs compensate in sync_skin.
	var reach_down:=sqrt(maxf(0.01,pow(THIGH+SHIN-0.014,2)-pow(locomotion.half_stride,2)))
	var neutral_ankle:=BOOT_ANKLE_SOLE if ordinary_pose else 0.055
	var drop:=maxf(HIP_Y-neutral_ankle-reach_down,lerpf(0.022,0.065,run_blend)*motion)+0.010*motion
	var bob_target:=(-drop+0.010*absf(sin(locomotion.phase*TAU))*motion-0.042*brake-0.042*pivot-0.022*planted_turn-0.012*departure)*rig.scale.y
	pelvis_bob=lerpf(pelvis_bob,bob_target,pose_response)
	rig.position.y=pelvis_bob
	if not is_keeper:
		rig.rotation.z=lerpf(rig.rotation.z,0.0,pose_response)
	rig.rotation.x=lerpf(rig.rotation.x,0.0,pose_response)
	var upper_target:=Vector3(-lerpf(0.025,0.17,run_blend)*motion+0.18*brake,0.15*gait_turn-0.10*sin(locomotion.phase*TAU)*motion,-0.20*gait_turn+0.025*sin(locomotion.phase*TAU)*motion)
	upper_target.x+=-0.045*locomotion.load_transfer.x
	upper_target.z+=-0.06*locomotion.load_transfer.y
	upper_target.x+=0.12*pivot+0.05*planted_turn-0.075*departure
	upper_target.y+=0.22*pivot*pivot_side
	upper_target.z-=0.18*pivot*pivot_side
	if ordinary_pose:
		# Defensive jockey/backpedal lowers the arm counterbalance and keeps
		# the body poised towards play, independent of the actual travel path.
		upper_target.x+=0.12*locomotion.backpedal
		upper_target.z-=0.08*locomotion.side_shuffle
		upper_target.x-=0.072*control_posture
		upper_target.z+=0.14*visual_dribble_load
		upper_target.z-=0.043*locomotion.support_bias()*(1.0-0.45*absf(locomotion.side_shuffle))
	if is_keeper: upper_target=Vector3.ZERO
	upper_balance=upper_balance.lerp(upper_target,pose_response)
	kick_time=anim_bridge.remaining if anim_bridge.active in [AnimBridge.Action.PASS,AnimBridge.Action.SHOOT] else 0.0
	for j in range(2):
		var foot:=locomotion.foot(j)
		var swing:=foot.y*lerpf(0.06,0.22,run_blend)*motion
		# Dribble taps still use the real physical contact phase, not the visual
		# locomotion phase. The ball solver and hit windows are unchanged.
		var physical_f:=fposmod(phase+float(j)*0.5,1.0)
		var tap:=dribble_weight*gait*pow(maxf(0,cos(physical_f*TAU)),4.0)
		var travel:=foot.x*locomotion.half_stride*motion
		var forward:=travel*locomotion.direction.x+0.075*tap
		forward+=(0.065*brake+0.045*planted_turn)*maxf(foot.x,0.0)
		var lateral:=clampf(travel*locomotion.direction.y,-0.29,0.29)+0.035*gait_turn*motion
		# Only the swinging foot takes the wider, slightly higher recovery
		# step; the world-anchored stance foot remains ground-controlled.
		var outside:=0.5+0.5*float(2*j-1)*pivot_side
		lateral+=pivot*foot.y*pivot_side*(0.035+0.085*outside)
		swing+=0.060*pivot*foot.y*(0.45+0.55*outside)+0.025*departure*foot.y
		var ankle_height:=0.055
		if ordinary_pose:
			ankle_height=(grounded_ankle_y()-global_position.y)/maxf(0.1,rig.scale.y)
		pose_leg(j,forward,swing+0.032*tap,lateral,ankle_height)
		ankles[j].rotation.y=(1-2*j)*tap*0.32+0.10*gait_turn*foot.y
		# The true ankle bone articulates during foot recovery, while the
		# world-locked stance boot, physical dribble tap and contact IK win.
		if ordinary_pose and block_time<=0.0 and tap<0.15:
			var roll:=locomotion.swing_roll(j)*(1.0-smoothstep(0.0,0.45,dribble_weight))
			# Preserve toe clearance during a low walking stride.
			ankles[j].rotation.x+=clampf(roll,-swing/0.21,swing/0.13)
		arms[j].rotation.y=lerpf(arms[j].rotation.y,0.0,pose_response)
		arms[j].rotation.x=-foot.x*lerpf(0.25,0.92,run_blend)*arm_motion*locomotion.direction.x
		elbows[j].rotation.x=lerpf(0.12,1.03+0.26*foot.x,arm_motion)
	if is_keeper:
		for j in 2:
			arms[j].rotation.z=(2*j-1)*0.22
		save_time=maxf(0,save_time-delta)
		rig.position.y+=jump_height
		rig.position.x=0
		rig.rotation.z=0
		update_keeper_visual(delta)
		if visual_pace<2.8 or keeper_visual_extension>0.005:
			keeper_ready_pose(keeper_visual_extension)
		if keeper_hands and anim_bridge.active in [AnimBridge.Action.SAVE,AnimBridge.Action.LOCOMOTION]:
			keeper_hold_pose(1.0)
		if save_time>0:
			save_pose(1.0)
		fit_keeper_hold(delta)
	if not is_keeper:
		for j in range(2):
			var spread:=0.11+0.24*brake+0.12*absf(gait_turn)+0.12*pivot
			if ordinary_pose:
				var jockey:=maxf(locomotion.backpedal,absf(locomotion.side_shuffle))
				spread+=0.28*jockey
				arms[j].rotation.x=lerpf(arms[j].rotation.x,0.26-0.16*float(2*j-1)*locomotion.side_shuffle,jockey)
				elbows[j].rotation.x=lerpf(elbows[j].rotation.x,0.86,jockey)
			arms[j].rotation.z=lerpf(arms[j].rotation.z,(2*j-1)*spread,pose_response)
	var stage:=slide_phase()
	var aerial_action:=header_time>0.0 and not is_keeper and anim_bridge.active==AnimBridge.Action.HEADER
	var defensive_action:=not is_keeper and (stage!=SlidePhase.NONE or (tackle_time>0.0 and anim_bridge.active==AnimBridge.Action.TACKLE))
	# Preserve actual stride/mocap under the action. Abruptly switching off
	# captured gait at slide/header/tackle entry used to jump a full radian,
	# even at 120 Hz. No changes to the physical action clocks or velocity.
	var action_gait:=aerial_action or defensive_action
	if action_gait: apply_cmu_motion(visual_pace,delta,true)
	if stage!=SlidePhase.NONE:
		var down:=smoothstep(0.0,0.12,0.46-slide_time) if slide_time>0 else smoothstep(0.0,0.40,slide_recovery)
		var push:=sin(PI*slide_recovery/0.40) if stage==SlidePhase.GETUP else 0.0
		var contact:=0.0
		if anim_bridge.active==AnimBridge.Action.TACKLE and anim_bridge.impact_frame>=0:
			contact=1.0-smoothstep(0.0,7.0,float(anim_bridge.frame_index()-anim_bridge.impact_frame))
		var weight:=maxf(maxf(down,push*0.82),contact)
		rig.rotation.x=lerpf(rig.rotation.x,0.46*down-0.38*push,weight)
		rig.position.y=lerpf(pelvis_bob,-0.53,down)
		# One straight leading boot, one bent trailing leg, then asymmetric
		# push off the grass. Blend the whole limb, including ankles, instead
		# of replacing both thigh/knee angles at the first and last frame.
		legs[0].rotation.x=lerpf(legs[0].rotation.x,lerpf(0.95,1.17,contact)+0.32*push,weight)
		legs[1].rotation.x=lerpf(legs[1].rotation.x,0.68+0.58*push,weight)
		knees[0].rotation.x=lerpf(knees[0].rotation.x,-0.12-0.84*push,weight)
		knees[1].rotation.x=lerpf(knees[1].rotation.x,-0.78-0.92*push,weight)
		ankles[0].rotation.x=lerpf(ankles[0].rotation.x,-0.35+0.16*push,weight)
		ankles[1].rotation.x=lerpf(ankles[1].rotation.x,0.15+0.35*push,weight)
		arms[0].rotation.z=lerpf(arms[0].rotation.z,-0.85,down)
		arms[1].rotation.z=lerpf(arms[1].rotation.z,0.85,down)
		arms[1].rotation.x=lerpf(arms[1].rotation.x,-0.55,push)
		upper_balance=upper_balance.lerp(Vector3(0.09,-0.13,-0.10),down*0.55)
	elif tackle_time>0 and anim_bridge.active==AnimBridge.Action.TACKLE:
		var reach:=smoothstep(0.0,0.22,tackle_time) if anim_bridge.impact_frame>=0 else sin(PI*clampf(tackle_time/0.25,0,1))
		legs[kick_leg].rotation.x=lerpf(legs[kick_leg].rotation.x,0.62,reach)
		knees[kick_leg].rotation.x=lerpf(knees[kick_leg].rotation.x,-0.28,reach)
		ankles[kick_leg].rotation.x=lerpf(ankles[kick_leg].rotation.x,-0.26,reach)
		upper_balance.x=lerpf(upper_balance.x,-0.22,reach)
		arms[1-kick_leg].rotation.z=lerpf(arms[1-kick_leg].rotation.z,(1-2*kick_leg)*0.74,reach)
	if block_time>0:
		block_time=maxf(0,block_time-delta)
		if stage==SlidePhase.NONE and anim_bridge.active==AnimBridge.Action.LOCOMOTION:
			pose_block(smoothstep(0,0.20,block_time))
	if is_keeper and kick_time>0 and technique in ["throw_out","roll_short"]:
		release_pose(technique,anim_bridge.blend)
	elif anim_bridge.windup_ticks>0:
		windup_pose()
	elif kick_time>0 and technique=="one_touch_redirect" and anim_bridge.active==AnimBridge.Action.PASS:
		pose_one_touch(anim_bridge.follow_progress(),anim_bridge.blend)
	elif kick_time>0 and anim_bridge.active in [AnimBridge.Action.PASS,AnimBridge.Action.SHOOT]:
		var t:=anim_bridge.follow_progress()
		var is_pass:=anim_bridge.active==AnimBridge.Action.PASS
		# Continuous captured gait underneath the authored outside/inside
		# foot recovery avoids a sudden arm reset on return to locomotion.
		if not anim_bridge.cross and technique in ["PLASE","DIŞ"]:
			apply_cmu_motion(visual_pace,delta,true)
		rig.rotation.x=0.035*kick_power*sin(TAU*t)
		var follow:float=lerpf(0.45,0.83 if is_pass else 1.25,smoothstep(0.0,0.30,t))
		var blend:=1.0-smoothstep(0.36,1.0,t)
		if is_pass:
			ankles[striking_foot()].rotation.y=(1-2*striking_foot())*0.50*blend
			arms[striking_foot()].rotation.z=(2*striking_foot()-1)*0.25*blend
		legs[striking_foot()].rotation.x=lerpf(legs[striking_foot()].rotation.x,follow*(0.72+0.28*kick_power),blend)
		knees[striking_foot()].rotation.x=lerpf(knees[striking_foot()].rotation.x,-0.18-0.48*sin(t*PI),blend)
		ankles[striking_foot()].rotation.x=lerpf(ankles[striking_foot()].rotation.x,-0.24-0.32*sin(PI*minf(t*3.0,1.0)),blend)
		arms[1-striking_foot()].rotation.x=lerpf(arms[1-striking_foot()].rotation.x,-follow*0.62,blend)
		var turn:float=(1 if striking_foot()==1 else -1)*blend
		# A readable post-contact shoulder/torso counterrotation. The
		# damped envelope is zero at impact and recovery; CMU swing and
		# the physical contact-leg IK remain authoritative as before.
		var transfer:=sin(PI*t)*blend
		var torso_twist:=0.17 if is_pass else 0.38
		if anim_bridge.cross: torso_twist=0.42
		if technique=="PLASE": torso_twist*=0.78
		elif technique=="DIŞ": torso_twist*=-0.70
		upper_balance.y=lerpf(upper_balance.y,upper_target.y+float(2*striking_foot()-1)*torso_twist,transfer)
		upper_balance.z=lerpf(upper_balance.z,upper_target.z-float(2*striking_foot()-1)*0.16,transfer)
		upper_balance.x=lerpf(upper_balance.x,upper_target.x-(0.055 if is_pass else 0.13),transfer)
		# Actual outgoing angle drives a restrained shoulder and boot finish;
		# no change to facing, collision or the planted support-foot anchor.
		upper_balance.y+=kick_visual_yaw*0.28*transfer
		legs[striking_foot()].rotation.z+=kick_visual_yaw*0.22*transfer
		ankles[striking_foot()].rotation.y+=kick_visual_yaw*0.36*transfer
		arms[striking_foot()].rotation.x=lerpf(arms[striking_foot()].rotation.x,0.32+0.26*transfer,transfer)
		if anim_bridge.cross:
			var arc:=sin(PI*t)*blend
			legs[striking_foot()].rotation.z+=turn*0.34*arc
			legs[striking_foot()].rotation.x+=0.32*arc
			arms[1-striking_foot()].rotation.z=-turn*0.92*arc
		elif technique in ["PLASE","DIŞ"]:
			var angle:=turn*(0.72 if technique=="PLASE" else -0.56)
			# The finishing boot and counter-arm unfold after contact and
			# release into stride, instead of an instant lateral arm snap.
			var carve:=smoothstep(0.0,0.19,t)*(1.0-smoothstep(0.50,1.0,t))
			ankles[striking_foot()].rotation.y=lerpf(ankles[striking_foot()].rotation.y,angle,carve)
			legs[striking_foot()].rotation.z+=angle*0.35*carve
			arms[1-striking_foot()].rotation.z=lerpf(arms[1-striking_foot()].rotation.z,-turn*0.92,carve)
		elif technique=="drop_kick":
			legs[striking_foot()].rotation.x+=0.66*blend
			arms[1-striking_foot()].rotation.z=-turn*1.17
		elif technique=="AŞIRT":
			ankles[striking_foot()].rotation.x=lerpf(ankles[striking_foot()].rotation.x,0.48,blend)
			knees[striking_foot()].rotation.x=-0.68*blend
			legs[striking_foot()].rotation.x=(0.55+0.40*sin(PI*t))*blend
			upper_balance.x=0.18*blend
		elif technique=="VOLE":
			legs[striking_foot()].rotation.x=lerpf(legs[striking_foot()].rotation.x,1.6,blend)
			knees[striking_foot()].rotation.x=-0.12
			arms[1-striking_foot()].rotation.z=-turn*1.05
		elif technique=="YARIM VOLE":
			legs[striking_foot()].rotation.x=lerpf(legs[striking_foot()].rotation.x,0.88,blend)
			knees[striking_foot()].rotation.x=lerpf(knees[striking_foot()].rotation.x,-0.28,blend)
			upper_balance.x=lerpf(upper_balance.x,-0.16,blend)
			arms[1-striking_foot()].rotation.z=-turn*0.72
		elif technique=="RÖVEŞATA":
			overhead_pose(t,blend)
		elif technique in ["GÜÇ","POWER","SERT"]:
			rig.rotation.x=-0.22*blend
			legs[striking_foot()].rotation.x+=0.31*blend
		if t<0.30 and technique!="RÖVEŞATA":
			pose_leg(1-striking_foot(),0.04,0)
	elif anim_bridge.active==AnimBridge.Action.RECEIVE:
		var t:=anim_bridge.progress()
		# A short load and rise reads as weight transfer rather than a static trap.
		# Exact contact leg and support are still solved after this render offset.
		rig.position.y-=0.052*receive_intensity*smoothstep(0.06,0.30,t)*(1.0-smoothstep(0.45,0.90,t))
		pose_receive_contact((1.0-smoothstep(0.0,1.0,t))*anim_bridge.blend)
	elif anim_bridge.active==AnimBridge.Action.FEINT:
		# Keep the underlying stride moving during the fake. The original
		# authored action enters and exits on a continuous skeletal envelope.
		# No changes to the physical boot-contact window or body velocity.
		apply_cmu_motion(visual_pace,delta,true)
		var base_upper:=upper_balance
		var base:Array[Vector3]=[]
		for j in range(2):
			base.append_array([legs[j].rotation,knees[j].rotation,ankles[j].rotation,arms[j].rotation,elbows[j].rotation])
		var t:=anim_bridge.progress()
		var weight:=smoothstep(0.0,0.20,t)*(1.0-smoothstep(0.60,1.0,t))
		var w:=sin(t*PI)
		var load:=sin(PI*clampf(t*1.4,0,1))
		var exit:=smoothstep(0.48,0.82,t)*(1.0-smoothstep(0.82,1.0,t))
		var side:float=anim_bridge.side
		var foot:=1 if side>0 else 0
		match anim_bridge.technique:
			"step_over":
				pose_leg(foot,0.35*w,0.21*w,-side*0.26*sin(TAU*t))
				pose_leg(1-foot,-0.06*load,0.0,-side*0.09*load)
				upper_balance.y=side*0.36*w
				upper_balance.z=-side*0.19*load
			"chop_cut":
				pose_leg(1-foot,0.30*w,0.15*w,side*0.28*w)
				pose_leg(foot,-0.13*load,0.0,-side*0.10*load)
				ankles[1-foot].rotation.y=side*0.88*w
				upper_balance.y=-side*0.46*w+side*0.28*exit
				upper_balance.z=side*0.26*load
			"sole_roll":
				pose_leg(foot,0.27*w,0.105*w,side*lerpf(-0.15,0.26,t)*w)
				pose_leg(1-foot,-0.06*load,0.0,-side*0.10*load)
				ankles[foot].rotation.x=0.28*w
				upper_balance.z=-side*0.28*w
			_:
				upper_balance.z=side*0.51*load-side*0.34*exit
				upper_balance.y=side*0.22*load
				legs[foot].rotation.z+=side*0.25*w
				pose_leg(1-foot,-0.05*load,0.0,-side*0.09*load)
		upper_balance.x=base_upper.x+0.13*load-0.09*exit
		arms[1-foot].rotation.z=-side*0.84*w
		arms[foot].rotation.z=side*0.45*load
		arms[foot].rotation.x=-0.52*load+0.32*exit
		elbows[foot].rotation.x=0.80*w
		upper_balance=base_upper.lerp(upper_balance,weight)
		for j in range(2):
			var joints:Array[Node3D]=[legs[j],knees[j],ankles[j],arms[j],elbows[j]]
			for k in range(joints.size()):
				joints[k].rotation=Quaternion.from_euler(base[j*5+k]).slerp(Quaternion.from_euler(joints[k].rotation),weight).get_euler()
	elif aerial_action:
		var t:=clampf(1.0-header_time/HEADER_DURATION,0.0,1.0)
		var arc:=sin(PI*t)
		var weight:=smoothstep(0.0,0.14,t)*(1.0-smoothstep(0.68,1.0,t))
		# header_height()/header_reach() are the already-authoritative
		# collision proxy. Do not leave the normal running pelvis drop or
		# large render-only body lunge in front of it at the contact apex.
		# A forward/glancing jump rises upright before real impact; the
		# diving header alone has a physics-matched pitch. Follow-through
		# is still an original post-impact neck/torso action.
		var align:=smoothstep(0.0,0.12,t)*(1.0-smoothstep(0.80,1.0,t))
		rig.position.y+=jump_height-pelvis_bob*align
		rig.rotation.x=0.0
		upper_balance.x=lerpf(upper_balance.x,0.0,align)
		upper_balance.z=lerpf(upper_balance.z,0.0,align)
		if header_form=="dive":
			rig.rotation.x=-0.4*arc
			rig.position.y-=0.37*arc
		elif header_form=="glance":
			upper_balance.y=lerpf(upper_balance.y,anim_bridge.side*0.69*arc,weight)
			upper_balance.z=lerpf(upper_balance.z,anim_bridge.side*0.065*arc,weight)
		for j in range(2):
			var lead:=j==kick_leg
			# Airborne knee tuck and asymmetrical counterbalance read as a
			# genuine leap; diving header trails the legs behind the body.
			var thigh:=0.40 if lead else 0.17
			var knee:=-0.88 if lead else -0.54
			if header_form=="dive":
				thigh=-0.28 if lead else -0.39
				knee=-0.37 if lead else -0.60
			legs[j].rotation.x=lerpf(legs[j].rotation.x,thigh,weight)
			knees[j].rotation.x=lerpf(knees[j].rotation.x,knee,weight)
			ankles[j].rotation.x=lerpf(ankles[j].rotation.x,0.19 if header_form!="dive" else 0.32,weight)
			arms[j].rotation.z=lerpf(arms[j].rotation.z,(2*j-1)*0.80,weight)
			arms[j].rotation.x=lerpf(arms[j].rotation.x,-0.63,weight)
			elbows[j].rotation.x=lerpf(elbows[j].rotation.x,0.83,weight)
		# Running-leap arm reference contributes only during the jump;
		# the base gait underneath is already evaluated once.
		if header_form!="dive":
			var reference:=0.55*smoothstep(0.04,0.22,t)*(1.0-smoothstep(0.74,0.98,t))
			if reference>0.01:
				blend_cmu_upper("run_leap","motion",t,reference,anim_bridge.side<0)
				mocap_extra_frames+=1
		header_follow=lerpf(header_follow,1.0 if header_resolved else 0.0,Locomotion.response(delta,0.09))
		rig.rotation.x-=0.15*arc*header_follow
	elif charge_pose>0.02 and not is_keeper and pace<3.5 and anim_bridge.active==AnimBridge.Action.LOCOMOTION:
		legs[kick_leg].rotation.x=lerpf(legs[kick_leg].rotation.x,-0.52,charge_pose*0.8)
		knees[kick_leg].rotation.x=lerpf(knees[kick_leg].rotation.x,-0.55,charge_pose)
	if wall_time>0:
		wall_time=maxf(0,wall_time-delta)
		if anim_bridge.active==AnimBridge.Action.LOCOMOTION:
			var air:=0.46-wall_time
			rig.position.y+=maxf(0,4.9*air*(0.46-air))
			for j in range(2):
				arms[j].rotation.x=0.48
				elbows[j].rotation.x=1.15
	signal_time=maxf(0,signal_time-delta)
	if anim_bridge.active==AnimBridge.Action.LOCOMOTION and not is_keeper and charge_pose<=0.02:
		if shield_weight>0:
			var side:=1 if shield_axis.dot(facing.cross(Vector3.UP))>=-0.05 else -1
			upper_balance=Vector3(-0.22,side*0.55,side*0.16)*shield_weight
			arms[0 if side>0 else 1].rotation.z=-side*1.08*shield_weight
		elif signal_time>0:
			var w:=sin(PI*signal_time/0.68)
			arms[1].rotation.x=lerpf(arms[1].rotation.x,1.52 if signal_run else 0.76,w)
			arms[1].rotation.z=lerpf(arms[1].rotation.z,0.44 if signal_run else 1.12,w)
			elbows[1].rotation.x=lerpf(elbows[1].rotation.x,0.08 if signal_run else 0.65,w)
	# Preparation is a render layer over measured gait. Preserve the non-
	# striking support boot after the receiving shoulders have been posed.
	prepare_visual_weight=0.0
	if anim_bridge.active!=AnimBridge.Action.LOCOMOTION and (prepare_time>0.0 or receive_prepare_blend>0.001):
		clear_preparation()
	if (prepare_time>0 or receive_prepare_blend>0.001) and anim_bridge.active==AnimBridge.Action.LOCOMOTION:
		prepare_time=maxf(0.0,prepare_time-delta)
		var preview:=prepare_world if prepare_kind==1 else prepare_visual_world
		var local:=rig.to_local(preview) if preview.is_finite() else Vector3.INF
		var w:=prepare_weight
		if prepare_kind!=1:
			var desired:=prepare_weight*smoothstep(0.0,0.09,prepare_time) if local.length()<1.8 else 0.0
			receive_prepare_blend=move_toward(receive_prepare_blend,desired,delta*(5.0 if desired>receive_prepare_blend else 8.0))
			w=receive_prepare_blend
		if local.length()<1.8 and w>0.001:
			prepare_visual_weight=w
			var leg:=kick_leg if prepare_kind==1 else maxi(0,prepare_leg)
			if prepare_kind==3:
				upper_balance.x=lerpf(upper_balance.x,-0.22-0.10*prepare_pressure,w)
				for j in 2:
					arms[j].rotation.z=lerpf(arms[j].rotation.z,(2*j-1)*(0.72+0.18*prepare_pressure),w)
					elbows[j].rotation.x=lerpf(elbows[j].rotation.x,0.58,w)
			elif prepare_kind==4:
				legs[leg].rotation.x=lerpf(legs[leg].rotation.x,0.85,w)
				knees[leg].rotation.x=lerpf(knees[leg].rotation.x,-0.95,w)
				arms[1-leg].rotation.z=lerpf(arms[1-leg].rotation.z,(1-2*leg)*0.74,w)
			elif prepare_kind==1:
				legs[leg].rotation.x=lerpf(legs[leg].rotation.x,-0.38,w)
				knees[leg].rotation.x=lerpf(knees[leg].rotation.x,-0.58,w)
				upper_balance.z=lerpf(upper_balance.z,(2*leg-1)*0.16,w)
				arms[1-leg].rotation.z=lerpf(arms[1-leg].rotation.z,(1-2*leg)*(0.55+0.12*prepare_pressure),w)
			else:
				# Aim the airborne receiving boot at the projected relative
				# entry point; exact impact IK still executes only at contact.
				var old_hip:=Quaternion.from_euler(legs[leg].rotation)
				var old_knee:=Quaternion.from_euler(knees[leg].rotation)
				var old_ankle:=Quaternion.from_euler(ankles[leg].rotation)
				var forward:=clampf(-local.z-0.10,-0.24,0.43)
				var lateral:=clampf(local.x-legs[leg].position.x,-0.25,0.25)
				pose_leg(leg,forward,0.07+0.04*prepare_pressure,lateral)
				var yaw:=clampf(atan2(-local.x,-local.z),-0.62,0.62)
				if prepare_style=="inside_cushion": yaw+=float(1-2*leg)*0.20
				elif prepare_style=="outside_cushion": yaw+=float(2*leg-1)*0.20
				ankles[leg].rotation.y=clampf(yaw,-0.68,0.68)
				legs[leg].rotation=old_hip.slerp(Quaternion.from_euler(legs[leg].rotation),w).get_euler()
				knees[leg].rotation=old_knee.slerp(Quaternion.from_euler(knees[leg].rotation),w).get_euler()
				ankles[leg].rotation=old_ankle.slerp(Quaternion.from_euler(ankles[leg].rotation),w).get_euler()
				upper_balance.z=lerpf(upper_balance.z,(1-2*leg)*0.19,w)
				upper_balance.y=lerpf(upper_balance.y,clampf(-local.x*0.45,-0.20,0.20),w)
				arms[1-leg].rotation.z=lerpf(arms[1-leg].rotation.z,(1-2*leg)*(0.55+0.18*prepare_pressure),w)
		if prepare_time<=0.0 and receive_prepare_blend<=0.001: clear_preparation()
	apply_shoulder_reaction(delta)
	update_foot_anchors(visual_pace)
	var curved_follow:=kick_time>0 and anim_bridge.windup_ticks<=0 and not anim_bridge.cross and anim_bridge.active in [AnimBridge.Action.PASS,AnimBridge.Action.SHOOT] and technique in ["PLASE","DIŞ"]
	if anim_bridge.active!=AnimBridge.Action.FEINT and not curved_follow and not action_gait: apply_cmu_motion(visual_pace,delta)
	if control_posture>0.01:
		for j in 2:
			arms[j].rotation.z=lerpf(arms[j].rotation.z,(2*j-1)*(0.30+0.14*maxf(0.0,visual_dribble_load*float(1-2*j))),control_posture*0.55)
			elbows[j].rotation.x=lerpf(elbows[j].rotation.x,0.94,control_posture*0.38)
	if ordinary_pose and visual_pace<0.25 and shoulder_reaction_time<=0.0 and not planted[0] and not planted[1]:
		# Upper-body only, after contact anchors; quiet idle breathing becomes
		# more visible when tired without shifting the physical root.
		upper_balance.x+=MotionDetail.breath(breath_clock,stamina,visual_pace)
	blend_dribble_boot(visual_pace)
	if anim_bridge.active==AnimBridge.Action.FEINT: skill_impact_clock+=delta
	blend_save_gloves(delta)
	blend_contact_followthrough()
	blend_contact_support()
	blend_secondary_pose(delta)
	if coalesce_skin_uploads and anim_bridge.active==AnimBridge.Action.LOCOMOTION:
		if skin_pose_pending: skin_coalesced+=1
		skin_pose_pending=true
	else:
		sync_skin()
	if measure_animation_work:
		animation_work_us+=Time.get_ticks_usec()-measured_start
		animation_work_calls+=1

func set_match_keeper(value:bool)->void:
	if is_keeper==value: return
	set_close_detail(false)
	is_keeper=value
	if is_instance_valid(athlete_mesh): athlete_mesh.set_instance_shader_parameter("keeper_kit",value)
	shirt=Color("#d7b932") if team==0 else Color("#59ad73")
	if not value: shirt=match_original_shirt
	if is_instance_valid(athlete_mesh):
		for j in athlete_mesh.mesh.get_surface_count():
			var name:String=athlete_mesh.mesh.surface_get_material(j).resource_name
			if name=="shirt": athlete_mesh.set_surface_override_material(j,kit(shirt))
			elif name=="socks": athlete_mesh.set_surface_override_material(j,mat(shirt))
	clear_tackle()

func set_match_dismissed(value:bool)->void:
	if discipline_dismissed==value: return
	discipline_dismissed=value
	if value:
		set_close_detail(false)
		velocity=Vector3.ZERO
		clear_tackle()
	collision_layer=0 if value else 2
	collision_mask=0 if value else 3
	visible=not value

# Current physics tick only: incoming motion before move_and_slide removes
# the collision-normal component. Keep actual collider contacts, not proximity.
var duel_pre_velocity:=Vector3.ZERO
var duel_motion_frame:=-1
var duel_body_contacts:Array[Dictionary]=[]

func clear_directional_turn()->void:
	turn_phase=TurnPhase.FREE
	turn_elapsed=0.0
	turn_entry_speed=0.0
	turn_intent=Vector3.ZERO
	turn_severity=0.0
	turn_brake_time=0.0
	turn_plant_time=0.0

func can_plant_turn()->bool:
	return not is_keeper and slide_time<=0.0 and slide_recovery<=0.0 and header_time<=0.0 and wall_time<=0.0 and shield_axis==Vector3.ZERO and charge_pose<=0.02 and prepare_time<=0.0 and anim_bridge.active==AnimBridge.Action.LOCOMOTION

func directional_target(desired:Vector3,horizontal:Vector3,delta:float)->Vector3:
	var magnitude:=desired.length()
	var pace:=horizontal.length()
	# Ignore small analog corrections and attempted motion blocked by a
	# boundary or collider; instant response from standing is unchanged.
	if not can_plant_turn() or magnitude<1.25 or delta<=0.0:
		if turn_phase!=TurnPhase.FREE: clear_directional_turn()
		return desired
	var intent:=desired/magnitude
	var motion_heading:=horizontal/pace if pace>0.05 else Vector3.ZERO
	var alignment:=motion_heading.dot(intent)
	if turn_phase==TurnPhase.FREE:
		var threshold:=5.25*skill("speed")
		if pace<threshold or locomotion.last_speed<threshold*0.92 or magnitude<threshold*0.77 or alignment>0.22:
			return desired
		turn_phase=TurnPhase.BRAKE
		turn_elapsed=0.0
		turn_entry_speed=pace
		turn_intent=intent
		turn_severity=clampf((acos(clampf(alignment,-1.0,1.0))-deg_to_rad(75.0))/deg_to_rad(105.0),0.0,1.0)
		turn_brake_time=lerpf(0.10,0.16,turn_severity)
		turn_plant_time=lerpf(0.06,0.085,turn_severity)
	else:
		# A new joystick destination remains live. Releasing/returning to
		# the direction of travel aborts the old plant immediately.
		if intent.dot(turn_intent)<0.70 and alignment>0.55:
			clear_directional_turn()
			return desired
		turn_intent=intent
	turn_elapsed+=delta
	if turn_phase==TurnPhase.BRAKE:
		if turn_elapsed+0.00001>=turn_brake_time:
			turn_phase=TurnPhase.PLANT
			turn_elapsed=maxf(0.0,turn_elapsed-turn_brake_time)
	elif turn_phase==TurnPhase.PLANT:
		if turn_elapsed+0.00001>=turn_plant_time:
			turn_phase=TurnPhase.DEPART
			turn_elapsed=maxf(0.0,turn_elapsed-turn_plant_time)
			return desired
	elif turn_phase==TurnPhase.DEPART:
		if turn_elapsed>=0.24 or (pace>1.0 and alignment>0.90):
			clear_directional_turn()
		return desired
	# Limit the target speed only during the loaded turn. CharacterBody
	# remains responsible for collisions and move_and_slide; no teleport,
	# root motion, forced stop, or extra speed/acceleration bonus.
	var plant_speed:=minf(magnitude,turn_entry_speed*lerpf(0.55,0.25,turn_severity))
	return intent*plant_speed

func drive(direction: Vector3, sprint: bool, delta: float) -> void:
	if discipline_dismissed: return
	header_lock=maxf(0.0,header_lock-delta)
	if not is_keeper:
		header_time=maxf(0.0,header_time-delta)
		var jump_t:=HEADER_DURATION-header_time
		jump_height=maxf(0.0,JUMP_SPEED*jump_t-0.5*JUMP_GRAVITY*jump_t*jump_t) if header_time>0.0 else 0.0
	tackle_cooldown=maxf(0,tackle_cooldown-delta)
	tackle_time=maxf(0,tackle_time-delta)
	var recovery_delta:=maxf(0.0,delta-slide_time)
	slide_time=maxf(0,slide_time-delta)
	var d := direction.limit_length(1.0)
	var speed_skill:=skill("speed")
	var physical_skill:=skill("physical")
	var speed := 5.0*speed_skill
	if slide_time>0:
		d=slide_direction
		speed=lerpf(0.3,7.8,slide_time/0.46)*physical_skill
		sprint=false
	elif slide_recovery>0:
		slide_recovery=maxf(0,slide_recovery-recovery_delta)
		speed*=0.45
		sprint=false
	if stamina<=0.09: sprint_recovery_locked=true
	elif stamina>=0.22: sprint_recovery_locked=false
	var sprint_active:=sprint and sprint_available() and d.length()>0.15 and slide_time<=0 and slide_recovery<=0
	if sprint_active:
		speed=available_run_speed()
		stamina=MatchFatigue.step(stamina,delta,stamina_clock_scale,skill("stamina"),str(identity.get("role","GK" if is_keeper else "CM")),d.length(),true,false)
	elif slide_time<=0 and slide_recovery<=0:
		stamina=MatchFatigue.step(stamina,delta,stamina_clock_scale,skill("stamina"),str(identity.get("role","GK" if is_keeper else "CM")),d.length(),false,false)
	var target := d*speed
	var horizontal := Vector3(velocity.x,0,velocity.z)
	target=directional_target(target,horizontal,delta)
	var accel := (14.0 if d.length()>0.12 else 20.0)*physical_skill*sqrt(speed_skill)
	if horizontal.length()>1.0 and d.dot(horizontal.normalized()) < 0.15:
		accel = 19.0
	if sprint_active:
		accel*=fatigue_acceleration()
	if header_time>0.0:
		accel*=0.45
	horizontal = target if slide_time>0 else horizontal.move_toward(target,delta*accel)
	velocity = Vector3(horizontal.x,-2.0,horizontal.z)
	var movement_start:=position
	duel_pre_velocity=velocity
	duel_motion_frame=Engine.get_physics_frames()
	duel_body_contacts.clear()
	move_and_slide()
	for contact_index in range(get_slide_collision_count()):
		var collision:=get_slide_collision(contact_index)
		var other=collision.get_collider()
		if not other is CharacterBody3D or not "duel_pre_velocity" in other: continue
		var other_incoming:Vector3=other.duel_pre_velocity if other.duel_motion_frame==duel_motion_frame else other.velocity
		duel_body_contacts.append({"victim":other,"body":position-other.position,"normal":collision.get_normal(),
			"actor_position":position,"victim_position":other.position,"victim_facing":other.facing,
			"actor_velocity":duel_pre_velocity,"victim_velocity":other_incoming})

	position.x = clampf(position.x,-34.5,34.5)
	position.z = clampf(position.z,-53,53)
	var look:=shield_axis if shield_axis!=Vector3.ZERO else d
	# During a loaded cut the hips track the achieved ground movement
	# instead of yawing into the requested direction while skating sideways.
	# The plant releases as momentum falls; departure is still responsive.
	var actual_motion:=(position-movement_start)/maxf(delta,0.0001)
	if turn_phase!=TurnPhase.FREE and shield_axis==Vector3.ZERO:
		var achieved:=Vector3(actual_motion.x,0,actual_motion.z)
		var facing_gate:=lerpf(2.9,2.35,turn_severity)
		if achieved.length()>facing_gate:
			var travel:=achieved.normalized()
			if travel.dot(d.normalized())<0.72: look=travel
	if look.length() > 0.12:
		var angle := atan2(-look.x,-look.z)
		var turn:float=wrapf(angle-rig.rotation.y,-PI,PI)
		turn_lean=lerpf(turn_lean,clampf(-turn*0.11,-0.18,0.18),minf(1,delta*9))
		rig.rotation.y=rotate_toward(rig.rotation.y,angle,delta*(1.0-0.16*dribble_weight)*lerpf(13.0,8.5,clampf(horizontal.length()/7.4,0,1)))
		facing=Vector3(-sin(rig.rotation.y),0,-cos(rig.rotation.y))
	else:
		turn_lean=move_toward(turn_lean,0,delta*0.8)
	# Keep gameplay foot-contact timing tied to the legacy velocity;
	# visual gait instead follows achieved travel after collisions/clamps.
	animate(delta,Vector2(velocity.x,velocity.z).length(),actual_motion)

func official() -> void:
	if is_instance_valid(athlete_mesh):
		for j in athlete_mesh.mesh.get_surface_count():
			if athlete_mesh.mesh.surface_get_material(j).resource_name in ["shirt","socks"]:
				athlete_mesh.set_surface_override_material(j,mat(Color("#f4cf32")))


func skill(key: String) -> float:
	return 1.0+(float(identity.get(key,60))-60.0)*0.009
