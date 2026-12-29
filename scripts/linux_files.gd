extends RefCounted
## POSIX-style commands over the same files as the simulated editor and Explorer.
const Editor := preload("res://scripts/linux_editor.gd")
const Files := Editor.Files
const COMMANDS := ["ls","find","mkdir","touch","rmdir","rm","mv","cp","echo","grep","head","tail","wc","tree","basename","dirname"]

static func search(ed: Editor,a: Array) -> String:
	var raw: String = a.pop_front() if a and not a[0].begins_with("-") else "."
	var start := ed.resolve(raw)
	if not ed.is_dir(start): return "Nie znaleziono katalogu."
	var pattern := "*"
	var kind := ""
	var depth := 32
	var ignore_case := false
	while a:
		var flag: String = a.pop_front()
		if not a: return "find ŚCIEŻKA [-type f|d] [-name WZÓR]"
		var value: String = a.pop_front()
		match flag:
			"-name","-iname":
				pattern = value
				ignore_case = flag=="-iname"
			"-type":
				if value not in ["d","f"]: return "Wybierz f lub d."
				kind = value
			"-maxdepth":
				if not value.is_valid_int() or int(value)<0: return "Podaj głębokość."
				depth = mini(32,int(value))
			_: return "Nieznana opcja find."
	var out := []
	var todo := [[start,0]]
	while todo:
		var next: Array = todo.pop_back()
		var path: String = next[0]
		var folder := ed.is_dir(path)
		var filename := path.get_file()
		if kind=="" or (kind=="d")==folder:
			if (filename.matchn(pattern) if ignore_case else filename.match(pattern)) or path=="/" and pattern=="*":
				out.append(path)
		if folder and next[1]<depth:
			for item in ed.directory(path):
				todo.append([path.path_join(item.trim_suffix("/")),next[1]+1])
		if out.size()>=190:
			out.append("… zawęź wyszukiwanie")
			break
	out.sort()
	return "\n".join(out)

static func run(ed: Editor,args: Array,root: bool) -> String:
	var a := args.duplicate()
	var cmd: String = a.pop_front()
	var host := ed.host
	if cmd in ["find","tree"]: return search(ed,a)
	if cmd=="ls":
		var flags := ""
		while a and a[0].begins_with("-"): flags += a.pop_front()
		var dir := ed.resolve(a[0] if a else "")
		if not ed.is_dir(dir): return dir if ed.personal(dir) or host.startup.disk.lunaris.files.has(dir) else "Brak katalogu."
		var rows := []
		for file in ed.directory(dir):
			if file.begins_with(".") and "a" not in flags: continue
			var path := dir.path_join(file.trim_suffix("/"))
			if "l" in flags:
				var item := ed.personal(path)
				var owner: String = item.get("owner_name",host.startup.disk.config.admin) if item else "root"
				var size := Files.byte_size(item) if item else str(host.startup.disk.lunaris.files.get(path,"")).to_utf8_buffer().size()
				rows.append("%s  %-12s  %7d  %s" % ["d" if file.ends_with("/") else "-",owner,size,file])
			else: rows.append(file)
		return "\n".join(rows)
	if cmd=="echo":
		if a.size()<2 or a[-2] not in [">",">>"]: return " ".join(a)
		var path := ed.resolve(a.pop_back())
		var append: bool = a.pop_back()==">>"
		var old := ed.read(path,root)
		if old.has("error"): return old.error
		var copy := Editor.new(host)
		copy.privileged = root
		copy.text = (old.get("text","") if append else "")+" ".join(a)+"\n"
		if copy.text.length()>Editor.Config.LIMIT: return "Plik za duży."
		return copy.write(path)
	if not a: return "Brak argumentu • "+cmd
	var path := ed.resolve(a[0])
	if cmd=="basename": return path.get_file()
	if cmd=="dirname": return path.get_base_dir()
	if cmd in ["head","tail","grep","wc"]:
		var data := ed.read(ed.resolve(a[-1]),root)
		if not data.has("text"): return data.get("error","Brak pliku.")
		var lines: PackedStringArray = data.text.trim_suffix("\n").split("\n")
		if cmd=="wc": return str(lines.size() if data.text else 0)+" "+a[-1]
		if cmd=="grep":
			if a.size()<2: return "grep WZÓR PLIK"
			var hits := []
			for line in lines:
				if (line.findn(a[-2])>=0 if "-i" in a else a[-2] in line): hits.append(line)
			return "\n".join(hits)
		var n := clampi(int(a[1]),1,200) if a.size()==3 and a[0]=="-n" else 10
		return "\n".join(lines.slice(0,n) if cmd=="head" else lines.slice(-n))
	if not path.begins_with(ed.home+"/"): return "Wybierz ścieżkę w katalogu domowym."
	var item := ed.personal(path)
	var parent := ed.personal(path.get_base_dir())
	if cmd in ["mkdir","touch"]:
		if item and cmd=="touch": return ""
		return Files.put(host,parent,Files.folder(path.get_file()) if cmd=="mkdir" else Files.text_file(path.get_file()))
	if not item: return "Brak pliku lub uprawnień."
	if cmd in ["rm","rmdir"]:
		if cmd=="rm" and item.kind=="folder": return "Do pustego katalogu użyj rmdir."
		if cmd=="rmdir" and (item.kind!="folder" or item.items): return "Wymagany pusty katalog."
		if ed.cwd==path or ed.cwd.begins_with(path+"/"): return "Katalog jest używany."
		return Files.remove(host,item)
	if a.size()!=2: return cmd+" ŹRÓDŁO CEL"
	var target := ed.resolve(a[1])
	var dest := ed.personal(target)
	if dest.get("kind")=="folder":
		if Files.named(dest,item.name): return "Plik docelowy już istnieje."
		return Files.paste(host,dest,item,cmd=="mv")
	if dest: return "Plik docelowy już istnieje."
	var folder := ed.personal(target.get_base_dir())
	if not folder: return "Brak katalogu docelowego."
	if cmd=="mv" and is_same(folder,parent): return Files.rename_item(host,item,target.get_file())
	if item.kind!="text": return "Podaj istniejący katalog docelowy."
	if cmd=="mv" and not Files.Rights.can_remove(Files.locate(host,item)): return "Brak prawa do przeniesienia."
	var copy := Files.text_file(target.get_file())
	copy.text = item.text
	var issue := Files.put(host,folder,copy)
	if not issue and cmd=="mv": return Files.remove(host,item)
	return issue
