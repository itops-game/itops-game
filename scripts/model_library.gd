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
	"hdd": "SSD_1",
	"hdd_sled": "SSD_1",
}

static func make(kind: String) -> Node3D:
	if not R2_PARTS.has(kind):
		return null
	if not ResourceLoader.exists(R2_PATH):
		return null
	var scene := load(R2_PATH) as PackedScene
	if scene == null:
		return null
	var inst := scene.instantiate() as Node3D
	if inst == null:
		return null
	var template := inst.find_child(str(R2_PARTS[kind]), true, false) as Node3D
	if template == null:
		inst.free()
		return null
	var part := template.duplicate() as Node3D
	inst.free()
	if part == null:
		return null
	part.name = kind
	part.position = Vector3.ZERO
	part.rotation = Vector3.ZERO
	part.scale = Vector3(1.0, R2_SCALE_Y, 1.0)
	if kind == "server_lid":
		# zawias z tylu obudowy, dolna krawedz pokrywy na gornej krawedzi serwera
		part.position = Vector3(0.0, 0.0009, 0.314)
	return part
