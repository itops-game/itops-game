extends "res://tests/duct_test.gd"
const Joint := preload("res://scripts/duct_joint.gd")

func place_piece(point,normal,cm,vertical=false):
	var tools = field.cabling
	var wall = aim(point+normal*0.55,point-normal*0.1)
	check(wall and wall.get_meta("surface","")=="wall","Missing wall "+str(point))
	if not wall or wall.get_meta("surface","")!="wall": return null
	game.held_device = "duct40"
	tools.vertical = vertical
	field.context(wall,true)
	for ch in str(cm): key(KEY_0+int(ch))
	var plan = tools.preview
	check(plan.allowed and plan.cm==cm,"Cut preview "+str(point)+" "+str(game.hud_msg.text))
	if not plan.allowed:
		key(KEY_ESCAPE)
		return null
	key(KEY_ENTER)
	var part = game.get_children().filter(func(n):return n.get_script()==tools.Fixture and n.stage==0 and not n.is_queued_for_deletion()).back()
	check(is_equal_approx(part.span,cm*0.01),"Cut fixture length")
	part.stage = 3
	part.finish()
	await physics_frame
	return part

func run():
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	player = game.player
	field = game.field
	player.input_locked = true
	await physics_frame
	await physics_frame
	var tools = field.cabling
	var pack = field.pack
	game.has_screwdriver = true
	player.input_locked = false
	game.held_device = "patch6a"
	game.held_media = {"length_cm":156,"cut_end":1}
	key(KEY_X)
	check(pack.slots[0].id=="patch6a" and game.held_device=="","Stow with X")
	game.held_device = "anchors"
	key(KEY_I)
	check(pack.visible and player.input_locked,"Backpack captures input")
	key(KEY_ENTER)
	check(game.held_media.length_cm==156 and game.held_media.cut_end==1 and pack.slots[0].id=="anchors","Swap preserves cable")
	key(KEY_ESCAPE)
	check(not player.input_locked and not pack.visible,"Resume walk")
	key(KEY_2)
	key(KEY_1)
	check(game.held_device=="anchors","Quick slot")
	key(KEY_X)
	game.held_device = "pdu_eu"
	key(KEY_X)
	check(pack.slots[2].id=="pdu_eu","Stow rack power strip")
	key(KEY_3)
	game.held_device = "server"
	key(KEY_X)
	check(game.held_device=="server","Can't stash chassis")
	game.held_device = ""
	player.input_locked = true
	var wall = aim(Vector3(7,1.96,1.1),Vector3(7,1.96,2.4))
	game.held_device = "duct40"
	field.context(wall,true)
	key(KEY_5)
	check(not tools.preview.allowed,"Reject too-short cuts")
	key(KEY_5)
	key(KEY_ESCAPE)
	check(game.held_media=={} and pack.slots[2]==null,"Preview cancellation keeps full stock")
	var main = await place_piece(Vector3(7,1.96,2.325),Vector3.FORWARD,85)
	check(pack.slots[2].data.duct_cm==15,"Stash offcut")
	var branch = await place_piece(Vector3(7,1.53,2.325),Vector3.FORWARD,80,true)
	if not branch or not main:
		await game.shutdown(1)
		return
	check(tools.fittings.size()==1 and tools.fittings[0].get_meta("kind")==Joint.TEE,"Automatic tee")
	check(main.walls.size()==3,"Tee opening in side wall")
	var left = await add_socket(main,-0.27)
	var right = await add_socket(main,0.27)
	var source = await add_socket(branch,-0.2)
	game.held_device = "reel6a"
	for i in 2:
		var message = tools.choose(Ports.ports_for(source,true)[i],false)
		check(message=="","Select source")
		check(tools.choose(Ports.ports_for([left,right][i],true)[0],false)=="","Independent run through tee")
	check(main.runs.size()==2 and branch.runs.size()==2,"Two separate cables in common channel")
	while tools.runs.any(func(w): return w.laying): await process_frame
	game.held_device = ""
	main.interact(player)
	branch.interact(player)
	var inner_a = await place_piece(Vector3(-3.81,1.95,2.475),Vector3.BACK,60)
	var inner_b = await place_piece(Vector3(-3.475,1.96,2.81),Vector3.LEFT,60)
	var outer_a = await place_piece(Vector3(-3.71,1.95,2.325),Vector3.FORWARD,60)
	var outer_b = await place_piece(Vector3(-3.325,1.95,2.71),Vector3.RIGHT,60)
	for pair in [[inner_a,inner_b,Joint.INNER],[outer_a,outer_b,Joint.OUTER]]:
		var a = pair[0]
		var b = pair[1]
		if not a or not b: continue
		var joint = Joint.between(a,b)
		check(joint.get("kind")==pair[2],"Corner style "+pair[2])
		var path = tools.Path.join_parts(tools,a,b)
		check(path.size()==3 and tools.Path.join_parts(tools,b,a).size()==3,"Bend around solid wall both directions")
		if path.size()==3:
			check(tools.reachable(path[0],path[1]) and tools.reachable(path[1],path[2]),"Clear bend")
		# Route the cable around the corner, then recover the duct.
		var jack_a = await add_socket(a,0)
		var jack_b = await add_socket(b,0)
		game.held_device = "reel6a"
		check(tools.choose(Ports.ports_for(jack_a,true)[0],false)=="","Corner source")
		check(tools.choose(Ports.ports_for(jack_b,true)[0],false)=="","Corner destination")
		if a.runs:
			var wire = a.runs[0]
			check(wire.sections==[a,b],"Cable uses the correct two arms")
			while wire.laying: await process_frame
			tools.detach(wire)
		game.held_device = ""
		jack_a.remove_item()
		game.held_device = ""
		jack_b.remove_item()
		game.held_device = ""
		game._update_held()
		a.interact(player)
		b.interact(player)
	check(tools.fittings.size()==3,"Tee and two elbows")
	if outer_b:
		outer_b.remove_item(player)
		check(game.held_media.get("duct_cm")==60 and tools.fittings.size()==2,"Recover exact length and remove fitting")
		pack.exchange(2)
		check(game.held_media.get("duct_cm")==15,"Offcut in hand")
		tools.vertical = false
		wall = aim(Vector3(6,1.96,1.1),Vector3(6,1.96,2.4))
		field.context(wall,true)
		key(KEY_2)
		key(KEY_0)
		check(not tools.preview.allowed and tools.preview.stock==15,"An offcut cannot grow")
		key(KEY_ESCAPE)
		while pack.store("anchors",{}): pass
		game.held_media = {}
		field.context(wall,true)
		key(KEY_6)
		key(KEY_5)
		key(KEY_ENTER)
		check(tools.preview and not tools.preview.allowed and game.held_device=="duct40","Full backpack protects offcut")
		key(KEY_ESCAPE)
	game.held_device = "patch_home"
	game._start_mount_mode(game._racks[0])
	check(game.mount_step==-3 and game.mount_kind=="ears","K8 uses rack ears")
	if game.mount_active:
		game._mount_advance()
		game._mount_advance()
		check(game.mount_visual.has_node("LeftEar/Extension") and game.mount_visual.has_node("RightEar/Extension"),"Both long flanges fitted")
		game._cancel_mount()
	print("Fittings failures = ",failures)
	await game.shutdown(1 if failures else 0)
