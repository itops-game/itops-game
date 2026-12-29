extends RefCounted
## A bounded subset of CMD and PowerShell. No host OS commands or paths.
const Paths := preload("res://scripts/script_files.gd")
const AD := Paths.AD
const Directory := preload("res://scripts/ad_powershell.gd")
const Printers := AD.Printers
const Files := AD.Files
var paths: Paths
var env := {}
var variables := {}
var output: Array[String] = []
var ps: bool
var interactive: bool
var scripting := false
var pending_ad := {}

func _init(host: Node,controller: Node,system: bool,powershell: bool,session := false) -> void:
	paths = Paths.new(host,system,controller)
	ps = powershell
	interactive = session
	var disk := paths.disk
	var user := AD.Accounts.current(disk)
	var domain: String = AD.Server.option(controller.startup.disk,"directory") if controller else disk.config.get("domain",disk.config.host)
	env = {"username":"SYSTEM" if system else user.get("account",user.login),"computername":disk.config.host,
		"userdomain":domain.get_slice(".",0).to_upper(),"userdnsdomain":domain,"userprofile":paths.profile,
		"public":"C:\\Users\\Public","logonserver":"\\\\"+controller.startup.disk.config.host if controller else "",
		"date":Time.get_date_string_from_system(),"time":Time.get_time_string_from_system()}

func tokens(line: String,columns := false) -> Array:
	var result := []
	var quote := ""
	var word := ""
	var started := false
	var i := 0
	var length := 0
	while i<line.length():
		var c := line[i]
		i += 1
		if quote and c==quote:
			quote = ""
			continue
		if not quote:
			if c in [" ","\t",">"]:
				if started: result.append(word)
				word = ""
				started = false
				if c==">":
					var append := line.substr(i,1)==">"
					result.append(">>" if append else ">")
					i += int(append)
				continue
			if ps and c=="#" and not started: break
			if c=='"' or (ps and c=="'"):
				started = true
				quote = c
				continue
		started = true
		if ps and c=="$" and quote!="'":
			var start := i
			while i<line.length() and line[i] in "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_:": i += 1
			var key := line.substr(start,i-start).to_lower()
			if key.is_empty(): c = "$"
			elif columns and key=="_": c = "$_"
			elif key in ["true","false"]: c = key
			else: c = env.get(key.substr(4),"") if key.begins_with("env:") else variables.get(key,"")
		elif not ps and c=="%":
			var end := line.find("%",i)
			if end>=i:
				c = env.get(line.substr(i,end-i).to_lower(),line.substr(i-1,end-i+2))
				i = end+1
		length += c.length()
		if length>4096: return []
		word += c
	if started: result.append(word)
	return [] if quote else result

func script(body: String) -> String:
	var lines := body.replace("\r","").split("\n")
	if lines.size()>100 or body.length()>16384: return "Przekroczono limit skryptu."
	scripting = true
	var first := ""
	var i := 0
	while i<lines.size():
		var number := i+1
		var instruction := lines[i].strip_edges()
		i += 1
		# Consume the whole CSV pipeline before acting, including a PS1
		# block split over multiple lines. Never run its body on its own.
		if ps and instruction.to_lower().begins_with("import-csv "):
			while i<lines.size() and (instruction.ends_with("|") or ("{" in instruction and not instruction.ends_with("}"))):
				var extra := lines[i].strip_edges()
				i += 1
				if extra and not extra.begins_with("#"): instruction += " "+extra
		var error := run(instruction)
		if error and not first: first = "Wiersz %d • %s" % [number,error]
	scripting = false
	return first

