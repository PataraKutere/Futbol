extends SceneTree
const Ball=preload("res://scripts/football.gd")
func _initialize()->void:
	call_deferred("run")
func run()->void:
	var ball=Ball.new()
	root.add_child(ball)
	ball.freeze=true
	var cam:=Camera3D.new()
	root.add_child(cam)
	cam.current=true
	var checks:=0
	var passed:=0
	var mesh:SphereMesh=ball.shell.get_child(0).mesh
	var collider:SphereShape3D=ball.get_child(0).shape
	checks+=1
	passed+=int(is_equal_approx(mesh.radius,Ball.RADIUS) and is_equal_approx(collider.radius,Ball.RADIUS))
	for distance in [3.0,20.0,40.0,68.0]:
		cam.position=Vector3(0,3.0,distance)
		await process_frame
		checks+=1
		passed+=int(ball.shell.scale.is_equal_approx(Vector3.ONE))
	ball.queue_free()
	cam.queue_free()
	await process_frame
	print("BALL_VISUAL_SIZE ",passed,"/",checks)
	quit(0 if passed==checks else 1)
