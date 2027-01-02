extends RefCounted
const Joint := preload("res://scripts/duct_joint.gd")
## Physical paths are made of open raceways and paired wall sleeves.
## Every run reserves the lowest free lane until it is removed.
static func lane(part: Node3D) -> int:
	var taken := []
	for wire in part.runs:
		taken.append(wire.lanes.get(part.get_instance_id(),-1))
	for i in part.capacity:
		if i not in taken: return i
	return -1

static func available(part: Node3D) -> bool:
	return is_instance_valid(part) and not part.is_queued_for_deletion() and part.is_open() and lane(part)>=0

static func line(part: Node3D) -> Array:
	if part.peer:
		var mouth := part.to_global(Vector3(0,0,0.009))
		return [mouth,mouth]
	var low: float = -part.duct_width()*0.5+0.006+lane(part)*0.007
	var inset := minf(0.010,part.depth-0.004)
	return [part.to_global(Vector3(-part.span/2,low,inset)),part.to_global(Vector3(part.span/2,low,inset))]

static func closest(part: Node3D,point: Vector3) -> Vector3:
	var path := line(part)
	return path[0] if part.peer else Geometry3D.get_closest_point_to_segment(point,path[0],path[1])

static func join_parts(tools: Node,left: Node3D,right: Node3D) -> Array:
	if left.peer: left = left.peer
	if right==left or (left.peer and right.peer): return []
	var a := line(left)
	var b := line(right)
	var p: Vector3
	var q: Vector3
	if left.peer or right.peer:
		p = closest(left,b[0])
		q = closest(right,p)
	else:
		var pair := Geometry3D.get_closest_points_between_segments(a[0],a[1],b[0],b[1])
		p = pair[0]
		q = pair[1]
	if not left.peer and not right.peer:
		if absf(left.global_basis.z.dot(right.global_basis.z))<0.01:
			var corner := Joint.corner(left,right)
			if not corner: return []
			return Joint.bend(tools,corner,p,q)
		# Test actual duct edges, independent of lane height. The narrowest
		# pieces have a slightly wider 52 mm collision / mounting template.
		for part in [left,right]:
			var other: Node3D = right if part==left else left
			var axis: Vector3 = part.global_basis.x
			var overlap: float = part.span*0.5+absf(axis.dot(other.global_basis.x))*other.span*0.5
			overlap += absf(axis.dot(other.global_basis.y))*maxf(0.052,other.duct_width())*0.5
			overlap += absf(axis.dot(other.global_basis.z))*other.depth
			if absf(axis.dot(part.global_position-other.global_position))>overlap+0.006: return []
		if absf(left.global_basis.x.dot(right.global_basis.x))>0.9:
			var offset := left.to_local(right.global_position)
			if absf(offset.y)>(left.duct_width()+right.duct_width())*0.5 or absf(offset.z)>0.012: return []
	if not tools.reachable(p,q,0.065 if left.peer or right.peer else 0.14): return []
	return [p,q]

static func tail(tools: Node,port: Dictionary,part: Node3D) -> Array:
	var socket: bool = port.unit.get("device_type")=="lan_socket"
	if socket and port.unit.trunk and port.unit.trunk!=part: return []
	if socket and part.peer: return []
	var tip: Vector3 = tools.endpoint(port)
	var inside := closest(part,tip)
	# Only short service tails at the termination hardware may be exposed.
	if not tools.reachable(tip,inside,0.15 if socket else 0.70): return []
	return [tip,inside]

static func append_points(points: Array,more: Array) -> Array:
	var result := points.duplicate()
	for point in more:
		if not result or point.distance_to(result[-1])>0.0001: result.append(point)
	return result

static func state(parts: Array,points: Array) -> Dictionary:
	var last: Node3D = parts[-1]
	if last.peer: points = append_points(points,line(last.peer))
	return state_without_sleeve(parts,points)

static func state_without_sleeve(parts: Array,points: Array) -> Dictionary:
	var length := 0.0
	for i in range(1,points.size()): length += points[i-1].distance_to(points[i])
	return {"parts":parts,"points":points,"length":length}

# Dijkstra over entry points. Project the first/last jack onto the duct
# so two mid-span sockets do not send a cable to both ends of a channel.
static func solve(tools: Node,end: Dictionary) -> Dictionary:
	var candidates := []
	var queue := []
	var best := {}
	var answer := {}
	for part in tools.get_tree().get_nodes_in_group("raceways"):
		if not available(part): continue
		candidates.append(part)
		if tools.sections and tools.sections[0]!=part: continue
		var initial := tail(tools,tools.start,part)
		if initial: queue.append(state([part],initial))
	while queue:
		queue.sort_custom(func(a,b):return a.length>b.length)
		var walk: Dictionary = queue.pop_back()
		var parts: Array = walk.parts
		var current: Node3D = parts[-1]
		var key := [current,walk.points[-1]]
		if best.get(key,INF)<=walk.length or answer.get("length",INF)<=walk.length: continue
		best[key] = walk.length
		var fixed: bool = parts.size()<tools.sections.size()
		if not fixed and parts.any(func(p):return not p.peer):
			var finish := tail(tools,end,current.peer if current.peer else current)
			if finish:
				finish.reverse()
				var complete := state_without_sleeve(parts,append_points(walk.points,finish))
				if complete.length<answer.get("length",INF): answer = complete
		for other in candidates:
			if fixed and other!=tools.sections[parts.size()]: continue
			if other in parts or other.peer in parts: continue
			var join := join_parts(tools,current,other)
			if join: queue.append(state(parts+[other],append_points(walk.points,join)))
	return answer
