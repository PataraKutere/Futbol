extends SceneTree
## Microbenchmark over the actual HUD fonts and current real match scene.
## Measures CPU text measurements / radar projections; NOT render or phone FPS.
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const HudRegular=preload("res://assets/hud/fonts/Inter-Regular.ttf")
const HudBold=preload("res://assets/hud/fonts/Inter-Bold.ttf")
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS HUD_PERF ",label)
	else:
		failures+=1
		push_error("FAIL HUD_PERF "+label)
func legacy_text(label:String,px:int,bold:bool,width:float)->Vector2:
	var font:Font=HudBold if bold else HudRegular
	var actual:=px
	if width>0:
		while actual>9 and font.get_string_size(label,0,-1,actual).x>width: actual-=1
	return Vector2(font.get_string_size(label,0,-1,actual).x,actual)
func text_bench(h,rows:Array,optimized:bool)->Dictionary:
	var total:=Vector2.ZERO
	var start:=Time.get_ticks_usec()
	for row in rows:
		total+=h.hud_text_metrics(row[0],row[1],row[2],row[3]) if optimized else legacy_text(row[0],row[1],row[2],row[3])
	return {"us":Time.get_ticks_usec()-start,"checksum":[total.x,total.y]}
func legacy_radar(h,pos:Vector3)->Vector2:
	var rect:Rect2=h.radar_rect().grow(-8.0*h.hud_scale)
	var uv:=Vector2(-pos.z/105.0,pos.x/68.0).clamp(Vector2(-0.5,-0.5),Vector2(0.5,0.5))
	return rect.get_center()+uv*rect.size
func radar_bench(h,points:Array[Vector3],optimized:bool)->Dictionary:
	var total:=Vector2.ZERO
	var start:=Time.get_ticks_usec()
	for i in 1000:
		var rect:Rect2=h.radar_rect().grow(-8.0*h.hud_scale)
		for point in points:
			total+=h.radar_point_in_rect(point,rect) if optimized else legacy_radar(h,point)
	return {"us":Time.get_ticks_usec()-start,"checksum":[total.x,total.y]}
func run()->void:
	Career.session={}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	m.set_physics_process(false)
	var h=m.controls
	# Same repeated static labels plus changing realistic match clock, score,
	# possession, player names and optional telemetry. Deliberately exercise fit.
	var rows:Array=[]
	var labels:=["FUTBOL","MAV","KIR","TOP SENDE","TAKIMINDA","RAKİPTE","1. YARI","TAKİP","ANA MENÜ","PERFORMANS","ŞUT","PAS","ORTA","ARA PAS","DEPAR","MÜDAHALE","KAY","BASKI","TOPA KOŞ","90 GEN","PAS SANA GELİYOR",h.player_display_name(),"UZUN TÜRKÇE OYUNCU ADI 1903"]
	for frame in 900:
		for i in labels.size():
			var px:int=h.hud_font_size(16.0 if i%3!=0 else 23.0,h.top_scale)
			rows.append([labels[i],px,i%2==0,42.5 if i%5==0 else 104.5])
		rows.append(["%02d:%02d"%[frame/60,frame%60],18,true,64.0])
		rows.append(["%02d FPS • %.1f ms"%[55+frame%6,16.0+float(frame%5)*0.1],12,false,88.0])
		rows.append([str(frame%100)+"% MAV",13,true,68.0])
	var equal:=true
	for row in rows:
		if h.hud_text_metrics(row[0],row[1],row[2],row[3])!=legacy_text(row[0],row[1],row[2],row[3]): equal=false;break
	check(equal,"actual font sizing/centering exact across all labels and dynamic variations")
	check(h.hud_text_cache.size()<=h.HUD_TEXT_CACHE_LIMIT,"bounded text layout cache")
	var resized_equal:=true
	for width in [44.0,43.999999,75.25,112.25]:
		for bold in [false,true]:
			if h.hud_text_metrics("ÇIKIŞ • ŞUT İSABETİ",19,bold,width)!=legacy_text("ÇIKIŞ • ŞUT İSABETİ",19,bold,width): resized_equal=false
	check(resized_equal,"exact width and font weight keys prevent resize/label contamination")
	var points:Array[Vector3]=[]
	for p in m.players: points.append(p.position)
	points.append(m.ball.position)
	points.append(m.user.position)
	points.append(Vector3(100,0,-100))
	var radar_equal:=true
	for point in points:
		if legacy_radar(h,point)!=h.radar_point_in_rect(point,h.radar_rect().grow(-8.0*h.hud_scale)): radar_equal=false
	check(radar_equal and points.size()==25,"all live players, ball and clamped out-of-bounds projection unchanged")
	var text_rounds:Array=[]
	var radar_rounds:Array=[]
	var text_exact:=true
	var radar_exact:=true
	var before:Array[int]=[]
	var after:Array[int]=[]
	var radar_before:Array[int]=[]
	var radar_after:Array[int]=[]
	# Alternate ordering and measure a cold layout cache each round after the
	# same warm font resources, to avoid pretending one machine time is a gate.
	for round_number in 3:
		h.hud_text_cache.clear()
		var old:Dictionary
		var next:Dictionary
		var old_radar:Dictionary
		var next_radar:Dictionary
		if round_number%2==0:
			old=text_bench(h,rows,false)
			next=text_bench(h,rows,true)
			old_radar=radar_bench(h,points,false)
			next_radar=radar_bench(h,points,true)
		else:
			next=text_bench(h,rows,true)
			old=text_bench(h,rows,false)
			next_radar=radar_bench(h,points,true)
			old_radar=radar_bench(h,points,false)
		text_exact=text_exact and old.checksum==next.checksum
		radar_exact=radar_exact and old_radar.checksum==next_radar.checksum
		before.append(old.us)
		after.append(next.us)
		radar_before.append(old_radar.us)
		radar_after.append(next_radar.us)
		text_rounds.append({"legacy":old,"optimized":next})
		radar_rounds.append({"legacy":old_radar,"optimized":next_radar})
	check(text_exact,"all text benchmark results exact")
	check(radar_exact,"all radar benchmark results exact")
	before.sort()
	after.sort()
	radar_before.sort()
	radar_after.sort()
	print("HUD_PERF ",JSON.stringify({"checks":checks,"passed":checks-failures,"text_measurements_per_round":rows.size(),"radar_projections_per_round":1000*points.size(),"legacy_median_us":before[1],"optimized_median_us":after[1],"legacy_radar_median_us":radar_before[1],"optimized_radar_median_us":radar_after[1],"text_rounds":text_rounds,"radar_rounds":radar_rounds,"physical_phone":false,"warning":"host CPU-only helper timings, not Vulkan or POCO FPS"}))
	m.queue_free()
	await process_frame
	quit(failures)
