class_name BotSpawner
extends RefCounted
## Cria bots prontos para jogar. opts: personality, weapon, name, follow (vira companheiro),
## model ("hostile_rifleman", "friendly_operator", "hostile_heavy"), hunt (procura o inimigo desde o início),
## auto_free (some da árvore depois de morto; para ondas sem renascimento).

const NAMES: Array[String] = ["Abutre", "Bigorna", "Cobre", "Dardo", "Estopim", "Farol", "Granito", "Hélice",
	"Ícaro", "Jararaca", "Lince", "Martelo", "Navalha", "Ônix", "Pardal", "Quilate", "Rastro", "Salitre",
	"Tição", "Urutu", "Vértice", "Xisto", "Zinco", "Brasa", "Carcará", "Falésia", "Grafite", "Prumo"]

static var _next_name := randi() % 28


static func spawn(world: Node3D, at: Transform3D, team: int, difficulty: int, opts := {}) -> Node3D:
	var bot := Bot.new()
	bot.hub = AiHub.of(world)
	bot.team = team
	bot.difficulty = clampi(difficulty, 0, 3)
	bot.display_name = opts.get("name", "")
	if bot.display_name == "":
		_next_name = (_next_name + 1) % NAMES.size()
		bot.display_name = NAMES[_next_name]
	bot.name = "Bot_%s" % bot.display_name.validate_node_name()
	bot.setup(opts)
	# A posição vale antes de entrar na árvore: nada é interpolado a partir da origem.
	bot.transform = world.global_transform.affine_inverse() * _upright(at)
	world.add_child(bot, true)
	return bot


static func _upright(at: Transform3D) -> Transform3D:
	var forward := -at.basis.z
	forward.y = 0.0
	if forward.length_squared() < 0.0001:
		forward = Vector3.FORWARD
	return Transform3D(Basis.looking_at(forward.normalized()), at.origin)
