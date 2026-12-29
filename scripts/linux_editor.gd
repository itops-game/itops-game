extends RefCounted
## Editor buffer, cursor and commands belong to a single simulated terminal.
const Config := preload("res://scripts/linux_config.gd")
const Files := Config.Files
var host: Node
var remote := ""
var mono := SystemFont.new()
var cwd := ""
var home := ""
var mode := ""
var filename := ""
var original := ""
var text := ""
var cursor := 0
var top := 0
var left := 0
var height := 13
var insert := false
var privileged := false
var prompt := ""
var entry := ""
var notice := ""
var cut := ""
var prefix := ""
var undo := []

func _init(machine: Node) -> void:
	mono.font_names = PackedStringArray(["DejaVu Sans Mono","Consolas","Menlo","monospace"])
	host = machine
	home = "/home/"+machine.startup.disk.config.admin
	cwd = home

func resolve(raw: String) -> String:
	var path := Config.path(raw,cwd,home)
	if path=="/srv/zespol" or path.begins_with("/srv/zespol/"): return home+"/Wspólne"+path.trim_prefix("/srv/zespol")
	return path

func personal(path: String,require_read := true) -> Dictionary:
	if remote: return {}
	if path!=home and not path.begins_with(home+"/"): return {}
	var file: Dictionary = host.startup.disk.root
	for part in path.trim_prefix(home).split("/",false):
		file = Files.named(file,part)
		if not file: return {}
	# Rights checks search (+x) on each parent and read on the target.
	if require_read and not Files.readable(Files.local_info(host,file)): return {}
	return file

func directory(path: String) -> Array:
	var entries := []
	var local := personal(path)
	if local.get("kind")=="folder":
		for item in local.items: entries.append(item.name+("/" if item.kind=="folder" else ""))
	var base := path.trim_suffix("/")+"/"
	for full in host.startup.disk.lunaris.files.keys()+Config.ALIASES.keys()+[home+"/"]:
		if full in Config.ALIASES and not host.startup.disk.lunaris.files.has(Config.ALIASES[full]): continue
		if full.begins_with(base):
			var tail: String = full.trim_prefix(base)
			if not tail: continue
			var child := tail.get_slice("/",0)+("/" if "/" in tail else "")
			if child not in entries: entries.append(child)
	entries.sort()
	return entries

func is_dir(path: String) -> bool:
	if path=="/etc/sysctl.d": return true
	return personal(path).get("kind")=="folder" or not directory(path).is_empty()

func read(path: String,root: bool) -> Dictionary:
	if is_dir(path): return {"error":"To jest katalog."}
	if not root and path.begins_with("/etc/wireguard/"): return {"error":"Brak odczytu. Użyj sudo."}
	var files: Dictionary = host.startup.disk.lunaris.files
	if path in files: return {"text":files[path]}
	var item := personal(path)
	if item:
		if item.kind!="text": return {"error":"Plik nie jest tekstem."}
		return {"text":item.text}
	if not is_dir(path.get_base_dir()) or not Files.valid_name(path.get_file()): return {"error":"Nieprawidłowa ścieżka."}
	return {}

func command(a: Array,root: bool) -> String:
	var raw: String = a[1] if a.size()>1 else ""
	var path := resolve(raw)
	match a[0]:
		"pwd": return cwd
		"cd":
			if not raw: path = home
			if not is_dir(path): return "Brak katalogu • "+path
			cwd = path
			return ""
		"ls":
			if raw.begins_with("-"): path = resolve(a[2] if a.size()>2 else "")
			if not is_dir(path): return "Brak katalogu • "+path
			return "\n".join(directory(path))
		"cat":
			var file := read(path,root)
			return file.get("text",file.get("error","Brak pliku.")).trim_suffix("\n")
	if mode: return "Edytor jest otwarty."
	var file := read(path,root) if raw else {}
	if file.has("error"): return file.error
	if file.get("text","").length()>Config.LIMIT: return "Plik przekracza 16 KiB."
	mode = "nano" if a[0]=="nano" else "vim"
	privileged = root
	filename = path if raw else ""
	text = file.get("text","")
	original = text
	cursor = 0
	left = 0
	top = 0
	undo.clear()
	insert = false
	prefix = ""
	prompt = ""
	notice = "Nowy plik" if not file else ""
	if remote: notice = "SSH • "+remote
	if raw and not root and not filename.begins_with(home+"/"): notice = "Tylko odczyt • do zapisu użyj sudo"
	return ""

