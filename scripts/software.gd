extends RefCounted
## Packages in the simulated software catalog. The package ID survives renaming.
const PRODUCTS := {
	"puls":{"name":"Puls USB","file":"Puls-USB-2.0","bytes":9400000,"formats":["exe","deb","run"]},
	"word":{"name":"Word","file":"Word-Setup-x64","bytes":124000000,"formats":["exe"]},
	"excel":{"name":"Excel","file":"Excel-Setup-x64","bytes":108000000,"formats":["exe"]},
	"onlyoffice":{"name":"ONLYOFFICE","file":"onlyoffice-desktopeditors-amd64","bytes":232000000,"formats":["deb","run"]}
}
const OFFICE := ["word","excel","onlyoffice"]
const SITE := "office.itops.com"

static func label(id: String) -> String:
	return "Puls USB 2.0" if id=="puls" else PRODUCTS[id].name

static func size_text(id: String) -> String:
	return String.num(PRODUCTS[id].bytes/1000000.0,1).trim_suffix(".0").replace(".",",")+" MB"

static func native(linux: bool) -> Array:
	return ["puls","onlyoffice"] if linux else ["puls","word","excel"]

static func installed(config: Dictionary) -> Array:
	if not config.has("packages"):
		config.packages = ["puls"] if config.get("puls",false) else []
	return config.packages

static func for_document(linux: bool,kind: String) -> String:
	return "onlyoffice" if linux else ("word" if kind=="docx" else "excel")
