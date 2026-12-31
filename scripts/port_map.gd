extends RefCounted
## Each cable has two complementary destinations. Positions are local metres.
const Hardware := preload("res://scripts/hardware.gd")
const ENDS := {
	"console_usb":["USB-A","CONSOLE RJ45","CONSOLE USB-C"],
	"patch5e":["RJ45","RJ45"], "patch6a":["RJ45","RJ45"], "patch7":["RJ45","RJ45"], "patch8":["RJ45","RJ45"],
	"vga":["VGA OUT","VGA IN"], "hdmi":["HDMI OUT","HDMI IN"], "usb_ab":["USB-A","USB-B"],
	"cord_heavy":["230 V","C20"], "cord_pc":["230 V","C14"], "cord_rack":["C13","C14"], "cord_ups":["C19","C20"], "cord_dc":["230 V","DC"]
}
const LENGTH := {"patch5e":1.0,"patch6a":2.0,"patch7":3.0,"patch8":1.0,"vga":1.8,"hdmi":2.0,"usb_ab":2.0}

static func length_cm(id: String,media: Dictionary) -> int:
	return media.get("length_cm",roundi(LENGTH.get(id,3.0)*100))

static func patch_label(id: String,media: Dictionary) -> String:
	var name: String = Hardware.Kit.ITEMS[id]
	if not media.has("length_cm"): return name
	var suffix := " · bez wtyku %d" % (media.cut_end+1) if media.has("cut_end") else ""
	return "%s · %s%s" % [name.get_slice(" · ",0),Hardware.Kit.distance_text(length_cm(id,media)),suffix]

static func _add(ports: Array, kind: String, pos: Vector3, normal := Vector3.FORWARD, channel := -1) -> void:
	ports.append({"kind":kind,"pos":pos,"normal":normal,"channel":channel})

static func ports_for(unit: Node3D,service := false) -> Array:
	var result := []
	if unit.has_meta("jacks"):
		result = unit.get_meta("jacks").duplicate(true)
		var kvm := unit.get_node_or_null("Chassis/Ports")
		if kvm:
			for i in kvm.count:
				for port in ["VGA","USB_B"]:
					var jack: Node3D = kvm.get_child(i).get_node(port)
					_add(result,"VGA IN" if port=="VGA" else "USB-B",unit.to_local(jack.global_position),Vector3.FORWARD,i)
	elif unit.has_method("set_loose_context"):
		_computer(unit,result)
	elif unit.is_in_group("desk_slots"):
		if unit.device_type=="monitor" and unit.device.visible:
			_add(result,"VGA IN",Vector3(-0.16,0.203,-0.04))
			_add(result,"HDMI IN",Vector3(-0.134,0.201,-0.04))
			_add(result,"C14",Vector3(0.15,0.2,-0.04))
	elif unit.get("device_type") in ["power_socket","lan_socket"] and (not unit.faceplate_off or service):
		for side in [-1,1]:
			_add(result,"RJ45" if unit.device_type=="lan_socket" else "230 V",Vector3(side*0.044,0.006,0.067),Vector3.BACK)
	elif unit.get("device_type") in Hardware.ACCESS_POINTS:
		var r: float = Hardware.ACCESS_POINTS[unit.device_type].diameter/2
		_add(result,"RJ45",Vector3(0,-r,0.036),Vector3.DOWN)
		if Hardware.has_console(unit.device_type):
			_add(result,"CONSOLE USB-C",Vector3(0,-0.051,0.058),Vector3.BACK)
	var counts := {}
	for i in result.size():
		var p: Dictionary = result[i]
		p.unit = unit
		p.channel = p.get("channel",-1)
		counts[p.kind] = counts.get(p.kind,0)+1
		if p.kind=="RJ45": p.interface_name = "eth"+str(counts[p.kind]-1)
		p.label = "%s  %02d" % [p.kind,p.channel+1 if p.channel>=0 else counts[p.kind]]
		if p.has("slot"):
			p.label = unit.target_label(p.slot)
		p.id = "%d/%d" % [unit.get_instance_id(),i]
	return result

static func _computer(unit: Node3D, ports: Array) -> void:
	var pc: bool = unit.case_id in Hardware.PC.CASES
	if unit._occupied("motherboard"):
		if pc:
			_add(ports,"VGA OUT",Vector3(-0.158,0.002,-0.2))
			_add(ports,"HDMI OUT",Vector3(-0.132,0,-0.2))
			_add(ports,"RJ45",Vector3(-0.068,0.001,-0.2))
			for i in 4:
				var slot := "usb%d" % i
				var pos: Vector3 = unit._slots[slot].pos
				if i<2:
					pos.z = -0.2
				_add(ports,"USB-A",pos,Vector3.FORWARD if i<2 else Vector3.BACK)
				ports[-1].slot = slot
				ports[-1].accessory = "keyboard" if i==0 and unit.station_keys and unit.station_keys.cable.visible else unit._slots[slot].comp
		else:
			var y: float = -0.03+0.025*unit.deck_scale
			_add(ports,"RJ45",Vector3(-0.108,y,-0.32))
			_add(ports,"VGA OUT",Vector3(-0.006,y,-0.323))
			_add(ports,"HDMI OUT",Vector3(0.091,y,-0.329))
			for i in 4:
				var slot := "usb%d" % i
				_add(ports,"USB-A",unit._slots[slot].pos)
				ports[-1].slot = slot
				ports[-1].accessory = unit._slots[slot].comp
	for id in unit._slots:
		if not unit._occupied(id):
			continue
		var slot: Dictionary = unit._slots[id]
		if id.begins_with("psu"):
			_add(ports,"C14",slot.pos+(Vector3(0,0.027,-0.077) if pc else Vector3(0.02,0,-0.109)))
			ports[-1].part_slot = id
		elif id in ["nic","pcie"] and Hardware.kind(slot.comp)=="nic":
			for jack in slot.visual.find_children("RJ45*","Node3D",true,false):
				_add(ports,"RJ45",unit.to_local(jack.global_position))
				ports[-1].expansion = true
				ports[-1].part_slot = id
			for jack in slot.visual.find_children("SFP*","Node3D",true,false):
				_add(ports,Hardware.part(slot.comp).connector,unit.to_local(jack.global_position))

	_add(ports,"POWER",unit.PC_BUTTON if pc else unit.POWER_BUTTON,Vector3.BACK)

static func world(port: Dictionary) -> Vector3:
	return port.unit.to_global(port.pos)

static func direction(port: Dictionary) -> Vector3:
	return (port.unit.global_basis * port.normal).normalized()

static func accepts(id: String, first: Dictionary, port: Dictionary) -> bool:
	if port.get("accessory","")!="":
		return false
	if Hardware.kind(id)=="usb":
		return first.is_empty() and port.has("slot") and port.unit._accepts(port.slot,id)
	if not ENDS.has(id) or port.kind not in ENDS[id]:
		return false
	if first.is_empty():
		return true
	if id=="console_usb":
		return first.unit!=port.unit and first.kind in ENDS[id] and (first.kind=="USB-A")!=(port.kind=="USB-A")
	var pair: Array = ENDS[id]
	return first.unit != port.unit and first.kind in pair and pair[1-pair.find(first.kind)] == port.kind