func write(path: String) -> String:
	if not path: return "Brak nazwy pliku."
	if remote and not path.begins_with("/etc/") and not path.begins_with("/var/www/"): return "Wybierz plik serwera w /etc lub /var/www."
	var file := read(path,privileged)
	if file.has("error"): return file.error
	if path==filename and file.get("text","")!=original: return "Plik zmienił się na dysku. Zapisz kopię pod inną nazwą."
	if path.begins_with(home+"/"):
		var item := personal(path)
		if not item:
			item = Files.text_file(path.get_file())
			item.text = text
			var issue := Files.put(host,personal(path.get_base_dir()),item)
			if issue: return issue
		else:
			var info := Files.local_info(host,item)
			if not Files.writable(info): return "Odmowa zapisu."
			if info.media.has("gb") and text.to_utf8_buffer().size()>Files.available_bytes(info.media)+Files.byte_size(item): return "Brak miejsca na dysku."
			item.text = text
	else:
		if path=="/proc/sys/net/ipv4/ip_forward" and privileged:
			if text.strip_edges() not in ["0","1"]: return "Wpisz 0 lub 1."
			preload("res://scripts/linux_routing.gd").set_forward(host.startup.disk.lunaris,text.strip_edges()=="1")
			return ""
		if not privileged or not (path.begins_with("/etc/") or path.begins_with("/var/www/")): return "Odmowa zapisu. Użyj sudo."
		var files: Dictionary = host.startup.disk.lunaris.files
		if not files.has(path) and files.size()>=128: return "Brak miejsca."
		files[path] = text
	filename = path
	original = text
	if host.desktop and host.desktop.shell: host.desktop.shell.files_changed()
	return ""

func save(path: String,leave: bool) -> void:
	notice = write(path)
	if not notice:
		notice = "Zapisano • "+filename
		if leave: mode = ""

func dirty() -> bool:
	return text!=original

func start() -> int:
	return text.rfind("\n",cursor-1)+1 if cursor else 0

func end() -> int:
	var pos := text.find("\n",cursor)
	return pos if pos>=0 else text.length()

func vertical(delta: int) -> void:
	var col := cursor-start()
	for i in absi(delta):
		if delta<0 and start()>0: cursor = start()-1
		elif delta>0 and end()<text.length(): cursor = end()+1
		else: break
		cursor = mini(start()+col,end())

func replace(a: int,b: int,value: String) -> void:
	if text.length()+value.length()-b+a>Config.LIMIT:
		notice = "Limit 16 KiB."
		return
	undo.append([text,cursor])
	if undo.size()>80: undo.pop_front()
	text = text.left(a)+value+text.substr(b)
	cursor = a+value.length()

func revert() -> void:
	if undo:
		var old: Array = undo.pop_back()
		text = old[0]
		cursor = old[1]

func ask(kind: String,value := "") -> void:
	prompt = kind
	entry = value

func answer(e: InputEventKey,ch: String) -> void:
	if e.keycode==KEY_ESCAPE or e.ctrl_pressed and e.keycode==KEY_C:
		ask("")
		return
	if prompt=="exit":
		if e.keycode==KEY_N: mode = ""
		elif e.keycode in [KEY_Y,KEY_T]: ask("close",filename)
		return
	if e.keycode==KEY_BACKSPACE: entry = entry.left(-1)
	elif e.keycode in [KEY_ENTER,KEY_KP_ENTER]:
		var task := prompt
		prompt = ""
		if task=="find":
			var hit := text.findn(entry,cursor+1)
			if hit<0: hit = text.findn(entry)
			if hit<0: notice = "Nie znaleziono."
			else: cursor = hit
		elif task==":":
			var cmd := entry.strip_edges().get_slice(" ",0)
			match cmd:
				"q!": mode = ""
				"q":
					if dirty(): notice = "E37 • Niezapisane zmiany. Użyj :wq lub :q!"
					else: mode = ""
				"w","wq","x":
					var target := entry.substr(cmd.length()).strip_edges()
					save(resolve(target) if target else filename,cmd!="w")
				_: notice = "Użyj :w, :q, :wq lub :q!"
		else: save(resolve(entry) if entry else "",task=="close")
	elif ch: entry = (entry+ch).left(200)

