extends RefCounted

const ServerUnitScript := preload("res://scripts/server_unit.gd")
const Hardware := preload("res://scripts/hardware.gd")
const PcUnit := preload("res://scripts/pc_unit.gd")

const AccessPoint := preload("res://scripts/access_point.gd")
const Network := preload("res://scripts/network_model.gd")

static func make(type: String, mounted := false) -> Node3D:
	if type in Hardware.Kit.ITEMS:
		return Hardware.Kit.model(type)
	if type in Hardware.PC.CASES:
		var pc := PcUnit.new()
		pc.build(type)
		return pc
	if type in Hardware.ACCESS_POINTS:
		return AccessPoint.make(type)
	if type in Hardware.CASES:
		var su: Node3D = ServerUnitScript.new()
		su.build(type)
		return su
	return Network.new().build(type, mounted)

static func make_component(type: String) -> Node3D:
	return ServerUnitScript.make_component_visual(type)
