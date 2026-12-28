extends RefCounted
## Packages in the simulated software catalog. The package ID survives renaming.
const PRODUCTS := {
	"puls":{"name":"Puls USB","file":"Puls-USB-2.0","bytes":9400000,"formats":["exe","deb","run"]},
	"word":{"name":"Word","file":"Word-Setup-x64","bytes":124000000,"formats":["exe"]},
	"excel":{"name":"Excel","file":"Excel-Setup-x64","bytes":108000000,"formats":["exe"]},
	"onlyoffice":{"name":"ONLYOFFICE","file":"onlyoffice-desktopeditors-amd64","bytes":232000000,"formats":["exe","deb","run"]}
}
const OFFICE := ["word","excel","onlyoffice"]
const SITE := "office.itops.com"

static func label(id: String) -> String:
	return "Puls USB 2.0" if id=="puls" else PRODUCTS[id].name

static func size_text(id: String) -> String:
	return String.num(PRODUCTS[id].bytes/1000000.0,1).trim_suffix(".0").replace(".",",")+" MB"

static func native(linux: bool) -> Array:
	return ["puls","onlyoffice"] if linux else ["puls","word","excel","onlyoffice"]

static func default_format(id: String,linux: bool) -> String:
	return "deb" if linux and "deb" in PRODUCTS[id].formats else "exe"

static func installed(config: Dictionary) -> Array:
	if not config.has("packages"):
		config.packages = ["puls"] if config.get("puls",false) else []
	return config.packages

static func for_document(linux: bool,kind: String) -> String:
	return "onlyoffice" if linux else ("word" if kind=="docx" else "excel")

# Simulated volume licenses belong to the OS, independently of the signed-in user.
const LICENSED := ["word","excel"]
const ALPHABET := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"

static func product_key(config: Dictionary,id: String) -> String:
	if id not in LICENSED:
		return ""
	if not config.has("licenses"):
		config.licenses = {}
	if not config.licenses.has(id):
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		var value := "WORD5" if id=="word" else "EXCEL"
		for group in 4:
			value += "-"
			for digit in 5:
				value += ALPHABET[rng.randi_range(0,ALPHABET.length()-1)]
		config.licenses[id] = {"key":value,"active":false}
	return config.licenses[id].key

static func activated(config: Dictionary,id: String) -> bool:
	return id not in LICENSED or config.get("licenses",{}).get(id,{}).get("active",false)

static func activate_product(config: Dictionary,id: String,value: String) -> bool:
	if id not in LICENSED or id not in installed(config):
		return false
	if value.to_upper().replace("-","").replace(" ","")!=product_key(config,id).replace("-",""):
		return false
	config.licenses[id].active = true
	return true
