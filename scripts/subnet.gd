extends RefCounted
## Unsigned IPv4 arithmetic in 64-bit Godot integers.
static func number(raw: String) -> int:
	if not raw.is_valid_ip_address() or raw.count(".")!=3 or raw.contains(":"): return -1
	var value := 0
	for part in raw.split("."):
		if part!=str(int(part)): return -1
		value = (value<<8)+int(part)
	return value

static func format_ip(address: int) -> String:
	return "%d.%d.%d.%d" % [(address>>24)&255,(address>>16)&255,(address>>8)&255,address&255]

static func mask(bits: int) -> int:
	return 0xffffffff ^ ((1<<(32-bits))-1)

static func unicast(ip: String) -> bool:
	var octet := number(ip)>>24
	return octet>0 and octet!=127 and octet<224

static func host(ip: String,bits: int) -> bool:
	if bits<1 or bits>30 or not unicast(ip): return false
	var suffix := 0xffffffff ^ mask(bits)
	return (number(ip)&suffix) not in [0,suffix]

static func same(a: String,b: String,bits: int) -> bool:
	return number(a)>=0 and number(b)>=0 and ((number(a)^number(b))&mask(bits))==0

static func parse(text: String) -> Dictionary:
	var parts := text.strip_edges().split(" ",false)
	if parts.size()==1: parts = parts[0].split("/")
	if parts.size() not in [1,2]: return {}
	var bits := 24
	if parts.size()==2:
		bits = 0
		if "." in parts[1]:
			var raw := number(parts[1])
			for i in range(1,31):
				if mask(i)==raw: bits = i
		elif parts[1].is_valid_int() and parts[1].length()<=2:
			bits = int(parts[1])
	if not host(parts[0],bits): return {}
	return {"ip":parts[0],"prefix":bits}

static func network(ip: String,bits: int) -> String:
	return format_ip(number(ip)&mask(bits))+"/"+str(bits)
