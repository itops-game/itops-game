extends RefCounted
## Simulated local users on one OS disk. Never contacts the player's OS.
const Groups := preload("res://scripts/local_groups.gd")
const Files := preload("res://scripts/virtual_files.gd")
const PERSONAL := ["shortcuts","pins","dark","wallpaper","download_folder","small_icons","show_files","seconds","date","single_click","pointer_size","mouse_speed","scroll_rows","invert_scroll","editor_size","double_ms"]

static func _prefs(config: Dictionary) -> Dictionary:
	var prefs := {}
	for key in PERSONAL:
		if config.has(key):
			prefs[key] = config[key]
	return prefs

static func initialize(disk: Dictionary) -> void:
	disk.users = {}
	disk.shares = []
	disk.next_uid = 1000
	disk.realm = Crypto.new().generate_random_bytes(8).hex_encode()
	disk.defaults = _prefs(disk.config)
	disk.shared = Files.folder("Wspólne")
	disk.others = 1
	add(disk,disk.config.admin,"",true)
	disk.root = current(disk).home
	Files.Rights.owner(disk.shared,current(disk))
	mount(disk)

static func current(disk: Dictionary) -> Dictionary:
	return disk.users[disk.config.admin]

static func is_unix(disk: Dictionary) -> bool:
	return disk.edition.begins_with("luna")

static func role(disk: Dictionary,user: Dictionary) -> String:
	if is_unix(disk):
		return "sudo" if user.admin else "Użytkownik"
	return "Administrator" if user.admin else "Standardowy"

static func valid_login(login: String,unix: bool,domain := false) -> bool:
	if login.length()<1 or login.length()>20 or login.begins_with("-") or login.to_lower() in ["root","system","nobody"]:
		return false
	if unix and (login in Groups.POSIX or login.to_lower()!=login or login.left(1).is_valid_int()):
		return false
	for c in login.to_lower():
		if domain and c=="." and not login.begins_with(".") and not login.ends_with("."): continue
		if c not in "abcdefghijklmnopqrstuvwxyz0123456789-_":
			return false
	return true

static func password_problem(disk: Dictionary,login: String,password: String) -> String:
	var minimum: int = disk.config.get("password_min",4)
	if password.length()<minimum:
		return "Minimalna długość hasła to %d znaków." % minimum
	var user: Dictionary = disk.users.get(login,{})
	var history: int = disk.config.get("password_history",0)
	if history>0 and user.has("digest"):
		if verify({"salt":user.salt,"digest":user.digest},password):
			return "Wybierz hasło inne niż dotychczasowe."
		for old in user.get("previous",[]).slice(0,history-1):
			if verify(old,password):
				return "To hasło jest w historii haseł."
	if disk.config.get("complex",false):
		if login.length()>=3 and password.to_lower().contains(login.to_lower()):
			return "Hasło nie może zawierać nazwy konta."
		var kinds := {}
		for c in password:
			if c.to_upper()!=c.to_lower():
				kinds["upper" if c==c.to_upper() else "lower"] = true
			else:
				kinds["digit" if c.is_valid_int() else "other"] = true
		if kinds.size()<3:
			return "Użyj trzech grup: małe i wielkie litery, cyfry, symbole."
	return ""

static func set_password(user: Dictionary,password: String,history := 0) -> void:
	if user.has("digest") and history>1:
		user.previous = [{"salt":user.salt,"digest":user.digest}]+user.get("previous",[]).slice(0,history-2)
	else:
		user.erase("previous")
	clear_lock(user,false)
	user.tickets = {}
	user.salt = Crypto.new().generate_random_bytes(16).hex_encode()
	user.digest = (user.salt+password).sha256_text()

static func verify(user: Dictionary,password: String) -> bool:
	return not user.has("domain_id") and not user.get("disabled",false) and user.has("digest") and (user.salt+password).sha256_text()==user.digest

static func clear_lock(user: Dictionary,manual := true) -> void:
	if manual: user.erase("manual_lock")
	user.erase("failed_logins")
	user.erase("last_failure")
	user.erase("locked_until")

static func locked(disk: Dictionary,user: Dictionary) -> bool:
	return user.get("manual_lock",false) or (disk.config.get("lock_limit",0)>0 and user.get("locked_until",0)>Time.get_ticks_msec())

static func login_error(disk: Dictionary,user: Dictionary,password: String) -> String:
	if user.get("disabled",false):
		return "Konto jest wyłączone."
	var limit: int = disk.config.get("lock_limit",0)
	var now := Time.get_ticks_msec()
	if user.get("manual_lock",false): return "Konto zablokowane przez administratora."
	if locked(disk,user):
		return "Konto zablokowane. Pozostało %d s." % ceili((user.locked_until-now)/1000.0)
	if verify(user,password):
		clear_lock(user)
		return ""
	if limit>0:
		if user.has("locked_until") or now-user.get("last_failure",0)>=disk.config.get("lock_reset",5)*60000:
			clear_lock(user)
		user.failed_logins = user.get("failed_logins",0)+1
		user.last_failure = now
		if user.failed_logins>=limit:
			user.locked_until = now+disk.config.get("lock_minutes",5)*60000
			return "Konto tymczasowo zablokowane."
	return "Nieprawidłowe hasło."

