extends "res://tests/installation_test.gd"
const Wire := preload("res://scripts/wire_map.gd")
const Rack := preload("res://scripts/rack.gd")
const Post := preload("res://scripts/post_codes.gd")

func run():
	var good := Wire.STRAIGHT
	for i in 8:
		var broken := good.duplicate()
		broken[i] = -1
		var expected := 0 if i in [0,1,2,5] else 100
		check(Wire.test([good,broken]).speed==expected,"Single open %d" % (i+1))
		check(Wire.test([broken,good],1).speed==expected,"Reverse measurement")
	check(Wire.test([good,Wire.CROSS]).speed>=1000,"Auto MDI-X")
	var split := [0,2,1,3,4,5,6,7]
	check(Wire.test([split,split]).speed==0 and Wire.test([split,split]).note.contains("Rozdzielona"),"Split pairs despite continuity")
	var rack := Rack.new()
	root.add_child(rack)
	var first := 3
	for id in ["pc_r4","pc_r5"]:
		var size := Ports.Hardware.units(id)
		var pc := rack.install_device(id,first)
		check(pc and pc.get_node_or_null("SlideRails") and rack.slots.count(pc)==size,"Rack PC rail fit")
		check(not rack.fits(id,first+1) and not rack.fits(id,rack.units-size+1),"No collisions or overflow")
		check(pc.position.y-0.03+pc.height<=rack.slot_base+(first+size)*rack.SLOT_H,"Fits envelope")
		check(Post.check(pc)==Post.Result.OK and pc.spec.line=="ATX","Standard workstation parts")
		check(jack(pc,"POWER").pos==pc.PC_BUTTON and jack(pc,"RJ45") and jack(pc,"C14") and jack(pc,"HDMI OUT"),"PC I/O")
		check(rack.toggle_slide(pc)=="out","Sliding chassis")
		await create_timer(0.55).timeout
		check(rack.toggle_slide(pc)=="in","Slide back")
		await create_timer(0.55).timeout
		first += size
	rack.queue_free()
	await process_frame
	print("Rack workstation and wire map failures = ",failures)
	quit(failures)
