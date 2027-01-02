extends RefCounted
const Kit := preload("res://scripts/installation_kit.gd")

static func animate(parent: Node,point: Vector3,axes: Basis,anchor: bool) -> void:
	var mount := Node3D.new()
	parent.add_child(mount)
	mount.global_transform = Transform3D(axes,point)
	var tool := Node3D.new()
	mount.add_child(tool)
	var camera: Camera3D = mount.get_viewport().get_camera_3d()
	var tw := mount.create_tween()
	var original := camera.global_transform
	var fov := camera.fov
	var focus := point+axes.z*(0.01 if anchor else 0.11)
	var eye := Vector3(0.13,0.06,0.19) if anchor else Vector3(0.46,0.13,0.51)
	# Try the opposite shoulder near corners. Keep the existing position in tight spaces.
	var destination := original.origin
	for side in [1,-1]:
		var candidate: Vector3 = point+axes*Vector3(eye.x*side,eye.y,eye.z)
		var ray := PhysicsRayQueryParameters3D.create(focus,candidate,1)
		ray.exclude = [camera.get_parent().get_rid()]
		if mount.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			destination = candidate
			break
	var shot := Transform3D(Basis.IDENTITY,destination).looking_at(focus)
	tw.tween_property(camera,"global_transform",shot,0.22).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(camera,"fov",55.0,0.22)
	tool.hide()
	tw.tween_callback(tool.show)
	if anchor:
		Kit._disc(tool,0,0,0,3.8,30,Color("d3dadd"))
		Kit._disc(tool,0,16,0,6,3,Kit.ORANGE)
		for j in 6: Kit._disc(tool,0,j*4-12,0,4.6,1.8,Kit.SLATE)
		Kit._box(tool,0,-6,4,1,16,1,Kit.BLACK)
		tool.rotation.x = PI/2
		tool.position.z = 0.11
		tw.tween_property(tool,"position:z",0.018,0.22).set_trans(Tween.TRANS_SINE)
		for d in [0.006,-0.005,-0.015]:
			tw.tween_property(tool,"position:z",d,0.07)
			tw.tween_interval(0.045)
	else:
		var drill := Kit.model("drill")
		tool.add_child(drill)
		drill.rotation.y = -PI/2
		drill.position = Vector3(0,-0.066,0.20)
		var chuck := Node3D.new()
		drill.add_child(chuck)
		chuck.position.y = 0.066
		for node in drill.get_children():
			if node!=chuck and node.position.x < -0.060: node.reparent(chuck)
		tool.position.z = 0.145
		tw.tween_property(tool,"position:z",0.005,0.18)
		tw.tween_property(tool,"position:z",-0.043,0.47)
		tw.parallel().tween_property(chuck,"rotation:x",TAU*8.0,0.53)
		for i in 12:
			var chip := Kit._box(mount,0,0,3,2,2,2,Color("bfb2a2"))
			chip.scale = Vector3.ZERO
			tw.parallel().tween_property(chip,"scale",Vector3.ONE,0.03).set_delay(i*0.026)
			tw.parallel().tween_property(chip,"position",Vector3(sin(i*2.7)*0.026,-0.09,0.014+0.002*i),0.23).set_delay(i*0.026).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.parallel().tween_property(chip,"scale",Vector3.ZERO,0.05).set_delay(i*0.026+0.21)
		tw.tween_property(tool,"position:z",0.16,0.17)
	tw.tween_callback(tool.hide)
	tw.tween_property(camera,"global_transform",original,0.22).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(camera,"fov",fov,0.22)
	await tw.finished
	camera.global_transform = original
	mount.queue_free()
