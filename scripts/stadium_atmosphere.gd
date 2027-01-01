extends Node3D
## Cosmetic stadium lighting only. One shadowed key + a cheap unshadowed
## fill for dusk/night. No physics, weather, gameplay or career state changes.
const MODES:Array[String]=["day","sunset","night"]
const DEFAULT_MODE:="day"
const Venue=preload("res://scripts/stadium_venue.gd")
var venue_profile:Dictionary=Venue.neutral()
var mode:=DEFAULT_MODE
var world:WorldEnvironment
var environment:Environment
var sky_material:ProceduralSkyMaterial
var key_light:DirectionalLight3D
var fill_light:DirectionalLight3D
var lamp_material:=StandardMaterial3D.new()
var stand_materials:Array[Dictionary]=[]
var sunset_light_step:=-1
var detail:Node3D

# Configure before attaching the node; all stand instances are built once.
func configure_venue(session:Dictionary) -> void:
	if is_inside_tree(): return
	venue_profile=Venue.for_session(session)

func seat_tint(block:int,row:int,seat:int,side_stand:bool=false) -> Color:
	if not venue_profile.active or venue_profile.neutral:
		# Preserve the exact historical neutral side-seat pattern.
		if (seat+block+row*(3 if side_stand else 1))%19==0: return Color("#d7dde0")
		return Color("#263f57") if (block+row)%3==0 else Color("#34728d")
	return Venue.seat_tint(venue_profile,block,row,seat)

func _ready() -> void:
	world=WorldEnvironment.new()
	world.name="StadiumWorld"
	environment=Environment.new()
	environment.background_mode=Environment.BG_SKY
	environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_sky_contribution=0.0
	environment.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
	environment.tonemap_mode=Environment.TONE_MAPPER_ACES
	environment.fog_enabled=true
	environment.fog_sky_affect=0.0
	environment.fog_sun_scatter=0.0
	environment.fog_aerial_perspective=0.0
	environment.volumetric_fog_enabled=false
	environment.glow_enabled=false
	var sky:=Sky.new()
	sky.radiance_size=Sky.RADIANCE_SIZE_32
	sky.process_mode=Sky.PROCESS_MODE_INCREMENTAL
	sky_material=ProceduralSkyMaterial.new()
	sky_material.sky_curve=0.23
	sky_material.ground_curve=0.16
	sky_material.sun_curve=0.12
	sky.sky_material=sky_material
	environment.sky=sky
	world.environment=environment
	add_child(world)
	key_light=DirectionalLight3D.new()
	key_light.name="StadiumKey"
	key_light.shadow_enabled=true
	key_light.directional_shadow_max_distance=55.0
	# No expensive angular-distance (PCSS) kernel; modest ordinary shadow blur.
	key_light.light_angular_distance=0.0
	key_light.shadow_blur=1.0
	add_child(key_light)
	fill_light=DirectionalLight3D.new()
	fill_light.name="StadiumBankFill"
	fill_light.shadow_enabled=false
	fill_light.sky_mode=DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	fill_light.rotation_degrees=Vector3(-59,142,0)
	add_child(fill_light)
	lamp_material.roughness=0.8
	apply_mode(mode)
	detail=preload("res://scripts/stadium_detail.gd").new()
	detail.name="StadiumDetail"
	add_child(detail)
	detail.populate(self)

