extends RefCounted
## Rasterize the original vector wallpapers once, then share them across hosts.
static var textures := {}

static func get_texture(theme: int) -> Texture2D:
	if not textures.has(theme):
		var artwork := '<svg xmlns="http://www.w3.org/2000/svg" width="1280" height="720">'
		artwork += _mountains(theme==3) if theme%2==1 else _waves(theme==2)
		var image := Image.new()
		if image.load_svg_from_string(artwork+"</svg>")!=OK:
			push_error("Desktop wallpaper could not be rasterized")
			return null
		textures[theme] = ImageTexture.create_from_image(image)
	return textures[theme]

static func _gradient(id: int, colors: Array, axis := 'x1="0%" y1="0%" x2="100%" y2="100%"') -> String:
	var svg := '<linearGradient id="g%d" %s>' % [id,axis]
	for i in colors.size():
		svg += '<stop offset="%d%%" stop-color="#%s"/>' % [roundi(100.0*i/(colors.size()-1)),colors[i]]
	return svg+"</linearGradient>"

static func _waves(night: bool) -> String:
	var palettes := [
		["071844","173d99","55bcf9","b2f6ff"],
		["1942ae","387cf8","80f9ff","4436df"],
		["101d76","2455e0","55dbff","bfeffe"],
		["111467","3333c0","8275ff","ffc3fb"],
		["130f56","3627a2","9560fc","f1bbfa"],
		["071533","154fc8","46d4fc","a1fff6"],
		["0b194b","172494","523af6","c88ff9"],
		["040c37","0c347e","2659c9","45bbee"]
	]
	var svg := "<defs>"
	for i in palettes.size():
		var colors: Array = palettes[i].duplicate()
		if night:
			for j in colors.size():
				var c := Color(colors[j])
				colors[j] = Color(c.r*0.24,c.g*0.76+c.b*0.14,c.b*0.70).to_html(false)
		svg += _gradient(i,colors,'x1="15%" y1="70%" x2="90%" y2="0%"')
	svg += '</defs><rect width="1280" height="720" fill="url(#g0)"/>'
	# Swept overlapping shapes with a fine, luminous seam along each fold.
	var paths := [
		"M-20 240 C570 700 790 -185 1370 128",
		"M-20 390 C540 655 910 -130 1330 198",
		"M-20 455 C490 732 1020 -200 1380 249",
		"M-20 344 C410 82 599 957 1320 107",
		"M-20 294 C503 174 535 1118 1340 167",
		"M-20 328 C404 190 631 1090 1360 308",
		"M-20 498 C470 248 749 1086 1360 382"
	]
	for i in paths.size():
		var path: String = paths[i]
		svg += '<path d="%s L1380 1020 H-20 Z" fill="url(#g%d)"/>' % [path,i+1]
		for j in 17:
			var offset := j*j*0.6
			svg += '<path d="%s" transform="translate(0 %.1f)" stroke="#d6faff" stroke-opacity="%.3f" stroke-width="%.1f" fill="none"/>' % [path,offset,0.44 if j==0 else 0.095-j*0.004,1.8 if j==0 else 0.72]
	return svg

static func _mountains(night: bool) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2468
	var sky := ["100f36","3f266a","8d4984","ed7a7c","ffc990"] if not night else ["040b24","192050","354887","656ab3","b2bcfd"]
	var shades := ["a75577","803e72","573162","372451","211a3a","14112c"] if not night else ["484682","323770","232c5c","1e2048","121933","0b0f24"]
	var svg := "<defs>"+_gradient(0,sky,'x2="0%" y2="76%"')+"</defs>"
	svg += '<rect width="1280" height="720" fill="url(#g0)"/>'
	for i in 190:
		svg += '<circle cx="%d" cy="%d" r="%.1f" fill="#ffffff" opacity="%.2f"/>' % [rng.randi_range(0,1280),rng.randi_range(0,340),rng.randf_range(0.35,1.5),rng.randf_range(0.2,0.85)]
	var sun := "#dcefff" if night else "#ffedc1"
	for i in 20:
		svg += '<circle cx="888" cy="275" r="%d" fill="%s" opacity="0.017"/>' % [90+i*7,sun]
	svg += '<circle cx="888" cy="275" r="88" fill="%s"/>' % sun
	for i in 6:
		var y := 345.0+i*55.0
		var path := "M-3 720 "
		var trees := ""
		var noise := 0.0
		for x in range(-3,1288,5):
			noise = noise*0.87+rng.randf_range(-4,4)
			var h := y+cos(x*0.005+i*1.7)*63.0+sin(x*0.014-i)*16.0+noise
			path += "L%d %d " % [x,int(h)]
			if i>=3:
				var tall := rng.randf_range(6,15)*(i-2)
				if i==5 and (x>1050 or x<300):
					tall *= 2.4
				trees += '<path transform="translate(%d %d) scale(%.3f)" d="M0 -100 L-10 -64 L-5 -68 L-15 -39 L-9 -44 L-21 -10 L-5 -14 L-5 10 H5 V-14 L21 -10 L9 -44 L15 -39 L5 -68 L10 -64 Z"/>' % [x,int(h)+6,tall/100.0]
		svg += '<g fill="#%s"><path d="%s L1290 720 Z"/>%s</g>' % [shades[i],path,trees]
	return svg
