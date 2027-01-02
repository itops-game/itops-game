extends RefCounted
## Fittings are clips supplied with the duct. The same geometry decides both
## the visible fitting and where the conductors can cross to the next piece.
const INNER := "Narożnik wewnętrzny"
const OUTER := "Narożnik zewnętrzny"
const TEE := "Trójnik"
const PVC := Color("dae2ea")
const EDGE := Color("9aafbf")
const CAP := Color("f5f8fb")

static func corner(a: Node3D,b: Node3D) -> Dictionary:
	var na := a.global_basis.z
	var nb := b.global_basis.z
	if absf(na.dot(nb))>0.01 or absf(a.global_basis.x.y)>0.01 or absf(b.global_basis.x.y)>0.01: return {}
	var delta := a.global_position-b.global_position
	if absf(delta.y)>0.006: return {}
	var da := delta.dot(nb)
	var db := -delta.dot(na)
	if da*db<=0: return {}
	var inside := da>0
	# Wall ends are staggered by up to half a partition thickness at outside corners.
	for pair in [[a,b,da],[b,a,db]]:
		var gap: float = absf(pair[2])-pair[0].span/2
		if gap < -0.003 or gap>(pair[1].depth+0.026 if inside else 0.095): return {}
	var seam := a.global_position-nb*da
	seam.y -= delta.y/2
	return {"kind":INNER if inside else OUTER,"seam":seam,"a":a,"b":b}

static func tee(main: Node3D,branch: Node3D) -> Dictionary:
	if main.global_basis.z.dot(branch.global_basis.z)<0.999 or absf(main.global_basis.x.dot(branch.global_basis.x))>0.01: return {}
	var local := main.to_local(branch.global_position)
	var clearance := maxf(main.duct_width(),0.052)/2
	if absf(local.z)>0.012 or absf(local.x)+branch.duct_width()/2>main.span/2+0.001: return {}
	if absf(absf(local.y)-branch.span/2-clearance)>0.006: return {}
	return {"kind":TEE,"a":main,"b":branch,"side":signf(local.y),"x":local.x}

static func between(a: Node3D,b: Node3D) -> Dictionary:
	if absf(a.global_basis.z.dot(b.global_basis.z))<0.01: return corner(a,b)
	var junction := tee(a,b)
	return junction if junction else tee(b,a)

static func bend(tools: Node,joint: Dictionary,p: Vector3,q: Vector3) -> Array:
	var a: Node3D = joint.a
	var b: Node3D = joint.b
	var turn: Vector3 = joint.seam+a.global_basis.z*a.to_local(p).z+b.global_basis.z*b.to_local(q).z
	turn.y = (p.y+q.y)/2
	if not tools.reachable(p,turn,0.16) or not tools.reachable(turn,q,0.16): return []
	return [p,turn,q]

static func panel(root: Node3D,part: Node3D,center: Vector3,size: Vector3,color: Color) -> void:
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.mesh.size = size
	mesh.material_override = StandardMaterial3D.new()
	mesh.material_override.albedo_color = color
	root.add_child(mesh)
	mesh.global_transform = Transform3D(part.global_basis,part.to_global(center))

static func sleeve(root: Node3D,part: Node3D,first: float,last: float,w: float,depth: float,closed: bool,open_side := 0.0) -> void:
	var x := (first+last)/2
	var length := absf(last-first)
	if length<0.001: return
	panel(root,part,Vector3(x,0,0.0025),Vector3(length,w,0.005),EDGE)
	for side in [-1,1]:
		if side==open_side: continue
		panel(root,part,Vector3(x,side*(w+0.002)/2,depth/2),Vector3(length,0.003,depth),PVC)
		panel(root,part,Vector3(x,side*(w+0.002)/2,depth),Vector3(length,0.004,0.002),EDGE)
	if closed: panel(root,part,Vector3(x,0,depth+0.002),Vector3(length,w+0.006,0.004),CAP)

static func build(root: Node3D,joint: Dictionary,preview := false) -> void:
	var a: Node3D = joint.a
	var b: Node3D = joint.b
	var closed: bool = preview or not (a.is_open() and b.is_open())
	var depth := maxf(a.depth,b.depth)+0.004
	root.set_meta("kind",joint.kind)
	if joint.kind==TEE:
		var x: float = joint.x
		var r: float = b.duct_width()/2+0.017
		sleeve(root,a,x-r,x+r,a.duct_width(),depth,closed,joint.side)
		var center := b.to_local(a.to_global(Vector3(x,0,0))).x
		var edge: float = signf(center)*b.span/2
		var tip: float = edge-signf(center)*0.022
		sleeve(root,b,tip,center-signf(center)*a.duct_width()/2,b.duct_width(),depth,closed)
		if closed:
			for side in [-1,1]:
				panel(root,a,Vector3(x+side*r,0,depth+0.003),Vector3(0.003,a.duct_width()+0.006,0.003),EDGE)
			panel(root,b,Vector3(tip,0,depth+0.003),Vector3(0.003,b.duct_width()+0.006,0.003),EDGE)
	else:
		var w := maxf(a.duct_width(),b.duct_width())
		for part in [a,b]:
			var seam: float = part.to_local(joint.seam).x
			var dir := signf(seam)
			var start: float = dir*(part.span/2-0.025)
			var end: float = seam+dir*(depth+0.004 if joint.kind==OUTER else -depth)
			# The inner elbow can overlap the last few cm of one arm.
			if joint.kind==INNER: start = dir*minf(absf(start),absf(end)-0.02)
			sleeve(root,part,start,end,w,depth,closed)
			if closed: panel(root,part,Vector3(start,0,depth+0.003),Vector3(0.003,w+0.006,0.003),EDGE)
