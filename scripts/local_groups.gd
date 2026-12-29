extends RefCounted
## Simulated local principals. Group grants use @name, user grants use disk-scoped IDs.
const AUTO := ["Wszyscy","Uwierzytelnieni użytkownicy"]
const WINDOWS := ["Użytkownicy","Administratorzy","Goście","Użytkownicy pulpitu zdalnego","Operatorzy kopii zapasowych"]
const POSIX := ["sudo","users","zespol","adm","audio","video","plugdev","netdev","sambashare","lpadmin"]

static func names(disk: Dictionary) -> Array:
	var result: Array = POSIX+disk.users.keys() if disk.edition.begins_with("luna") else AUTO+WINDOWS
	if disk.config.get("directory",false) or disk.config.has("domain_id"):
		result.append("Komputery domeny")
	return result+disk.get("custom_groups",[])+disk.get("domain_group_names",[]).map(func(g):return disk.config.get("domain","")+"\\"+g)

static func memberships(disk: Dictionary,user: Dictionary) -> Array:
	var unix: bool = disk.edition.begins_with("luna")
	var result := [user.login] if unix else AUTO.duplicate()
	if user.admin:
		result.append("sudo" if unix else "Administratorzy")
	if unix and user.team:
		result.append("zespol")
	if user.has("domain_id") and disk.config.get("domain_id")==user.domain_id:
		for group in user.get("domain_groups",[]):
			result.append(disk.config.domain+"\\"+group)
	return result+user.get("groups",[])

static func principals(disk: Dictionary) -> Array:
	var result: Array = disk.users.values()
	for group in names(disk):
		result.append({"login":group,"identity":"@"+group,"group":true})
	return result

static func effective(disk: Dictionary,user: Dictionary,grants: Dictionary,fallback := 0) -> int:
	if grants.has(user.identity):
		return grants[user.identity]
	var found := false
	var level := 0
	for group in memberships(disk,user):
		if grants.has("@"+group):
			found = true
			level |= int(grants["@"+group])
	return level if found else fallback