func run(raw: String) -> String:
	var line := raw.strip_edges().trim_prefix("@").strip_edges()
	var lower := line.to_lower()
	if not line or (ps and line.begins_with("#")) or (not ps and (lower.begins_with("::") or lower.begins_with("rem ") or lower in ["rem","echo off","echo on"])): return ""
	if ps and lower in ["get-help activedirectory","get-help new-aduser","get-help import-csv"]:
		output.append_array(Directory.HELP)
		output.append("Get-Help ADManagement    Hasła, blokady, przenoszenie i usuwanie")
		return ""
	if ps and lower.begins_with("get-help ") and lower.substr(9) in Directory.Management.COMMANDS+["admanagement","get-adcomputer"]:
		output.append_array(Directory.Management.HELP)
		return ""
	if ps and lower.get_slice(" ",0) in Directory.COMMANDS:
		return Directory.new(self).execute(line)
	if ps and line.begins_with("$") and "=" in line:
		var key := lower.get_slice("=",0).substr(1).strip_edges()
		var value := tokens(line.substr(line.find("=")+1).strip_edges())
		if not key.is_valid_ascii_identifier() or value.size()!=1 or (variables.size()>=64 and key not in variables):
			return "Użyj $nazwa = 'wartość'."
		variables[key] = value[0]
		return ""
	if ps and lower.begins_with("if"):
		var open := line.find("(")
		var close := line.find(")")
		if open<2 or close<=open or lower.left(open).strip_edges()!="if": return "Użyj if (Test-Path ścieżka) { polecenie }."
		var test := tokens(line.substr(open+1,close-open-1))
		var invert: bool = not test.is_empty() and test[0].to_lower() in ["-not","!"]
		if invert: test.pop_front()
		line = line.substr(close+1).strip_edges()
		if test.size()!=2 or test[0].to_lower()!="test-path" or not line.begins_with("{") or not line.ends_with("}"):
			return "Użyj if (Test-Path ścieżka) { polecenie }."
		if paths.resolve(test[1]).is_empty()!=invert: return ""
		line = line.substr(1,line.length()-2).strip_edges()
	var args := tokens(line)
	if not args: return "Sprawdź cudzysłowy i długość polecenia."
	if not ps and lower.begins_with("set "):
		var pair := " ".join(args.slice(1))
		var key := pair.get_slice("=",0).strip_edges().to_lower()
		if not "=" in pair or not key or (env.size()>=80 and not env.has(key)): return "Użyj set nazwa=wartość."
		env[key] = pair.substr(pair.find("=")+1)
		return ""
	if not ps and lower.begins_with("if "):
		var invert: bool = args[1].to_lower()=="not" if args.size()>1 else false
		var idx := 2 if invert else 1
		if args.size()<idx+3 or args[idx].to_lower()!="exist": return "Użyj if [not] exist ścieżka polecenie."
		if paths.resolve(args[idx+1]).is_empty()!=invert: return ""
		args = args.slice(idx+2)
	var mark := maxi(args.find(">"),args.find(">>"))
	var offset := output.size()
	if mark>=0 and (mark==0 or mark!=args.size()-2): return "Sprawdź przekierowanie."
	var error := dispatch(args.slice(0,mark) if mark>=0 else args)
	if mark>=0 and not error:
		var body := "\n".join(output.slice(offset))
		output.resize(offset)
		return paths.write(args[-1],body,args[mark]==">>")
	return error

func options(args: Array,flags: Array,params: Array) -> Dictionary:
	var opts := {"args":[]}
	var i := 0
	while i<args.size():
		var key: String = args[i].to_lower()
		if key in flags:
			opts[key] = true
		elif key in params and i+1<args.size():
			i += 1
			opts[key] = args[i]
		elif key.begins_with("-") or key.begins_with("/"):
			return {}
		else: opts.args.append(args[i])
		i += 1
	return opts

func drive(letter: String,root: String,persistent: bool) -> String:
	if not paths.smb: return "Dyski sieciowe wymagają sesji użytkownika."
	letter = letter.to_upper().trim_suffix(":")+":"
	if root=="":
		for item in paths.smb.maps:
			if item.name==letter:
				if item.has("managed"): return "Dysk zarządzany przez GPO."
				paths.smb.unmount(item)
				output.append("Odłączono "+letter)
				return ""
		return "Nie znaleziono dysku."
	var parts := AD.parts(root)
	if parts.size()!=2: return "Podaj udział \\\\serwer\\nazwa."
	var server := paths.peer(parts[0])
	if not server: return "Serwer jest niedostępny."
	var error := paths.smb.map_letter(letter,server,parts[1],persistent)
	if not error: output.append(letter+"   "+root)
	return error

func list_drives() -> String:
	if not paths.smb: return "Brak sesji użytkownika."
	paths.smb.refresh()
	for item in paths.smb.maps:
		output.append(item.name+"   \\\\"+item.host+"\\"+item.share+("    OK" if item.online else "    Offline"))
	if not paths.smb.maps: output.append("Brak dysków sieciowych.")
	return ""