const REMOTE_GROUP := "Użytkownicy pulpitu zdalnego"

static func remote_denial(disk: Dictionary,user: Dictionary) -> String:
	if not user or not is_same(disk.users.get(user.login),user):
		return "Nieznane konto"
	if user.get("disabled",false):
		return "Konto wyłączone"
	if locked(disk,user):
		return "Konto zablokowane"
	if disk.config.get("deny_guests",false) and "Goście" in user.groups:
		return "Odmowa dla gości"
	if user.admin:
		return ""
	if disk.config.get("admins_only",false):
		return "Tylko administratorzy"
	return "" if REMOTE_GROUP in user.groups else "Brak uprawnień"

static func add(disk: Dictionary,login: String,password: String,admin: bool,disabled := false) -> String:
	if not valid_login(login,is_unix(disk),disk.config.get("directory",false)):
		if disk.config.get("directory",false): return "Login AD do 20 znaków. Użyj liter, cyfr, kropki, - lub _."
		return "Login do 20 znaków. Użyj liter, cyfr, - lub _." if not is_unix(disk) else "Użyj małych liter, cyfr, - i _. Zacznij od litery lub _."
	for key in disk.users:
		if key.to_lower()==login.to_lower():
			return "Taki login już istnieje."
	if login in disk.get("custom_groups",[]):
		return "Nazwa jest już zajęta przez grupę."
	if disk.users and (not disabled or password):
		var problem := password_problem(disk,login,password)
		if problem!="":
			return problem
	var profile := {}
	Files.initialize(profile)
	var user := {"login":login,"uid":disk.next_uid,"admin":admin,"team":admin,
		"access":2 if admin else 1,"home":profile.root,"prefs":disk.defaults.duplicate(true)}
	if disabled: user.disabled = true
	user.groups = ["users"] if is_unix(disk) else ["Użytkownicy"]
	user.identity = disk.realm+"-"+str(user.uid)
	Files.Rights.owner(user.home,user)
	if password!="":
		set_password(user,password)
	disk.next_uid += 1
	disk.users[login] = user
	return ""

static func set_role(disk: Dictionary,user: Dictionary,admin: bool) -> String:
	if user.has("domain_id"):
		if user.get("domain_admin",false) and not admin:
			return "Uprawnienia nadane w domenie."
		user.local_admin = admin
	if not admin and user.admin and not user.has("domain_id") and disk.users.values().filter(func(u):return u.admin and not u.has("domain_id") and not u.get("disabled",false)).size()<=1:
		return "Wymagany jest co najmniej jeden administrator."
	user.admin = admin
	return ""

static func remove(disk: Dictionary,user: Dictionary) -> String:
	if is_same(user,current(disk)):
		return "Nie można usunąć bieżącego konta."
	if user.admin and not user.has("domain_id") and disk.users.values().filter(func(u):return u.admin and not u.has("domain_id") and not u.get("disabled",false)).size()<=1:
		return "Nie można usunąć ostatniego administratora."
	for share in disk.shares:
		share.grants.erase(user.identity)
	if is_unix(disk):
		for share in disk.shares:
			share.grants.erase("@"+user.login)
		for other in disk.users.values():
			other.groups.erase(user.login)
	disk.users.erase(user.login)
	return ""

static func access(disk: Dictionary,user: Dictionary) -> int:
	if is_unix(disk):
		if disk.shared.has("posix_acl"):
			var info := {"disk":disk,"chain":[user.home,disk.shared],"media":disk}
			var access_bits := Files.Rights.calculate(info,user)
			return 2 if access_bits&2 else (1 if access_bits&5 else 0)
		return 2 if user.team else disk.others
	return user.access

static func mount(disk: Dictionary) -> void:
	var home: Dictionary = disk.root
	var rights := access(disk,current(disk))
	disk.shared_access = rights
	if rights and not Files.named(home,"Wspólne"):
		home.items.append(disk.shared)
	elif not rights:
		home.items.erase(disk.shared)

static func switch_profile(disk: Dictionary,login: String) -> void:
	current(disk).prefs = _prefs(disk.config)
	var user: Dictionary = disk.users[login]
	for key in PERSONAL:
		disk.config.erase(key)
	disk.config.merge(user.prefs,true)
	disk.config.admin = login
	disk.root = user.home
	mount(disk)

static func membership(disk: Dictionary,user: Dictionary,group: String,enable: bool) -> String:
	if not user or group not in Groups.names(disk):
		return "Nieznane konto lub grupa."
	var unix := is_unix(disk)
	if "\\" in group:
		return "Grupą zarządza kontroler domeny."
	if group in Groups.AUTO or group=="Komputery domeny" or (unix and group==user.login):
		return "Członkostwo automatyczne."
	if group==("sudo" if unix else "Administratorzy"):
		return set_role(disk,user,enable)
	if unix and group=="zespol":
		user.team = enable
	elif not enable:
		user.groups.erase(group)
	elif group not in user.groups:
		user.groups.append(group)
	return ""
