class_name DishwareSection
extends RefCounted
## En la cocina y en la vitrina se ve la misma reserva de servicio.

static func build(ui: ComputerScreen) -> void:
	var sim := Game.sim
	var v := sim.dishware
	if v.cfg.is_empty():
		return
	ui._card("Vajilla y lavado", "Al recoger, el personal lava a mano o carga una máquina. Las bandejas cuentan como piezas en uso.", "broom")
	if ui.at_bar():
		ui._card_action("Ver lavavasos", "hammer", ui._go_build.bind("equipo"))
	else:
		ui._card_action("Ver lavavajillas", "hammer", ui._go_build.bind("cocina"))
	if v.blocked():
		ui._line("Hay comandas listas sin vajilla limpia. El personal dará prioridad al lavado.", 21, ComputerScreen.WARN)
	_pieces(ui, "vasos", "Vasos y tazas")
	_pieces(ui, "platos", "Platos y cuencos")
	for station in v.stations():
		var spec: Dictionary = v.cfg.equipos[station.tipo]
		var pace := "%d piezas por tanda" % spec.cesta
		if spec.has("ciclo"):
			pace = "%d %s en %s min" % [spec.cesta, "vasos" if spec.get("solo_vasos", false) else "piezas", str(spec.ciclo).replace(".", ",")]
		else:
			pace += " · %d s por pieza" % roundi(60.0 * float(spec.por_pieza))
		ui._line("%s · %s · %s" % [station.nombre, pace, v.status(station)], 19, ComputerScreen.DIM)
	for name in v.inaccessible:
		ui._line("%s sin acceso. Deja una casilla libre al lado." % name, 19, ComputerScreen.WARN)
	var stats := sim.day_stats
	ui._line("Hoy · %d piezas lavadas · %s € de suministros · %s min de espera por vajilla" % [
			stats.piezas_lavadas, ui._euros(stats.coste_lavado), ("%.1f" % stats.minutos_sin_vajilla).replace(".", ",")], 19, ComputerScreen.MUTED)


static func _pieces(ui: ComputerScreen, kind: String, title: String) -> void:
	var v := Game.sim.dishware
	var row := ui._row(8)
	var stock := VBoxContainer.new()
	stock.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(stock)
	stock.add_child(ui._label("%s · %d de %d limpios" % [title, v.clean(kind), v.capacity(kind)],
			22, ComputerScreen.GOOD if v.clean(kind) > 0 else ComputerScreen.WARN))
	stock.add_child(ui._label("%d en uso · %d sucios · %d en lavado" % [
			v.in_use(kind), v.dirty(kind), v.washing(kind)], 19, ComputerScreen.DIM))
	var pack: Dictionary = v.cfg[kind]
	var button := ui._button("Comprar %d · %d €" % [pack.lote, pack.precio], "secundario", func():
		var reason := v.buy_pack(kind)
		if reason != "":
			ui._notify(reason, ComputerScreen.WARN)
		else:
			ui._notify("Has comprado %d %s" % [pack.lote, kind])
			ui._show("cocina"), Vector2(210, 54), 20)
	button.disabled = Game.sim.finances.money < pack.precio
	row.add_child(button)