func printer(target: String,label := "") -> String:
	var ip := target.trim_prefix("IP_")
	if target.begins_with("\\\\"):
		var parts := AD.parts(target)
		if parts.size()!=2: return "Podaj \\\\serwer\\drukarka."
		var server := paths.peer(parts[0])
		if not server or (server!=paths.host and Paths.SMB.Link.new(paths.host).endpoint_error(server)):
			return "Serwer drukarki niedostępny."
		ip = ""
		for queue in Printers.installed(server.startup.disk):
			if parts[1].to_lower()==queue.name.to_lower() or parts[1]==queue.ip:
				ip = queue.ip
				break
		if not ip: return "Brak kolejki na serwerze."
	if not Printers.find(paths.disk,ip):
		if label and (not Files.valid_name(label) or Printers.installed(paths.disk).any(func(q):return q.name.to_lower()==label.to_lower())):
			return "Nieprawidłowa lub zajęta nazwa drukarki."
		var issue := Printers.install(paths.disk,ip)
		if issue: return issue
		if label: Printers.find(paths.disk,ip).name = label
	output.append(Printers.find(paths.disk,ip).name+"    "+ip)
	return ""

func policy(args: Array) -> String:
	var disk := paths.disk
	var flags := " ".join(args).to_lower().split(" ",false)
	var scope := ""
	var i := 0
	while i<flags.size():
		if flags[i]=="/scope" and i+1<flags.size() and flags[i+1] in ["user","computer"]:
			i += 1
			scope = flags[i]
		elif flags[i] not in ["/r","/v"]: return "gpresult [/r | /v] [/scope user | computer]"
		i += 1
	output.append("RSoP    "+disk.config.host+"    "+disk.config.admin+"    "+(env.userdnsdomain if paths.dc or disk.config.has("domain_id") else "poza domeną"))
	for group in ["computer","user"]:
		if scope and scope!=group: continue
		output.append("KONFIGURACJA "+("KOMPUTERA" if group=="computer" else "UŻYTKOWNIKA"))
		var found := false
		for key in disk.get("gpo_sources",{}):
			if (key in AD.DEVICE_RULES or key in ["startup","shutdown"] or key.begins_with("deploy_"))!=(group=="computer"): continue
			found = true
			output.append("  "+disk.gpo_sources[key]+" • "+AD.title(key)+" = "+AD.display(key,disk.config[key]))
		if not found: output.append("  Brak zastosowanych ustawień domenowych.")
	if "/v" in flags:
		output.append("Kontroler    "+(env.logonserver if env.logonserver else "niedostępny"))
		if scope!="computer": output.append("Grupy    "+", ".join(AD.Accounts.Groups.memberships(disk,AD.Accounts.current(disk))))
	return ""

