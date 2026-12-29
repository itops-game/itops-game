extends RefCounted
## CSV text on the simulated disk. A malformed record never changes column
## positions for subsequent users. Return line numbers, never original rows.
const MAX_ROWS := 500
const MAX_BYTES := 262144

static func fields(line: String,separator: String) -> Array:
	var result := []
	var value := ""
	var quoted := false
	var closed := false
	var i := 0
	while i<line.length():
		var c := line[i]
		i += 1
		if quoted:
			if c!='"': value += c
			elif i<line.length() and line[i]=='"':
				value += '"'
				i += 1
			else:
				quoted = false
				closed = true
		elif c==separator:
			result.append(value if closed else value.strip_edges())
			value = ""
			closed = false
		elif closed:
			if c not in [" ","\t"]: return []
		elif c=='"':
			if value.strip_edges(): return []
			value = ""
			quoted = true
		else:
			value += c
	if quoted: return []
	result.append(value if closed else value.strip_edges())
	return result

static func read_csv(body: String,separator: String) -> Dictionary:
	if body.to_utf8_buffer().size()>MAX_BYTES: return {"error":"Limit CSV wynosi 256 KiB."}
	var lines := body.trim_prefix("\ufeff").replace("\r\n","\n").replace("\r","\n").split("\n")
	if not separator: separator = ";" if ";" in lines[0] else ","
	if separator not in [",",";"]: return {"error":"Wybierz separator przecinek albo średnik."}
	var header := fields(lines[0],separator)
	if not header or header.size()>32: return {"error":"Nieprawidłowy nagłówek CSV."}
	var keys := []
	for field in header:
		var key: String = field.strip_edges().to_lower()
		if not key or key in keys: return {"error":"Pusta lub powtórzona nazwa kolumny CSV."}
		keys.append(key)
	var rows := []
	for i in range(1,lines.size()):
		if not lines[i].strip_edges(): continue
		if rows.size()>=MAX_ROWS: return {"error":"Limit importu wynosi 500 użytkowników."}
		var values := fields(lines[i],separator)
		var data := {}
		if values.size()==keys.size():
			for j in keys.size(): data[keys[j]] = values[j]
		rows.append({"line":i+1,"data":data})
	if not rows: return {"error":"Brak rekordów CSV."}
	return {"keys":keys,"rows":rows}
