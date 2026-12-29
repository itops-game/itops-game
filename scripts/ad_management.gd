extends RefCounted
## Mutations in the simulated Active Directory. Confirmation and password
## prompts retain parsed data only. Recheck the live directory on every reply.
const AD := preload("res://scripts/domain_directory.gd")
const Accounts := AD.Accounts
const PASSWORD := "set-adaccountpassword"
const REMOVALS := ["remove-aduser","remove-adgroup","remove-adorganizationalunit"]
const COMMANDS := REMOVALS+[PASSWORD,"enable-adaccount","disable-adaccount","lock-adaccount","unlock-adaccount","move-adobject"]
const HELP := [
	"Set-ADAccountPassword -Identity anna    Zmiana własnego hasła",
	"Set-ADAccountPassword anna -Reset    Reset przez administratora",
	"Lock-ADAccount anna    Unlock-ADAccount anna",
	"Disable-ADAccount anna    Enable-ADAccount anna",
	"Get-ADComputer -Filter *    Get-ADUser anna -Properties LockedOut",
	"Move-ADObject -Identity anna -TargetPath Kadry",
	"Move-ADObject -Identity 'PC01$' -TargetPath Stacje",
	"Remove-ADUser anna    Remove-ADGroup Kadry",
	"Remove-ADOrganizationalUnit Biuro    Tylko puste jednostki",
	"Podgląd zmian • -WhatIf    Pominięcie pytania • -Confirm:$false"
]
var directory: RefCounted
var shell: RefCounted
var dc: Dictionary
var verb: String
var opts: Dictionary
var preview: bool

func _init(context: RefCounted) -> void:
	directory = context
	shell = context.shell

func execute(action: String,args: Array) -> String:
	verb = action
	var flags := ["-whatif"]
	var params := ["-identity"]
	if verb in REMOVALS: flags.append_array(["-confirm:false","-confirm:true","-confirm"])
	if verb=="move-adobject": params.append("-targetpath")
	if verb==PASSWORD:
		flags.append("-reset")
		params.append_array(["-oldpassword","-newpassword"])
		args = directory.unwrap_passwords(args,["-newpassword","-oldpassword"])
		if not args: return "Sprawdź parametry Set-ADAccountPassword."
	opts = shell.options(args,flags,params)
	if not opts or opts.args.size()+int(opts.has("-identity"))!=1: return "Podaj jeden obiekt przez -Identity i sprawdź parametry."
	if opts.args: opts["-identity"] = opts.args[0]
	if not opts["-identity"].strip_edges(): return "Brak nazwy obiektu."
	return apply()

func reply(answer: String) -> String:
	var pending: Dictionary = shell.pending_ad
	shell.pending_ad = {}
	verb = pending.verb
	opts = pending.opts
	match pending.step:
		"confirm":
			if answer.strip_edges().to_lower() not in ["t","tak","y","yes"]: return "Anulowano usuwanie."
			opts["-confirm:false"] = true
		"old": opts["-oldpassword"] = answer
		"new":
			opts["-newpassword"] = answer
			return ask("repeat","Powtórz nowe hasło")
		"repeat":
			if answer!=opts["-newpassword"]: return "Hasła różnią się. Anulowano zmianę."
	return apply()

func ask(step: String,label: String) -> String:
	if not shell.interactive or shell.scripting:
		return "W skrypcie użyj -Confirm:$false." if step=="confirm" else "Podaj hasła w parametrach skryptu."
	shell.pending_ad = {"step":step,"label":label,"verb":verb,"opts":opts}
	return ""

func apply() -> String:
	preview = opts.has("-whatif")
	var issue: String = directory.connect_directory(verb!=PASSWORD or opts.has("-reset"))
	if issue: return issue
	dc = directory.dc
	var key: String = opts["-identity"].strip_edges()
	match verb:
		"move-adobject": return move_object(key)
		"remove-adorganizationalunit","remove-adgroup": return remove_container(key)
	var users := matches(key,false)
	if users.size()!=1: return "Nie znaleziono jednoznacznego konta."
	var user: Dictionary = users[0]
	if opts.get("identity",user.identity)!=user.identity: return "Konto zmieniło się. Spróbuj ponownie."
	opts.identity = user.identity
	if verb==PASSWORD: return password(user)
	if verb in ["remove-aduser","disable-adaccount","lock-adaccount"]:
		if user.login==directory.actor: return "Nie możesz usunąć ani zablokować własnego konta."
		if user.admin and not dc.users.values().any(func(u):return u.admin and not u.has("domain_id") and u.identity!=user.identity and u.has("digest") and not u.get("disabled",false) and not Accounts.locked(dc,u)):
			return "Pozostaw aktywne konto administratora domeny."
	if verb=="remove-aduser":
		if user.login==dc.config.admin: return "Najpierw wyloguj konto z kontrolera domeny."
		if not preview and not opts.has("-confirm:false"): return confirm_delete(user.login)
		if not preview: AD.Replica.drop_user(dc,user.login)
		return done(user.login,"Usunięto użytkownika")
	if verb=="enable-adaccount" and not user.has("digest"): return "Najpierw zresetuj hasło konta."
	var status := ""
	match verb:
		"lock-adaccount":
			status = "Zablokowano konto"
			if not preview:
				user.manual_lock = true
				user.tickets = {}
		"unlock-adaccount":
			status = "Zdjęto blokadę konta"
			if not preview: Accounts.clear_lock(user)
		"disable-adaccount","enable-adaccount":
			var disable := verb=="disable-adaccount"
			status = "Wyłączono konto" if disable else "Włączono konto"
			if not preview:
				user.disabled = disable
				if disable: user.tickets = {}
		_: return "Nieznane polecenie AD."
	return done(user.login,status)

