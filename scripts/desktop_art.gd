extends Control
## Shared vector artwork for launchers, window titles and controls.
var ui: SubViewport
var unix: bool
var dark: bool
var ink: Color
var muted: Color
var paper: Color
var panel: Color
var rule: Color
var accent: Color
var tint: Color

func configure(view: SubViewport) -> void:
	ui = view
	unix = ui.unix
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	palette()

func palette() -> void:
	dark = ui.system.config.get("dark",ui.server or unix)
	ink = Color("eef3fc") if dark else Color("1d2b42")
	muted = Color("a8b7ce") if dark else Color("50627b")
	paper = Color("202438" if unix else "172338") if dark else Color("ffffff")
	panel = Color("16182a" if unix else "0e1a2e") if dark else Color("f0f4fa")
	rule = Color("373e55") if dark else Color("dae2ed")
	accent = Color("bd4b2d" if unix else "0964d7")
	tint = Color("ffac73" if unix else "81c8ff") if dark else accent

func box(rect: Rect2,c: Color,radius := 0,outline := Color.TRANSPARENT,shadow := 0) -> void:
	if radius==0 and outline.a==0 and shadow==0:
		draw_rect(rect,c)
		return
	var style := StyleBoxFlat.new()
	style.bg_color = c
	style.set_corner_radius_all(radius)
	if outline.a>0:
		style.set_border_width_all(1)
		style.border_color = outline
	if shadow>0:
		style.shadow_color = Color("00091d48")
		style.shadow_size = shadow
		style.shadow_offset = Vector2(0,shadow*0.35)
	draw_style_box(style,rect)

