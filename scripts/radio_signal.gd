extends RefCounted
## Indoor log-distance model. Positions are in metres, losses in dB.
const FLOOR_DBM := -84
const ROAM_MARGIN := 3
const OFFICE := Vector3(0,3.1,0)

static func measure(host: Node3D,source: Node3D,reference: int) -> int:
	if not host.is_inside_tree(): return FLOOR_DBM-1
	var receiver := host.global_position
	var emitter := source.global_position if source else OFFICE
	# Route traversal, DHCP and the desktop often sample the same path many
	# times per frame. Keep geometry only, never cache credentials or power.
	var cache: Dictionary = host.get_meta("radio_paths",{})
	var frame := Engine.get_process_frames()
	if cache.get("frame")!=frame or cache.get("receiver")!=receiver:
		cache = {"frame":frame,"receiver":receiver}
		host.set_meta("radio_paths",cache)
	if not cache.has(emitter):
		var distance := maxf(1.0,receiver.distance_to(emitter))
		var loss := roundi(32.0*log(distance)/log(10.0))
		for shape in host.get_tree().get_nodes_in_group("radio_obstacles"):
			var size: Vector3 = shape.shape.size
			var box := AABB(-size*0.5,size)
			if box.intersects_segment(shape.to_local(receiver),shape.to_local(emitter))!=null:
				loss += int(shape.get_meta("loss_db"))
		cache[emitter] = loss
	return reference-cache[emitter]

static func bars(dbm: int) -> int:
	if dbm>=-55: return 4
	if dbm>=-65: return 3
	if dbm>=-75: return 2
	return 1 if dbm>=FLOOR_DBM else 0

static func rate(dbm: int,peak: int) -> int:
	if dbm<FLOOR_DBM: return 0
	if dbm>=-55: return peak
	# Fall back to lower link rates as less signal reaches the receiver.
	var quality := inverse_lerp(float(FLOOR_DBM),-55.0,float(dbm))
	return maxi(6,roundi(peak*lerpf(0.01,1.0,quality*quality)))