func dispatch(words: Array) -> String:
	var verb: String = words[0].to_lower().trim_suffix(".exe")
	var a := words.slice(1)
	match verb:
		"gpresult": return policy(a)
		"gpupdate":
			if not interactive: return "Odśwież zasady w konsoli interaktywnej."
			if a and " ".join(a).to_lower()!="/force": return "gpupdate [/force]"
			output.append("Aktualizowanie zasad komputera i użytkownika…")
			output.append(AD.apply(paths.host))
			return ""
		"net":
			if not a or a[0].to_lower()!="use": return "Użyj net use."
			if a.size()==1: return list_drives()
			var opts := options(a.slice(1),["/persistent:yes","/persistent:no","/delete","/y"],[])
			if opts and opts.has("/delete") and opts.args.size()==1: return drive(opts.args[0],"",false)
			if not opts or opts.args.size()!=2 or opts.has("/delete"): return "net use Z: \\\\serwer\\udział [/persistent:yes]"
			return drive(opts.args[0],opts.args[1],opts.has("/persistent:yes"))
		"rundll32":
			if not a or a[0].to_lower()!="printui.dll,printuientry": return "Obsługiwane jest tylko printui.dll,PrintUIEntry."
			a.pop_front()
			var opts := options(a,["/in","/q"],["/n"])
			if not opts or not opts.has("/in") or not opts.get("/n","") or opts.args: return "rundll32 printui.dll,PrintUIEntry /in /n \\\\serwer\\drukarka"
			return printer(opts["/n"])
		"echo","write-output","write-host":
			if verb!="echo" and not ps: return "Użyj echo."
			output.append(" ".join(a))
			return ""
		"mkdir","md":
			if a.size()==1 and paths.resolve(a[0],true).get("chain",[{}]).back().get("kind")=="folder": return ""
			return "Nie można utworzyć folderu."
		"copy","copy-item":
			if not ps and verb!="copy": return "Użyj copy."
			var opts := options(a,["/y","-force"],["-path","-destination","-literalpath"])
			if not opts: return "Sprawdź parametry kopiowania."
			var src: String = opts.get("-path",opts.get("-literalpath",""))
			if not src and opts.args: src = opts.args.pop_front()
			var dest: String = opts.get("-destination","")
			if not dest and opts.args: dest = opts.args.pop_front()
			if not src or not dest or opts.args: return "Podaj plik źródłowy i cel."
			var issue := paths.copy(src,dest,opts.has("/y") or opts.has("-force"))
			if not issue: output.append("Skopiowano plik • "+dest)
			return issue
		"type","get-content":
			if a.size()==2 and a[0].to_lower()=="-path": a.pop_front()
			if a.size()!=1 or (not ps and verb!="type"): return "Podaj plik tekstowy."
			var info := paths.resolve(a[0])
			if not info or info.chain.back().kind!="text": return "Brak pliku tekstowego lub dostępu."
			output.append(info.chain.back().text.left(4096).trim_suffix("\n"))
			return ""
	if not ps: return "Nieobsługiwane polecenie CMD • "+verb.left(30)
	match verb:
		"test-path":
			if a.size()!=1: return "Test-Path ścieżka"
			output.append("True" if paths.resolve(a[0]) else "False")
			return ""
		"get-psdrive": return list_drives()
		"new-psdrive":
			var opts := options(a,["-persist"],["-name","-psprovider","-root","-scope"])
			if not opts or opts.args or opts.get("-psprovider","").to_lower()!="filesystem" or not opts.get("-root","") or not opts.get("-name",""):
				return "New-PSDrive -Name Z -PSProvider FileSystem -Root \\\\serwer\\udział -Persist"
			return drive(opts["-name"],opts["-root"],opts.has("-persist"))
		"remove-psdrive":
			var opts := options(a,["-force"],["-name"])
			if not opts: return "Remove-PSDrive -Name Z"
			return drive(opts.get("-name"," ".join(opts.args)),"",false)
		"get-printer":
			for queue in Printers.installed(paths.disk): output.append(queue.name+"    "+queue.ip)
			if not Printers.installed(paths.disk): output.append("Brak drukarek.")
			return ""
		"add-printer":
			var opts := options(a,[],["-connectionname","-name","-portname","-drivername"])
			if not opts or opts.args: return "Add-Printer -ConnectionName \\\\serwer\\drukarka"
			return printer(opts.get("-connectionname",opts.get("-portname","")),opts.get("-name",""))
		"new-item","set-content","add-content":
			var opts := options(a,["-force"],["-path","-value","-itemtype"])
			if not opts: return "Sprawdź parametry."
			var path: String = opts.get("-path","")
			if not path and opts.args: path = opts.args.pop_front()
			if verb=="new-item" and opts.get("-itemtype","").to_lower()=="directory": return dispatch(["mkdir",path])
			return paths.write(path,opts.get("-value"," ".join(opts.args)),verb=="add-content")
	return "Nieobsługiwane polecenie PowerShell • "+verb.left(30)

func terminal(line: String) -> String:
	output.clear()
	if pending_ad: return Directory.Management.new(Directory.new(self)).reply(line)
	var command := line.strip_edges()
	var lower := command.to_lower()
	var powershell := lower.begins_with("powershell -file ") or lower.begins_with("powershell.exe -file ") or lower.begins_with("pwsh -file ")
	var batch := lower.begins_with("cmd /c ") or lower.begins_with("cmd.exe /c ") or lower.begins_with("call ")
	if powershell or batch or lower.begins_with("& ") or lower.begins_with(".\\") or lower.begins_with("\\\\"):
		var words := tokens(command)
		var count := 2 if powershell or (batch and not lower.begins_with("call ")) else int(batch or lower.begins_with("& "))
		if words.size()!=count+1: return "Wskaż jeden plik PS1, CMD lub BAT."
		var file: String = words[-1]
		var ext := file.get_extension().to_lower()
		if ext not in ["cmd","bat","ps1"] or (powershell and ext!="ps1") or (batch and ext=="ps1"):
			return "Nieprawidłowy typ skryptu."
		var info := paths.resolve(file)
		if not info or info.chain.back().kind!="text": return "Nie znaleziono skryptu lub brak odczytu."
		var saved := ps
		var previous := variables
		var environment := env
		ps = ext=="ps1"
		variables = {}
		env = env.duplicate()
		var result := script(info.chain.back().text)
		ps = saved
		variables = previous
		env = environment
		return result
	return run(command)
