extends RefCounted
## Laduje czesci serwera ITOPS R2 bezposrednio z oryginalnego GLB (zachowuje
## hierarchie, kolory wierzcholkow COLOR_0 i teksture). Kazdy element jest
## wyciagany z modelu, ustawiany w lokalnym origin i skalowany w osi Y tak,
## aby serwer 2U zmiescil sie w slocie gry (0.06 m wysokosci).
## Gdy plik nie istnieje, zwraca null i gra korzysta z wariantu proceduralnego.

const R2_PATH := "res://assets/models/ITOPS-R2.glb"
const R2_SCALE_Y := 0.06 / 0.0875

const R2_PARTS := {
	"server_body": "Chassis",
	"server_lid": "Cover",
	"motherboard": "Mainboard",
	"cpu": "CPU_1",
	"cooler": "Cooler_1",
	"ram": "DIMM_1",
	"fan": "Fan_1",
	"psu": "PSU_1",
	"ssd": "SSD_1",
	"hdd": "HDD_1",
	"hdd_sled": "Tray_1",
	"nic": "NIC",
	"gpu": "GPU",
	"nvme": "NVMe",
	"nvme_card": "NVMeCard",
	"psu1": "PSU_2",
	"motherboard_dual": "Mainboard",
}

const ORVEXA := {
	"motherboard_amd": "Mainboard",
	"cpu_amd": "CPU",
	"cooler_amd": "Cooler",
}

const OX_PATH := "res://assets/models/Orvexa.glb"
static var _scenes: Dictionary = {}

static func make(kind: String) -> Node3D:
	var is_ox := ORVEXA.has(kind)
	var parts := ORVEXA if is_ox else R2_PARTS
	if not parts.has(kind):
		return null
	var path := OX_PATH if is_ox else R2_PATH
	if kind == "nvme_card":
		path = "res://assets/models/NVMeCard.glb"
	if not _scenes.has(path):
		if not ResourceLoader.exists(path):
			return null
		_scenes[path] = load(path)
	var scene := _scenes[path] as PackedScene
	if scene == null:
		return null
	var inst := scene.instantiate() as Node3D
	var part := inst.find_child(parts[kind], true, false) as MeshInstance3D
	if part != null:
		part.get_parent().remove_child(part)
	inst.free()
	if part == null:
		return null
	# The GLB stores PCB and metal colours in COLOR_0, including the first surface.
	for i in part.mesh.get_surface_count():
		var mat := part.get_active_material(i) as StandardMaterial3D
		if mat and (part.mesh.surface_get_format(i) & Mesh.ARRAY_FORMAT_COLOR):
			mat.vertex_color_use_as_albedo = true
	part.name = kind
	part.position = Vector3.ZERO
	part.rotation = Vector3.ZERO
	part.scale = Vector3(1.0, R2_SCALE_Y, 1.0)
	if kind == "server_lid":
		# zawias z tylu obudowy, dolna krawedz pokrywy na gornej krawedzi serwera
		part.position = Vector3(0.0, 0.0864 * R2_SCALE_Y - 0.06, 0.3195)
	return part
