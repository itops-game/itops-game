extends "res://scripts/desktop_window.gd"
## This wizard is started by opening a package on mounted media.
var source := {}
var pin := true

func pin_rect() -> Rect2:
	return Rect2(40,311,size.x-80,55)

func install_rect() -> Rect2:
	return Rect2(size.x-237,size.y-112,196,48)

func cancel_rect() -> Rect2:
	return Rect2(size.x-404,size.y-112,151,48)

func _draw() -> void:
	_chrome()
	if session.job:
		_transfer()
		return
	if not source:
		return
	var product: String = Session.Software.PRODUCTS[source.package].name
	icon(product,Vector2(85,123),75)
	label(152,121,Session.Software.label(source.package),31,ink,size.x-212,true)
	label(153,154,"Kreator instalacji   /   "+session.image.name+"   /   "+Session.Software.size_text(source.package),18,muted,size.x-212)
	line(Vector2(40,187),Vector2(size.x-40,187),rule,1)
	label(42,231,"Lokalizacja programu",18,muted,242)
	label(290,231,"/opt/"+product.to_lower().replace(" ","-") if unix else "C:\\Program Files\\"+product,19,ink,size.x-335,true)
	label(42,274,"Pakiet instalacyjny",18,muted,242)
	label(290,274,Session.Files.path(ui.host,source).right(58),17,ink,size.x-335)
	box(pin_rect(),panel,8,rule)
	label(60,345,"Utwórz skrót na pulpicie",18,ink,size.x-200,true)
	_switch(Vector2(size.x-90,338),pin)
	chip(cancel_rect(),"Anuluj")
	chip(install_rect(),"Zainstaluj",true)
	_footer(session.message if session.message!="" else "Enter    Zainstaluj     •     Spacja    Zmień opcję skrótu     •     F4    Zamknij")

func activate(p: Vector2) -> void:
	if session.job:
		super.activate(p)
		return
	if pin_rect().has_point(p):
		pin = not pin
	elif cancel_rect().has_point(p):
		shell.hide_app(id,true)
		return
	elif install_rect().has_point(p):
		session.install_package(source,pin)
	changed()

func key(event: InputEventKey) -> void:
	if session.job:
		super.key(event)
	elif not event.echo:
		if event.keycode in [KEY_ENTER,KEY_KP_ENTER]:
			activate(install_rect().get_center())
		elif event.keycode==KEY_SPACE:
			activate(pin_rect().get_center())