func apply_mode(requested:String) -> bool:
	if requested not in MODES:
		return false
	mode=requested
	sunset_light_step=-1
	if environment==null:
		return true
	match mode:
		"sunset":
			# Warm real low-angle sunlight and half-lit lamp banks.
			set_sky(Color("#455e91"),Color("#efa66c"),Color("#424659"),Color("#ed9f6b"),19.0)
			set_environment(Color("#c8d1e5"),0.52,1.03,Color("#c9a7a1"),0.0038)
			set_key(Vector3(-25,-43,0),Color("#ffe0ad"),1.00,1.28,true)
			set_fill(Color("#d8e8ff"),0.20)
			set_lamps(Color("#f5e5c1"),0.48)
			advance_sunset(0.0)
		"night":
			# No false sun disk; asymmetric broad cool floodlight banks.
			set_sky(Color("#081324"),Color("#1d3550"),Color("#081323"),Color("#182d42"),0.0)
			set_environment(Color("#b2c4e2"),0.46,1.01,Color("#293e54"),0.0032)
			set_key(Vector3(-54,-36,0),Color("#e0ecff"),1.06,1.10,false)
			set_fill(Color("#c7ddff"),0.34)
			set_lamps(Color("#eaf3ff"),1.65)
		_:
			# Warm oblique daylight reveals the actual face/kit relief instead
			# of leaving front views entirely in shadow. The same single
			# shadowed key light and small sky preserve the mobile budget.
			set_sky(Color("#4376ae"),Color("#a6c6df"),Color("#748b90"),Color("#b3c9d4"),15.0)
			set_environment(Color("#e4eafd"),0.48,1.00,Color("#a0b9c6"),0.0015)
			set_key(Vector3(-52,145,0),Color("#fff1dc"),1.09,1.06,true)
			set_fill(Color.WHITE,0.0)
			set_lamps(Color("#e6e8cd"),0.0)
	refresh_stand_materials()
	return true

func set_sky(top:Color,horizon:Color,ground:Color,ground_horizon:Color,sun_angle:float) -> void:
	sky_material.sky_top_color=top
	sky_material.sky_horizon_color=horizon
	sky_material.ground_bottom_color=ground
	sky_material.ground_horizon_color=ground_horizon
	sky_material.sun_angle_max=sun_angle

func set_environment(ambient:Color,energy:float,exposure:float,haze:Color,density:float) -> void:
	environment.ambient_light_color=ambient
	environment.ambient_light_energy=energy
	environment.tonemap_exposure=exposure
	environment.fog_light_color=haze
	environment.fog_light_energy=0.7
	environment.fog_density=density

func set_key(rotation_value:Vector3,tint:Color,energy:float,blur:float,show_sun:bool) -> void:
	key_light.rotation_degrees=rotation_value
	key_light.light_color=tint
	key_light.light_energy=energy
	key_light.shadow_blur=blur
	key_light.sky_mode=DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY if show_sun else DirectionalLight3D.SKY_MODE_LIGHT_ONLY

func set_fill(tint:Color,energy:float) -> void:
	fill_light.light_color=tint
	fill_light.light_energy=energy
	fill_light.visible=energy>0.0

func set_lamps(tint:Color,strength:float) -> void:
	lamp_material.albedo_color=tint
	lamp_material.emission_enabled=strength>0.0
	lamp_material.emission=tint
	lamp_material.emission_energy_multiplier=strength


# Stadium bowl is outside the main illuminated pitch at night. Tint the
# existing shared materials, not the grass, player kits, ball or pitch lines.
func stand_tint() -> Color:
	match mode:
		"night": return Color(0.44,0.51,0.66,1.0)
		"sunset": return Color(0.89,0.87,0.86,1.0)
		_: return Color.WHITE

func register_stand_material(mat:StandardMaterial3D,base:Color) -> void:
	stand_materials.append({"material":mat,"base":base})
	mat.albedo_color=base*stand_tint()

func refresh_stand_materials() -> void:
	for item in stand_materials:
		item.material.albedo_color=item.base*stand_tint()


# Simulate lamps warming up slowly during a sunset match. Quantize updates
# (at most 51 per match) rather than modifying render state every physics tick.
func advance_sunset(fraction:float) -> void:
	if mode!="sunset" or not is_instance_valid(fill_light):
		return
	var step:=clampi(floori(fraction*50.0),0,50)
	if step==sunset_light_step:
		return
	sunset_light_step=step
	var fade:=smoothstep(0.0,1.0,float(step)/50.0)
	fill_light.light_energy=lerpf(0.20,0.34,fade)
	lamp_material.emission_energy_multiplier=lerpf(0.48,1.20,fade)