func done(name: String,message: String) -> String:
	if preview:
		shell.output.append("Podgląd • "+verb+" • "+name)
	else:
		directory.commit(verb+" • "+name)
		shell.output.append(message+" • "+name)
	return ""

func confirm_delete(label: String) -> String:
	shell.output.append("Usunąć obiekt • "+label+"?")
	return ask("confirm","[T] Tak    [N] Nie (domyślnie)")

func password(user: Dictionary) -> String:
	var reset := opts.has("-reset")
	if not reset and directory.actor!=user.login: return "Zmiana wymaga własnego konta. Do resetu użyj -Reset."
	if reset and opts.has("-oldpassword"): return "Przy -Reset pomiń -OldPassword."
	if preview: return done(user.login,"")
	if not reset and not opts.has("-oldpassword"): return ask("old","Bieżące hasło")
	if not opts.has("-newpassword"): return ask("new","Nowe hasło do gry")
	var secret: String = opts["-newpassword"]
	if secret.is_empty() or secret.length()>48: return "Wpisz hasło do 48 znaków."
	if not reset:
		var error := Accounts.login_error(dc,user,opts["-oldpassword"])
		if error:
			AD.Replica.sync(directory.controller)
			return error
	var issue := Accounts.password_problem(dc,user.login,secret)
	if issue: return issue
	Accounts.set_password(user,secret,dc.config.get("password_history",0))
	var disk: Dictionary = shell.paths.disk
	if directory.actor==user.login and not is_same(disk,dc):
		var profile := Accounts.current(disk)
		AD.sync_profile(dc,profile,user)
		if not disk.config.get("no_cache",false):
			profile.cached_login = {}
			Accounts.set_password(profile.cached_login,secret)
	return done(user.login,"Zresetowano hasło" if reset else "Zmieniono hasło")

# Never resolve an ambiguous name by iteration order. PC01$ addresses the
# machine even if a user is also named PC01.
func matches(raw: String,computer: bool) -> Array:
	var result := []
	var key := raw.to_lower().replace(", ",",")
	var objects: Array = dc.ad.computers.values() if computer else dc.users.values()
	for obj in objects:
		if obj.has("domain_id"): continue
		var name: String = obj.name if computer else obj.login
		var names := [name.to_lower()]
		if computer: names.append(name.to_lower()+"$")
		else:
			names.append(name.to_lower()+"@"+directory.domain)
			names.append(directory.domain.get_slice(".",0)+"\\"+name.to_lower())
		if key.begins_with("cn="):
			var suffix: String = ","+directory.dn(obj.get("ou","")).to_lower()
			names.append("cn="+name.to_lower()+suffix)
			if not computer: names.append("cn="+obj.get("display_name",name).to_lower()+suffix)
		if key in names: result.append(obj)
	return result

func move_object(key: String) -> String:
	if not opts.get("-targetpath","").strip_edges(): return "Podaj -TargetPath."
	var target: Dictionary = directory.unit(opts["-targetpath"])
	if not target: return "Nie znaleziono docelowej OU w domenie."
	var found := matches(key,true)+matches(key,false)
	if found.size()!=1: return "Nie znaleziono jednoznacznego obiektu. Wskaż DN lub nazwę komputera z $."
	var item: Dictionary = found[0]
	var label: String = item.get("login",item.get("name",""))
	if not preview: item.ou = target.ou
	return done(label+" → "+directory.dn(target.ou),"Przeniesiono")

func remove_container(key: String) -> String:
	if verb=="remove-adgroup":
		var group: String = directory.group_name(key)
		if group not in dc.custom_groups: return "Nie znaleziono grupy lub jest to grupa wbudowana."
		if not preview and not opts.has("-confirm:false"): return confirm_delete(group)
		if not preview: AD.Replica.drop_group(dc,group)
		return done(group,"Usunięto grupę")
	var unit: Dictionary = directory.unit(key)
	if not unit or not unit.ou: return "Nie znaleziono OU lub wskazano katalog główny."
	var ou: String = unit.ou
	if ou in dc.ad.ous.values() or ou in dc.ad.group_ou.values(): return "OU zawiera grupy lub podrzędne jednostki."
	for item in dc.ad.computers.values()+dc.users.values():
		if item.get("ou","")==ou: return "OU zawiera użytkowników lub komputery."
	if not preview and not opts.has("-confirm:false"): return confirm_delete(directory.dn(ou))
	if not preview:
		dc.ad.ous.erase(ou)
		for policy in dc.ad.policies: policy.links.erase(ou)
	return done(ou,"Usunięto OU")
