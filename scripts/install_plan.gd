extends RefCounted
## Changes are staged in the USB installer until the final copy completes.
const Hardware := preload("res://scripts/hardware.gd")
const MIN_SYSTEM := 32
const MAX_PARTS := 4
var page := ""
var capacity := 0
var sizes := []
var system := 0
var selected := 0
var fs := ""
var password := ""
var repeat := ""

static func capacity_gb(part: String) -> int:
	var value: String = Hardware.part(part).get("capacity","0 GB")
	var amount := value.get_slice(" ",0).to_float()
	return roundi(amount*(1000 if value.ends_with("TB") else 1))

func reset(part: String,unix: bool) -> void:
	capacity = capacity_gb(part)
	fs = "ext4" if unix else "NTFS"
	sizes = []
	system = 0
	page = ""

func free_gb() -> int:
	var available := capacity-1 # reserve one GB for EFI
	for n in sizes:
		available -= n
	return available

func summary() -> String:
	if not sizes:
		return "Automatycznie  •  %d GB" % (capacity-1)
	return "System P%d  •  %d GB  •  %s" % [system+1,sizes[system],fs]

func ready() -> bool:
	return password.length()>=4 and password==repeat

func rows(app) -> void:
	match page:
		"password":
			app.heading = "Hasło administratora   /   "+app.installer.admin
			for field in ["password","repeat"]:
				var active: bool = app.editing==field
				var text: String = app.buffer if active else get(field)
				var masked := "•".repeat(mini(22,text.length()))
				app._add("Hasło" if field=="password" else "Powtórz hasło",masked+"▏" if active else masked if text else "Wpisz…",field)
			app._add("Zatwierdź hasło","Gotowe","password_ok")
			app._add("Wróć i wyczyść hasło","Wstecz","password_clear")
		"parts":
			app.heading = "Partycje GPT   /   %d GB   •   %s" % [capacity,fs]
			app.status = "Wolne   %d GB" % free_gb()
			for i in sizes.size():
				app._add("P%d   •   %s   /   %s" % [i+1,"System" if i==system else "Dane",fs],"%d GB    ›" % sizes[i],"partition")
			if sizes.size()<MAX_PARTS and free_gb()>0:
				app._add("+   Utwórz partycję",app.buffer+"▏ GB" if app.editing=="size" else "%d GB dostępne" % free_gb(),"new_part")
			app._add("Zastosuj układ" if sizes else "Użyj całego dysku","Gotowe","parts_ok")
		"edit":
			app.heading = "Partycja P%d   /   %d GB" % [selected+1,sizes[selected]]
			app._add("Zainstaluj tutaj system","Wybierz","system_part")
			app._add("Zwolnij miejsce w projekcie","Usuń partycję","delete_part")
			app._add("Wróć do listy","Wstecz","parts")

func activate(app,action: String) -> void:
	match action:
		"parts": page = "parts"
		"partition":
			page = "edit"
			selected = app.row
		"new_part":
			app.editing = "size"
			app.buffer = str(free_gb())
			app.replace = true
			return
		"system_part":
			if sizes[selected]<MIN_SYSTEM:
				app.message = "Partycja systemowa wymaga co najmniej 32 GB."
				return
			system = selected
			page = "parts"
		"delete_part":
			sizes.remove_at(selected)
			if selected==system:
				system = 0
			elif selected<system:
				system -= 1
			page = "parts"
		"parts_ok":
			if sizes and sizes[system]<MIN_SYSTEM:
				app.message = "Wybierz partycję systemową o rozmiarze co najmniej 32 GB."
				return
			page = ""
		"password_set":
			page = "password"
			app.editing = "password"
			app.buffer = ""
			app.replace = true
		"password","repeat":
			app.editing = action
			app.buffer = get(action)
			app.replace = true
			return
		"password_ok":
			if not ready():
				app.message = "Użyj co najmniej 4 znaków." if password.length()<4 else "Hasła nie są identyczne."
				return
			page = ""
		"password_clear":
			password = ""
			repeat = ""
			page = ""
	app.row = 0

func save(app) -> void:
	if app.editing=="size":
		var n: int = app.buffer.to_int()
		if str(n)!=app.buffer or n<1 or n>free_gb():
			app.message = "Podaj liczbę całkowitą od 1 do %d GB." % free_gb()
			return
		sizes.append(n)
	elif app.editing=="password":
		if app.buffer.length()<4:
			app.message = "Hasło musi mieć co najmniej 4 znaki."
			return
		password = app.buffer
		repeat = ""
		app.editing = "repeat"
		app.row = 1
		app.buffer = ""
		app.message = ""
		return
	else:
		repeat = app.buffer
		if not ready():
			app.message = "Hasła nie są identyczne. Wpisz ponownie."
			app.replace = true
			return
		app.row = 2
	app.buffer = ""
	app.editing = ""
	app.message = ""

func commit(disk: Dictionary) -> void:
	var accounts := preload("res://scripts/os_accounts.gd")
	accounts.set_password(accounts.current(disk),password)
	password = ""
	repeat = ""
	var layout := sizes if sizes else [capacity-1]
	disk.partition = system+1
	disk.gb = layout[system]
	disk.fs = fs
	disk.free_gb = free_gb() if sizes else 0
	disk.efi_gb = 1
	disk.volumes = []
	for i in layout.size():
		if i!=system:
			var root := preload("res://scripts/virtual_files.gd").folder("Dane P%d" % (i+1))
			preload("res://scripts/file_rights.gd").owner(root,accounts.current(disk))
			disk.volumes.append({"partition":i+1,"gb":layout[i],"fs":fs,"root":root})
