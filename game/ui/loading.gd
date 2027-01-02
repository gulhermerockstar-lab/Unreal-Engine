extends CanvasLayer
## Carregamento: nome do lugar, dica e barra que acompanha o trabalho real.

const TIPS := ["Agachado, seus passos quase não se ouvem.", "Concreto segura bala; madeira e reboco, nem sempre.", "Os tambores vermelhos explodem. Os outros, não.",
	"Inclinar o corpo mostra menos de você que sair da cobertura.", "Ficar muito tempo no mesmo canto atrai granadas.", "A galeria subterrânea liga o galpão ao pátio.",
	"Quem recarrega faz barulho. Escute.", "Atirar nas lâmpadas deixa o lugar mais escuro para todos."]

var _bar: ProgressBar
var _words: Label


func _ready() -> void:
	layer = 50
	var root := Control.new()
	root.theme = UiKit.theme()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var back := ColorRect.new()
	back.color = Color(0.02, 0.022, 0.025)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(back)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 90)
	root.add_child(margin)
	var column := UiKit.box(true, 12)
	column.alignment = BoxContainer.ALIGNMENT_END
	column.add_child(UiKit.text(Game.MAPS[Game.config.map].name, 84, UiKit.INK, true))
	column.add_child(UiKit.text(Game.MODES[Game.config.mode].name, 32, UiKit.MARK, true))
	column.add_child(UiKit.prose(TIPS.pick_random(), 900, 25))
	_bar = UiKit.bar(0.0, 400, 6)
	column.add_child(_bar)
	_words = UiKit.text("Carregando", 21, UiKit.DIM)
	column.add_child(_words)
	margin.add_child(column)
	Sfx.music("")
	Events.loading_progress.connect(func(ratio: float, text: String) -> void:
		_bar.value = maxf(_bar.value, ratio)
		if text != "":
			_words.text = text)
