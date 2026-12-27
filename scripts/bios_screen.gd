extends Control
## Draw the same 1280 × 720 framebuffer for the physical screen and keyboard view.
const PALETTES := {
	"Deltor":["f5f8fc","ffffff","102841","546a83","005db6","d9e5f1","082d53"],
	"Havron":["edf4f3","ffffff","15353b","486869","007669","cee3df","084944"],
	"Velqiron":["0a1121","111f36","e1edff","9eb7d3","4cb8ff","233755","112c53"],
	"Orvexa":["151219","241d24","fff2e4","c9ada2","ff9856","433136","3a2521"],
	"RackBlue":["c5cede","edf1f8","0a235c","3d506e","14388c","b3c0d8","0b2064"],
	"RackGreen":["061214","0b2021","d1f6e5","87b5ae","6cf5ba","1f433c","0b3830"]
}
const HELP := [
	"Dane odczytane podczas ostatniego testu POST.",
	"Lista obsadzonych gniazd procesorów i modułów DIMM.",
	"Dyski wykryte przez UEFI. Wybierz dysk lub USB w zakładce Rozruch.",
	"Widoczne są tylko zamontowane karty rozszerzeń.",
	"Nowe ustawienia zostaną zastosowane po zapisaniu i restarcie.",
	"Po wyjęciu wybranego dysku UEFI użyje pierwszego dostępnego nośnika.",
	"Historia POST z bieżącej sesji. Najnowszy test znajduje się na górze.",
	"Potwierdź wybraną operację klawiszem Enter."
]
var b: Node
var bg: Color
var panel: Color
var ink: Color
var muted: Color
var accent: Color
var rule: Color
var header: Color
var contrast: Color
var side: bool
var bold := FontVariation.new()

func _ready() -> void:
	b = get_parent()
	bold.base_font = ThemeDB.fallback_font
	bold.variation_embolden = 0.8
	var theme_id: String = b.brand
	if b.server:
		theme_id = "RackBlue" if b.brand=="Velqiron" else "RackGreen"
	var colors: Array = PALETTES[theme_id]
	bg = Color(colors[0])
	panel = Color(colors[1])
	ink = Color(colors[2])
	muted = Color(colors[3])
	accent = Color(colors[4])
	rule = Color(colors[5])
	header = Color(colors[6])
	contrast = bg if bg.get_luminance()<0.5 else Color.WHITE
	side = b.brand in ["Orvexa","Deltor"]

func box(x: float, y: float, w: float, h: float, c: Color) -> void:
	draw_rect(Rect2(x,y,w,h),c)

func txt(x: float, y: float, value: String, height: int, color: Color, strong := false, width := -1, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var font: Font = bold if strong else ThemeDB.fallback_font
	if width>0:
		while height>14 and font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,height).x>width:
			height -= 1
	draw_string(font,Vector2(x,y),value,align,width,height,color)

func middle(y: float, value: String, height: int, c: Color, strong := false) -> void:
	txt(40,y,value,height,c,strong,1200,HORIZONTAL_ALIGNMENT_CENTER)

func logo(x: float, y: float, scale_by: float, c: Color) -> void:
	draw_set_transform(Vector2(x,y),0,Vector2.ONE*scale_by)
	match b.brand:
		"Deltor":
			draw_colored_polygon(PackedVector2Array([Vector2(0,-29),Vector2(31,21),Vector2(-30,21),Vector2(-23,10),Vector2(11,10),Vector2(0,-8),Vector2(-7,4),Vector2(-20,4)]),c)
		"Havron":
			for i in 3:
				var p := -25+i*18
				draw_line(Vector2(p,-2 if i==1 else 24),Vector2(p+13,5 if i==1 else -24),c,11,true)
		"Velqiron":
			for i in [0,1]:
				var z: int = i*18
				draw_polyline(PackedVector2Array([Vector2(-28,-28+z),Vector2(0,1+z),Vector2(28,-28+z)]),c,10,true)
		"Orvexa":
			draw_arc(Vector2.ZERO,23,0.2,TAU-0.7,48,c,10,true)
			draw_line(Vector2(-4,10),Vector2(30,-23),c,8,true)
	draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	if not b.setup:
		_splash()
		return
	box(0,0,1280,720,bg)
	if b.server:
		_rack_header()
	else:
		_desktop_header()
	if b.password_step!="":
		_password()
		return
	_menu()
	_rows()
	_footer()
	if b.dialog!="":
		_confirm()