func key(e: InputEventKey) -> void:
	var k := e.keycode
	var ch := String.chr(e.unicode) if e.unicode>=32 and e.unicode!=127 and not e.ctrl_pressed else ""
	notice = ""
	if prompt:
		answer(e,ch)
		return
	if k==KEY_ESCAPE:
		insert = false
		prefix = ""
		return
	if e.ctrl_pressed:
		if mode=="nano":
			match k:
				KEY_O: ask("write",filename)
				KEY_S: save(filename,false)
				KEY_X:
					if dirty(): ask("exit")
					else: mode = ""
				KEY_W: ask("find")
				KEY_K:
					var last := mini(end()+1,text.length())
					cut = text.substr(start(),last-start())
					replace(start(),last,"")
				KEY_U: replace(cursor,cursor,cut)
				KEY_Z: revert()
		elif k==KEY_BRACKETLEFT: insert = false
		return
	match k:
		KEY_LEFT: cursor = maxi(cursor-1,0)
		KEY_RIGHT: cursor = mini(cursor+1,text.length())
		KEY_UP: vertical(-1)
		KEY_DOWN: vertical(1)
		KEY_PAGEUP: vertical(-height)
		KEY_PAGEDOWN: vertical(height)
		KEY_HOME: cursor = start()
		KEY_END: cursor = end()
		_:
			if mode=="vim" and not insert:
				match prefix+ch:
					"i": insert = true
					"I": cursor = start(); insert = true
					"a": cursor = mini(cursor+1,end()); insert = true
					"A": cursor = end(); insert = true
					"o": replace(end(),end(),"\n"); insert = true
					"O": replace(start(),start(),"\n"); cursor = maxi(0,cursor-1); insert = true
					"h": cursor = maxi(start(),cursor-1)
					"l": cursor = mini(end(),cursor+1)
					"j": vertical(1)
					"k": vertical(-1)
					"0": cursor = start()
					"$": cursor = end()
					"gg": cursor = 0
					"G": cursor = text.length()
					"x": replace(cursor,mini(cursor+1,end()),"")
					"dd","yy":
						var last := mini(end()+1,text.length())
						cut = text.substr(start(),last-start())
						if ch=="d": replace(start(),last,"")
					"p": replace(end(),end(),"\n"+cut.trim_suffix("\n"))
					"u": revert()
					":": ask(":")
					"/": ask("find")
					"g","d","y":
						prefix = ch
						return
				prefix = ""
			elif k==KEY_BACKSPACE and cursor: replace(cursor-1,cursor,"")
			elif k==KEY_DELETE and cursor<text.length(): replace(cursor,cursor+1,"")
			elif k in [KEY_ENTER,KEY_KP_ENTER]: replace(cursor,cursor,"\n")
			elif k==KEY_TAB: replace(cursor,cursor,"    ")
			elif ch: replace(cursor,cursor,ch)

func draw(w: Control) -> void:
	var width: int = w.size.x
	var bottom: int = w.size.y-44
	var lines := text.split("\n")
	var row := text.left(cursor).count("\n")
	var col := cursor-start()
	height = maxi(4,int((bottom-119)/23.0))
	var cols := int((width-90)/11.0)
	top = clampi(top,maxi(0,row-height+1),row)
	left = clampi(left,maxi(0,col-cols+1),col)
	var nano := mode=="nano"
	var accent := Color("9ae6ce") if nano else Color("b1caff")
	var bg := Color("161728")
	var white := Color("eef2ff")
	w.box(Rect2(1,48,width-2,bottom-45),bg)
	w.box(Rect2(1,48,width-2,34),accent)
	w.label(17,71,"GNU nano" if nano else "VIM",17,bg,113,true)
	w.label(135,71,(remote+"  " if remote else "")+(filename if filename else "Nowy plik")+("  [+]" if dirty() else ""),17,bg,width-267,true)
	w.label(width-119,71,"%d, %d" % [row+1,col+1],16,bg,99,true,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in mini(height,lines.size()-top):
		var idx := top+i
		var y := 103+23*i
		if row==idx:
			w.box(Rect2(1,y-17,width-2,23),Color("292c43"))
			w.box(Rect2(65+(col-left)*11,y-16,2 if nano or insert else 11,21),accent)
		w.label(6,y,str(idx+1),15,accent if idx==row else Color("818ca9"),42,false,HORIZONTAL_ALIGNMENT_RIGHT)
		var color := Color("8ba69f") if lines[idx].strip_edges().begins_with("#") else white
		var visible := lines[idx].substr(left,cols)
		for j in visible.length():
			w.draw_string(mono,Vector2(65+j*11,y),visible[j],HORIZONTAL_ALIGNMENT_CENTER,11,17,bg if idx==row and j==col-left and not insert and not nano else color)
	var info := notice if notice else ("^O  Zapisz     ^X  Wyjdź     ^W  Szukaj     ^K  Wytnij     ^U  Wklej" if nano else ("-- INSERT --    Esc   Tryb normalny" if insert else "NORMAL    i   Wstaw    :w   Zapisz    :q   Wyjdź    /   Szukaj   "+prefix))
	if prompt: info = {"write":"Zapisz jako  ","close":"Zapisz jako  ","exit":"Zapisać zmiany?   T / N   •   Ctrl+C  Anuluj","find":"Szukaj  ",":":":"}[prompt]+entry+"▏"
	w.label(16,bottom-11,info,17,accent,width-32,true)
	w._footer("Ctrl+O   Zapisz i potwierdź Enterem     •     Ctrl+X   Zamknij" if nano else "Esc   Normalny     •     :wq   Zapisz i wyjdź     •     :q!   Odrzuć zmiany")
