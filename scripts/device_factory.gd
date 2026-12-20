extends RefCounted

const ServerUnitScript := preload("res://scripts/server_unit.gd")
const Hardware := preload("res://scripts/hardware.gd")
const COMPONENT_TYPES := Hardware.PARTS

const Network := preload("res://scripts/network_model.gd")

static func make(type: String, mounted := false) -> Node3D:
	if type in Hardware.CASES:
		var su: Node3D = ServerUnitScript.new()
		su.build(type)
		return su
	return Network.new().build(type, mounted)

static func make_component(type: String) -> Node3D:
	return ServerUnitScript.make_component_visual(type)