func label(x: float,y: float,text: String,font_size: int,color: Color,width := 300.0,heavy := false,align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var font: Font = ui.bold if heavy else ThemeDB.fallback_font
	while font_size>14 and font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>width:
		font_size -= 1
	draw_string(font,Vector2(roundf(x),roundf(y)),text,align,width,font_size,color)

func line(a: Vector2,b: Vector2,c: Color,w := 2.0) -> void:
	draw_line(a,b,c,w,true)

func icon(id: String,pos: Vector2,s: float) -> void:
	draw_set_transform(pos,0,Vector2.ONE*s/48.0)
	var white := Color.WHITE
	match id:
		"Start":
			if unix:
				for i in 3:
					draw_arc(Vector2.ZERO,15,i*TAU/3,i*TAU/3+1.78,24,Color("ffad75"),6,true)
			else:
				for i in 4:
					box(Rect2(-20+i%2*22,-20+floori(i/2.0)*22,19,19),Color(["3ecbff","1b90fb","167afa","185be0"][i]),3)
		"Kosz":
			box(Rect2(-16,-14,32,36),Color("b4d2ec"),5,Color("e7f7ff"))
			for x in [-9,0,9]: box(Rect2(x-2,-8,4,23),Color("5786ae"),2)
			box(Rect2(-20,-19,40,6),Color("f1f8ff"),2)
			box(Rect2(-8,-23,16,5),Color("d4ebff"),2)
		"Sprzęt":
			box(Rect2(-5,9,10,9),Color("8da5bf"),1)
			box(Rect2(-14,17,28,4),Color("e2efff"),2)
			box(Rect2(-23,-19,46,32),Color("e8f3ff"),4)
			box(Rect2(-20,-16,40,25),Color("1765da"),2)
			draw_colored_polygon(PackedVector2Array([Vector2(-20,9),Vector2(-20,-16),Vector2(20,-16)]),Color("4fc8ff"))
		"Word","Excel","ONLYOFFICE":
			var shade: Color = {"Word":Color("1854b6"),"Excel":Color("11724f"),"ONLYOFFICE":Color("d55428")}[id]
			box(Rect2(-19,-22,38,44),shade,6)
			box(Rect2(-13,-16,26,32),white,3)
			if id=="Excel":
				for i in 3:
					line(Vector2(-11,-9+i*8),Vector2(11,-9+i*8),shade,2)
				line(Vector2(2,-14),Vector2(2,14),shade,2)
			else:
				for i in 4:
					line(Vector2(-9,-10+i*6),Vector2(5 if i==3 else 9,-10+i*6),shade,2)
			box(Rect2(-24,-4,26,23),shade.darkened(0.13),4)
			draw_string(ThemeDB.fallback_font,Vector2(-24,14),"X" if id=="Excel" else ("O" if id=="ONLYOFFICE" else "W"),HORIZONTAL_ALIGNMENT_CENTER,26,17,white)
		"Czytnik PDF":
			box(Rect2(-18,-22,36,44),Color("cc3347"),5)
			box(Rect2(-13,-17,26,16),white,2)
			line(Vector2(-9,-12),Vector2(9,-12),Color("cc3347"),2)
			line(Vector2(-9,-7),Vector2(4,-7),Color("cc3347"),2)
			draw_string(ThemeDB.fallback_font,Vector2(-17,15),"PDF",HORIZONTAL_ALIGNMENT_CENTER,34,15,white)
		"Notatnik":
			box(Rect2(-18,-21,34,43),Color("2187e6"),4)
			box(Rect2(-15,-18,28,36),Color("f7fbff"),3)
			for i in 4:
				line(Vector2(-10,-8+i*6),Vector2(7,-8+i*6),Color("87badd"),1.7)
			line(Vector2(3,14),Vector2(20,-8),Color("dd8316"),7)
			line(Vector2(2,13),Vector2(19,-9),Color("ffcf63"),4)
		"Pliki":
			box(Rect2(-22,-17,20,20),Color("f39921"),4)
			box(Rect2(-22,-12,44,30),Color("f39921"),4)
			box(Rect2(-19,-8,38,19),Color("fff9e6"),2)
			box(Rect2(-22,-5,44,24),Color("ffcc45"),4)
			box(Rect2(-22,-5,44,4),Color("ffe07b"),2)
		"Instalator":
			box(Rect2(-21,-18,42,37),Color("c27b32"),5)
			box(Rect2(-21,-18,42,13),Color("efb966"),3)
			box(Rect2(-4,-18,8,14),Color("fff0bc"),1)
			draw_circle(Vector2(10,9),13,Color("128662"),true,-1,true)
			line(Vector2(10,1),Vector2(10,15),white,3)
			for side in [-1,1]:
				line(Vector2(10,16),Vector2(10+side*7,9),white,3)
		"Puls USB":
			box(Rect2(-10,-23,20,18),Color("b1c9de"),2)
			for side in [-1,1]:
				box(Rect2(side*5-2,-19,4,6),Color("435877"),1)
			box(Rect2(-15,-9,30,31),Color("0a8569"),6)
			box(Rect2(-15,-9,30,24),Color("18ba89"),5)
			line(Vector2(0,-4),Vector2(0,8),white,3)
			for side in [-1,1]:
				line(Vector2(0,9),Vector2(side*7,2),white,3)
		"ISO":
			draw_circle(Vector2.ZERO,21,Color("70b5ee"),true,-1,true)
			draw_arc(Vector2.ZERO,16,3.8,5.2,22,white,4,true)
			draw_circle(Vector2.ZERO,8,Color("184786"),true,-1,true)
			draw_circle(Vector2.ZERO,4,white,true,-1,true)
		"Przeglądarka":
			draw_circle(Vector2.ZERO,22,Color("157ce2"),true,-1,true)
			draw_circle(Vector2(2,-2),18,Color("1fb8db"),true,-1,true)
			draw_arc(Vector2.ZERO,19,0,TAU,48,white,2.4,true)
			for side in [-1,1]:
				draw_arc(Vector2(13*side,0),23,(-0.96 if side<0 else PI-0.96),(0.96 if side<0 else PI+0.96),32,white,2,true)
				line(Vector2(-17,7*side),Vector2(17,7*side),white,2)
		"Sieć":
			box(Rect2(-22,-22,44,44),Color("118578"),11)
			for i in 3:
				draw_arc(Vector2(0,11),7+i*6,PI*1.24,PI*1.76,28,white,3,true)
			draw_circle(Vector2(0,11),2.6,white)
		"Zadania":
			box(Rect2(-23,-20,46,40),Color("19a1ab"),6)
			box(Rect2(-19,-16,38,32),Color("103f60"),4)
			draw_polyline(PackedVector2Array([Vector2(-16,4),Vector2(-9,4),Vector2(-5,-10),Vector2(2,10),Vector2(7,-3),Vector2(10,4),Vector2(16,4)]),Color("77f1cf"),3,true)
		"Drukarki":
			box(Rect2(-15,-22,30,22),white,2)
			box(Rect2(-23,-10,46,25),Color("516b8b"),4)
			draw_circle(Vector2(15,-3),2.5,Color("65ffb0"))
			box(Rect2(-15,5,30,17),white,2)
			for i in 2:
				line(Vector2(-10,10+6*i),Vector2(10,10+6*i),Color("4674ad"),2)
		"MMC","Urządzenia":
			box(Rect2(-23,-19,46,38),Color("b1c9de"),4)
			box(Rect2(-20,-16,40,7),Color("1966ab"),2)
			box(Rect2(-19,-6,11,22),Color("466785"),1)
			box(Rect2(-5,-6,24,22),white,1)
			for i in 3:
				line(Vector2(-1,-1+i*6),Vector2(14,-1+i*6),Color("3585c5"),2)
		"Konta":
			for x in [-9,9]:
				var c := Color("218be0") if x<0 else Color("21b79a")
				draw_circle(Vector2(x,-8),9,c,true,-1,true)
				box(Rect2(x-12,3,24,16),c,7)
		"Zegar":
			draw_circle(Vector2.ZERO,22,Color("236eb3"),true,-1,true)
			draw_circle(Vector2.ZERO,17,white,true,-1,true)
			line(Vector2(0,-12),Vector2.ZERO,Color("22518c"),3)
			line(Vector2.ZERO,Vector2(9,4),Color("22518c"),3)
		"Ochrona":
			draw_colored_polygon(PackedVector2Array([Vector2(0,-22),Vector2(20,-15),Vector2(17,7),Vector2(0,23),Vector2(-17,7),Vector2(-20,-15)]),Color("2987d3"))
			line(Vector2(-9,-2),Vector2(-2,6),white,4)
			line(Vector2(-2,6),Vector2(11,-8),white,4)
		"Administracja":
			for i in 8:
				var axis := Vector2.RIGHT.rotated(i*TAU/8)
				line(axis*13,axis*22,Color("bed1e4"),8)
			draw_circle(Vector2.ZERO,18,Color("bed1e4"),true,-1,true)
			draw_circle(Vector2.ZERO,12,Color("506682"),true,-1,true)
			draw_circle(Vector2.ZERO,7,Color("63cbff"),true,-1,true)
		"Terminal","Konsola","PowerShell":
			box(Rect2(-23,-19,46,38),Color("155bbe" if id=="PowerShell" else "16223b"),6,Color("d4e5ff"))
			line(Vector2(-14,-7),Vector2(-6,0),Color("68f1ce"),3.6)
			line(Vector2(-6,0),Vector2(-14,7),Color("68f1ce"),3.6)
			line(Vector2(0,8),Vector2(13,8),white,3)
		"Pulpit zdalny":
			box(Rect2(-23,-20,42,30),white,4)
			box(Rect2(-20,-17,36,24),Color("1274c9"),2)
			box(Rect2(-9,-5,32,25),Color("123459"),4)
			box(Rect2(-6,-2,26,19),Color("27b8b2"),2)
			for i in [-1,1]:
				var p := Vector2(6+i*7,8)
				line(p,p+Vector2(-i*5,4),white,2)
				line(p,p+Vector2(-i*5,-4),white,2)
		"Role serwera":
			for i in 3:
				box(Rect2(-22,-21+i*15,44,12),Color("73a0ca"),3)
				box(Rect2(-18,-17+i*15,18,3),Color("16345a"),1)
				draw_circle(Vector2(14,-15+i*15),2.7,Color("87ffb5"))
		"Dziennik":
			box(Rect2(-18,-20,36,42),Color("ffba4a"),5)
			box(Rect2(-13,-15,26,32),white,2)
			box(Rect2(-9,-22,18,8),Color("a76a27"),3)
			for i in 3:
				line(Vector2(-8,-7+i*8),Vector2(8,-7+i*8),Color("bb8245"),2)
	draw_set_transform(Vector2.ZERO)

func power_symbol(p: Vector2,c: Color) -> void:
	draw_arc(p,9,-PI*0.30,PI*1.30,28,c,2.3,true)
	line(p-Vector2(0,12),p-Vector2(0,1),c,2.5)

func chip(r: Rect2, text: String, primary := false, enabled := true) -> void:
	var hot: bool = enabled and ui.pointer.visible and r.has_point(ui.pointer.position-global_position)
	var bg := accent if primary and enabled else panel
	box(r,bg.lightened(0.10) if hot else bg,6,tint if hot else rule)
	label(r.position.x+4,r.get_center().y+6,text,16,Color.WHITE if primary and enabled else (ink if enabled else muted),r.size.x-8,primary,HORIZONTAL_ALIGNMENT_CENTER)