func _splash() -> void:
	var glow := Color("58bdff") if b.brand=="Deltor" else (Color("50e5cb") if b.brand=="Havron" else accent)
	if b.server and b.brand=="Velqiron":
		glow = Color("7ca6ff")
	box(0,0,1280,720,Color("060a10"))
	if b.draft.logo:
		logo(640,170,2.1,glow)
		middle(324,b.brand.to_upper(),76,Color.WHITE,true)
		middle(387,b.model,36,glow,true)
		middle(436,("SERVER FIRMWARE" if b.server else "UEFI FIRMWARE")+"    /    POST OK",18,Color("97abba"))
	else:
		logo(82,88,1.1,glow)
		txt(146,103,b.model,42,Color.WHITE,true)
		var info := ["UEFI     /     POST OK", b.cpu(), b.ram(), "Wykryte dyski    %d" % b.drives.size(), "Porty sieciowe    %d" % b.unit.lan_port_count()]
		for i in info.size():
			txt(62,192+i*54,info[i],26,glow if i==0 else Color.WHITE)
	middle(514,"Rozruch    /    "+b.boot_disk(),20,Color("b6cadc"))
	middle(577,"[ %s ]    Wejdź do BIOS     •     %d s" % [b.key_label,ceili(b.remaining)],30,Color.WHITE,true)
	box(384,606,512,4,Color("233442"))
	box(384,606,512*ceili(b.remaining)/float(b.draft.delay),4,glow)

func _rack_header() -> void:
	box(0,0,1280,76,header)
	if side:
		txt(30,48,">_   ORVEXA   /   RACK MANAGEMENT",25,accent,true)
		txt(538,48,b.model,22,Color.WHITE)
	else:
		txt(26,48,"VELQIRON    |    SERVER SETUP UTILITY",26,Color.WHITE,true)
		txt(602,48,b.model,23,Color.WHITE)
	txt(913,46,"UEFI   2.40     •     POST OK",19,Color.WHITE,true,332,HORIZONTAL_ALIGNMENT_RIGHT)
	box(0,73,1280,3,accent)

func _desktop_header() -> void:
	box(0,0,1280,90,header)
	logo(54,46,0.84,Color.WHITE)
	txt(100,56,b.brand.to_upper(),31,Color.WHITE,true)
	var suite: String = {"Havron":"Computer Setup","Deltor":"System BIOS","Velqiron":"UEFI   /   Advanced Mode","Orvexa":"UEFI   /   Control Center"}[b.brand]
	txt(325,55,suite,23,Color.WHITE)
	txt(765,54,b.model+"    /    UEFI  1.18",21,Color.WHITE,true,474,HORIZONTAL_ALIGNMENT_RIGHT)
	if b.brand=="Velqiron":
		for i in 8:
			draw_line(Vector2(685+i*12,68),Vector2(716+i*12,21),accent,4,true)

func _menu() -> void:
	var top := 76 if b.server else 90
	if side:
		box(0,top,268,580,panel)
		box(266,top,2,580,rule)
		for i in b.tabs.size():
			var y: int = top+17+i*(50 if b.server else 54)
			var active: bool = b.page==i
			if active:
				box(12,y,243,48,accent)
			txt(26,y+34,"%02d" % (i+1),16,contrast if active else muted)
			txt(65,y+35,b.tabs[i],20,contrast if active else ink,active)
		txt(29,620,"SERWER   /   UEFI" if b.server else "PC   /   UEFI",16,muted,true)
	else:
		box(0,top,1280,56,panel)
		var space := floori(1260.0/b.tabs.size())
		for i in b.tabs.size():
			var x: int = 10+i*space
			var active: bool = b.page==i
			if active:
				box(x,top,space,56,accent)
			txt(x,top+36,b.tabs[i],17,contrast if active else ink,active,space,HORIZONTAL_ALIGNMENT_CENTER)
		box(0,top+56,1280,2,rule)

