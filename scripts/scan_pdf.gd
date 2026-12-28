extends RefCounted
## A self-contained, one-page PDF 1.4 profile for simulated scanner output.
## All syntax is ASCII, so xref offsets are also byte offsets. ActualText
## preserves the Unicode original even for glyphs outside the base font.
const EXTRA := "ĄĆĘŁŃÓŚŹŻąćęłńóśźż–—•…€„”“’"
const GLYPHS := "/Aogonek /Cacute /Eogonek /Lslash /Nacute /Oacute /Sacute /Zacute /Zdotaccent /aogonek /cacute /eogonek /lslash /nacute /oacute /sacute /zacute /zdotaccent /endash /emdash /bullet /ellipsis /Euro /quotedblbase /quotedblright /quotedblleft /quoteright"
const PAINT := {"C":"1 0 0 0 k","M":"0 1 0 0 k","Y":"0 0 1 0 k","K":"0 0 0 1 k"}
const MARKER := "/ActualText <FEFF"

static func _swap(bytes: PackedByteArray) -> PackedByteArray:
	for i in range(0,bytes.size(),2):
		var first := bytes[i]
		bytes[i] = bytes[i+1]
		bytes[i+1] = first
	return bytes

static func _line(line: String) -> String:
	var data := PackedByteArray()
	for ch in line:
		var extra := EXTRA.find(ch)
		var code := ch.unicode_at(0)
		if extra>=0:
			code = 128+extra
		elif code<32 or (code>126 and code<160) or code>255:
			code = 63
		data.append(code)
	return "<"+data.hex_encode()+"> Tj\n"

static func encode(text: String,channels: String) -> PackedByteArray:
	var content: String = PAINT.get(channels,PAINT.K)+"\n"
	content += "/Span << "+MARKER+_swap(text.to_utf16_buffer()).hex_encode()+"> >> BDC\n"
	content += "BT\n/F1 12 Tf\n42 785 Td\n18 TL\n"
	for line in text.split("\n"):
		content += _line(line)+"T*\n"
	content += "ET\nEMC\n"
	if channels=="CMYK":
		for i in 4:
			content += PAINT["CMYK"[i]]+"\n%d 49 118 16 re f\n" % (42+i*127)
	var objects := [
		"<< /Type /Catalog /Pages 2 0 R >>",
		"<< /Type /Pages /Count 1 /Kids [3 0 R] >>",
		"<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Resources << /Font << /F1 4 0 R >> >> /Contents 5 0 R >>",
		"<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding << /Type /Encoding /BaseEncoding /WinAnsiEncoding /Differences [128 "+GLYPHS+"] >> >>",
		"<< /Length %d >>\nstream\n" % content.length()+content+"endstream"
	]
	var body := "%PDF-1.4\n%Vela "+channels+"\n"
	var count := objects.size()+1
	var xref := "xref\n0 %d\n0000000000 65535 f \n" % count
	for i in objects.size():
		xref += "%010d 00000 n \n" % body.length()
		body += "%d 0 obj\n" % (i+1)+objects[i]+"\nendobj\n"
	body += xref+"trailer\n<< /Size %d /Root 1 0 R >>\nstartxref\n%d\n" % [count,body.length()]+"%%EOF\n"
	return body.to_ascii_buffer()

static func create(name: String,page: Dictionary) -> Dictionary:
	return {"name":name,"kind":"pdf","data":encode(page.text,page.get("channels","K"))}

static func read(file: Dictionary) -> Dictionary:
	if file.get("kind")!="pdf" or not file.get("data") is PackedByteArray or file.data.size()>262144:
		return {}
	var src: String = file.data.get_string_from_ascii()
	if not src.begins_with("%PDF-1.4\n%Vela ") or not src.contains(MARKER):
		return {}
	var channels := src.get_slice("\n",1).trim_prefix("%Vela ")
	if channels!="CMYK" and channels not in PAINT:
		return {}
	var raw := src.get_slice(MARKER,1).get_slice(">",0)
	if raw.length()%4 or (raw!="" and not raw.is_valid_hex_number(false)):
		return {}
	var text := _swap(raw.hex_decode()).get_string_from_utf16()
	# This viewer only handles documents created by the in-game scanner.
	if encode(text,channels)!=file.data:
		return {}
	return {"text":text,"channels":channels}
