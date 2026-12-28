extends RefCounted
## Formula evaluator with a closed arithmetic grammar. No expression execution.
const COLS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
const ROWS := 200
const FUNCTIONS := {"SUMA":"SUM","SUM":"SUM","ŚREDNIA":"AVERAGE","SREDNIA":"AVERAGE","AVERAGE":"AVERAGE","MIN":"MIN","MAX":"MAX","ILE.LICZB":"COUNT","COUNT":"COUNT"}
var cells := {}
var cache := {}
var visiting := {}
var tokens := []
var at := 0
var problem := ""
var depth := 0
var matcher := RegEx.new()

func _init() -> void:
	matcher.compile("[A-ZŚ]+[0-9]*|[0-9]+(?:[.][0-9]+)?|[^\\s]")

static func cell_id(col: int,row: int) -> String:
	return COLS[col]+str(row+1)

static func position(ref: String) -> Vector2i:
	if ref.length()<2 or not ref.substr(1).is_valid_int():
		return Vector2i(-1,-1)
	var point := Vector2i(COLS.find(ref[0]),ref.substr(1).to_int()-1)
	if point.x<0 or point.y<0 or point.y>=ROWS:
		return Vector2i(-1,-1)
	return point

static func standard(raw: String) -> String:
	var result := raw.to_upper().replace(" ","").replace("ILE.LICZB(","COUNT(")
	for name in FUNCTIONS:
		result = result.replace(name+"(",FUNCTIONS[name]+"(")
	return result.replace(",",".").replace(";",",")

func value(ref: String) -> String:
	if ref in cache:
		return cache[ref]
	var raw: String = cells.get(ref,{}).get("text","")
	if not raw.begins_with("="):
		return raw
	if visiting.has(ref) or visiting.size()>32:
		return "#CYKL!"
	visiting[ref] = true
	var saved := [tokens,at,problem,depth]
	tokens = []
	at = 0
	depth = 0
	problem = ""
	for m in matcher.search_all(standard(raw.substr(1))):
		tokens.append(m.get_string())
	var result := expression()
	if not problem and (at!=tokens.size() or not is_finite(result)):
		problem = "#ARG!"
	var output := problem if problem else String.num(result,8).trim_suffix(".0")
	tokens = saved[0]
	at = saved[1]
	problem = saved[2]
	depth = saved[3]
	visiting.erase(ref)
	cache[ref] = output
	return output

func peek() -> String:
	return tokens[at] if at<tokens.size() else ""

func take() -> String:
	var token := peek()
	at += 1
	return token

func expression() -> float:
	var number := product()
	while not problem and peek() in ["+","-"]:
		var op := take()
		var right := product()
		number += right if op=="+" else -right
	return number

func product() -> float:
	var number := atom()
	while not problem and peek() in ["*","/"]:
		var op := take()
		var right := atom()
		if op=="/" and right==0:
			if not problem:
				problem = "#DZIEL/0!"
			return 0
		number = number*right if op=="*" else number/right
	return number

func numeric(ref: String,skip_text := false) -> float:
	var text := value(ref).replace(",",".")
	if text.begins_with("#"):
		problem = text
	elif text=="" or not text.is_valid_float():
		if skip_text:
			return NAN
		if text!="":
			problem = "#ARG!"
	return text.to_float()

func aggregate(name: String) -> float:
	var numbers := []
	while peek()!="" and not problem:
		if at+1<tokens.size() and tokens[at+1]==":":
			var first := position(take())
			take()
			var last := position(take())
			if first.x<0 or last.x<0:
				problem = "#ADR!"
				return 0
			for r in range(mini(first.y,last.y),maxi(first.y,last.y)+1):
				for c in range(mini(first.x,last.x),maxi(first.x,last.x)+1):
					var number := numeric(cell_id(c,r),true)
					if problem:
						return 0
					if not is_nan(number):
						numbers.append(number)
		else:
			numbers.append(expression())
		if peek()!=",":
			break
		take()
	if take()!=")" and not problem:
		problem = "#ARG!"
	if name=="COUNT":
		return numbers.size()
	if not numbers:
		if name=="AVERAGE":
			problem = "#DZIEL/0!"
		return 0
	if name=="MIN":
		return numbers.min()
	if name=="MAX":
		return numbers.max()
	var total := 0.0
	for number in numbers:
		total += number
	return total/numbers.size() if name=="AVERAGE" else total

func atom() -> float:
	if depth>16:
		problem = "#ARG!"
		return 0
	var sign_value := 1
	while peek() in ["+","-"]:
		if take()=="-":
			sign_value *= -1
	var token := take()
	var number := 0.0
	depth += 1
	if token=="(":
		number = expression()
		if take()!=")" and not problem:
			problem = "#ARG!"
	elif token in FUNCTIONS and peek()=="(":
		take()
		number = aggregate(FUNCTIONS[token])
	elif token.is_valid_float():
		number = token.to_float()
	elif position(token).x>=0:
		number = numeric(token)
	else:
		problem = "#NAZWA?"
	depth -= 1
	if peek()=="%":
		take()
		number /= 100.0
	return sign_value*number

func display(ref: String) -> String:
	var raw := value(ref)
	var number := raw.replace(",",".")
	if not number.is_valid_float():
		return raw
	match cells.get(ref,{}).get("format",0):
		1: return ("%.2f zł" % number.to_float()).replace(".",",")
		2: return ("%.1f%%" % (number.to_float()*100)).replace(".",",")
	return number.replace(".",",")

func as_text() -> String:
	var end := Vector2i.ZERO
	for ref in cells:
		var pos := position(ref)
		end.x = maxi(end.x,pos.x)
		end.y = maxi(end.y,pos.y)
	var lines := PackedStringArray()
	for r in end.y+1:
		var values := PackedStringArray()
		for c in end.x+1:
			values.append(display(cell_id(c,r)))
		lines.append("  |  ".join(values))
	return "\n".join(lines)