func _rows() -> void:
	var x := 296 if side else 38
	var w := 1242-x
	var top := 161 if side else 211
	var count: int = b.rows.size()
	var visible_rows := 9 if side else 8
	var start := (int(b.row)/visible_rows)*visible_rows
	txt(x,top-20,b.tabs[b.page],30,ink,true)
	var right := "%02d / %02d" % [b.row+1,count]
	if b.draft!=b.DEFAULTS.merged(b.unit.bios_settings,true):
		right = "Niezapisane zmiany      "+right
	txt(x+290,top-22,right,17,muted,true,w-290,HORIZONTAL_ALIGNMENT_RIGHT)
	var height := 47 if side else 46
	var split := 350 if side else 418
	for i in range(start,mini(count,start+visible_rows)):
		var data: Array = b.rows[i]
		var y := top+(i-start)*height
		var active: bool = b.row==i
		var editable: bool = data[2]!=""
		box(x,y,w,height-1,accent if active else panel)
		if not active:
			box(x,y+height-1,w,1,rule)
		txt(x+18,y+31,data[0],20,contrast if active else ink,active,split-32)
		var val: String = data[1]
		if editable and b.options.has(data[2]):
			val = "‹   "+val+"   ›"
		txt(x+split,y+31,val,20,contrast if active else (accent if editable else muted),editable,w-split-16)
	var help: String = HELP[7 if b.tabs[b.page]=="Wyjście" else mini(7,b.page)]
	if b.tabs[b.page]=="Ochrona":
		help = "Enter zmienia hasło. F10 zapisuje zmiany. Przywrócenie ustawień domyślnych zachowuje hasło."
	elif b.tabs[b.page]=="USB":
		help = "Blokada portu obejmuje rozruch i urządzenia USB w systemie. BIOS nadal obsługuje klawiaturę."
	elif b.tabs[b.page]=="PCIe":
		help = "Przełącznik LAN w ustawieniach urządzeń ma pierwszeństwo przed ustawieniami poszczególnych kart."
	txt(x,622,help,18,muted,false,w)
	if count>visible_rows:
		txt(x,595,"↑ ↓    Kolejne pozycje",15,accent,true,w,HORIZONTAL_ALIGNMENT_RIGHT)

func _footer() -> void:
	box(0,652,1280,68,header)
	middle(694,"← →   Karta      ↑ ↓   Pozycja      Enter / ±   Zmień      F9   Domyślne      F10   Zapisz      Esc   Wyjdź",20,Color.WHITE,true)

func _confirm() -> void:
	box(0,0,1280,720,Color("010812b8"))
	box(274,239,732,242,panel)
	box(274,239,732,6,accent)
	var question: String = {"save":"Zapisać ustawienia i uruchomić ponownie?", "discard":"Wyjść bez zapisywania zmian?", "defaults":"Przywrócić ustawienia domyślne?"}[b.dialog]
	middle(308,b.model+"     /     UEFI",19,muted,true)
	middle(361,question,25,ink,true)
	middle(431,"[ Enter ]   Potwierdź             [ Esc ]   Anuluj",21,accent,true)

func _password() -> void:
	var titles := {"unlock":"Podaj hasło administratora BIOS","current":"Podaj obecne hasło","remove":"Potwierdź usunięcie obecnym hasłem","new":"Ustaw hasło administratora BIOS","confirm":"Powtórz nowe hasło"}
	box(266,183,748,355,panel)
	box(266,183,748,6,accent)
	middle(239,b.model+"    /    UEFI",18,muted,true)
	middle(294,titles[b.password_step],25,ink,true)
	box(348,322,584,57,bg)
	middle(358,"•".repeat(b.typed.length())+"▏",23,ink,true)
	middle(421,b.warning_text if b.warning_text else "Użyj fikcyjnego hasła do gry   •   4–32 znaki",18,muted)
	middle(489,"Enter   Potwierdź          Esc   "+("Uruchom system" if b.password_step=="unlock" else "Anuluj"),19,accent,true)
