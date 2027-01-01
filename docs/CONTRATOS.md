# Contratos entre módulos

Godot 4.8, GDScript tipado, textos de tela em pt-BR. O projeto fica em `game/`.
Forward+ no desktop, Mobile no Android/iOS, Compatibility na Web: todo efeito precisa de saída digna nos três.

## Donos das pastas
| Pasta | Conteúdo |
|---|---|
| `core/` | fluxo, sinais, preferências, perfil, tipos comuns |
| `graphics/` | ambiente, perfis gráficos, pós-processamento, clima, partículas, materiais |
| `player/`, `weapons/` | jogador, câmera, braços, armas, balística |
| `ai/` | bots, percepção, esquadrão, adaptação |
| `world/` | mapas, portas, destruição, objetos físicos |
| `ui/`, `audio/`, `core/controls.gd` | menus, HUD, toque, som |
| `modes/`, `tests/`, `export_presets.cfg`, `.github/` | modos, testes, exportação |

## Combatente (jogador e bots), grupo `combatants`
`team: int` (0 jogador/aliados, 1 inimigos; no mata-mata cada um tem o seu), `alive: bool`,
`health: float`, `display_name: String`, `is_bot: bool`, `velocity`,
`take_damage(info: DamageInfo)`, `eye_position() -> Vector3`, `aim_point() -> Vector3` (peito), `respawn(at: Transform3D)`.
Ao morrer, quem morre emite `Events.combatant_died(self, info)`. Ao ser ferido, `Events.combatant_hit`.
O corpo fica na camada PLAYER ou BOTS; as hitboxes são `Area3D` na camada HITBOX com
`set_meta("combatant", dono)` e `set_meta("part", "head"|"torso"|"limb")`.

## Serviços
- `Ballistics.fire(shooter: Node3D, origin: Vector3, direction: Vector3, weapon: WeaponData) -> Dictionary` (weapons/ballistics.gd):
  um projétil; aplica dano, impulso, penetração, chama Fx e Sfx do impacto, emite `shot_fired` e `noise_made`. Devolve `{end, collider, hit, killed, headshot}`. Jogador e bots usam o mesmo. O espalhamento é de quem chama.
- `WeaponCatalog.get_weapon(id) -> WeaponData`, `WeaponCatalog.all()`, `WeaponCatalog.make_model(id) -> Node3D` (weapons/catalog.gd): modelo com a boca em Marker3D `Muzzle`, cano em -Z, origem na empunhadura, `GripL` na mão esquerda.
- `Fx.impact(position, normal, surface)`, `Fx.muzzle(node: Node3D, weapon)`, `Fx.tracer(from, to)`, `Fx.explosion(position, radius)`, `Fx.blood(position, direction)`, `Fx.debris(position, surface, amount)`, `Fx.warmup(parent)`. Tudo com pool.
- `Graphics.profile() -> Dictionary`, `Graphics.make_environment(preset: String) -> Node3D` (presets: "rain_dusk", "overcast", "night", "clear_day", "interior"), `Graphics.material(nome) -> Material` (PBR triplanar em metros: "concrete", "concrete_floor", "asphalt_wet", "brick", "plaster", "metal_painted", "metal_rust", "corrugated", "wood", "planks", "tiles", "dirt", "grass", "gravel", "glass", "rubber", "roof"...).
  As texturas saem de `assets/textures/<nome>/{albedo,normal,orm}.*` quando existem; sem elas, são geradas.
- `Sfx.play(nome, volume_db := 0.0, pitch := 1.0)` 2D, `Sfx.play_at(nome, position, volume_db := 0.0, pitch := 1.0)` 3D, `Sfx.footstep(position, surface, loud)`, `Sfx.shot(weapon, position, is_player)`, `Sfx.music(nome)`, `Sfx.ambience(nome)`, `Sfx.ui(nome)`.
  Nomes: impact_<superfície>, reload_out, reload_in, bolt, dry, hit, kill, hurt, door_open, door_close, glass_break, wood_break, metal_clang, explosion, thunder, land, jump, aim. Nome sem som só avisa uma vez, não falha.
- `Controls`: `look_delta() -> Vector2` (radianos já com sensibilidade, consome o acumulado de mouse, toque e giroscópio; o controle usa `get_process_delta_time`), `move_vector() -> Vector2` (x direita, y frente), `vibrate(weak, strong, seconds)`, `is_touch() -> bool`, `aim_assist_strength() -> float`, `capture(on)`.
  Ações do InputMap: move_forward move_back move_left move_right jump sprint crouch fire aim reload interact melee grenade next_weapon prev_weapon weapon_1 weapon_2 lean_left lean_right flashlight inspect pause scoreboard.
- `BotSpawner.spawn(world: Node3D, at: Transform3D, team: int, difficulty: int, opts := {}) -> Node3D` (ai/bot_spawner.gd); `opts`: personality, weapon, name, follow (Node3D, vira companheiro).
- Interativos: corpo na camada INTERACT (pode somar WORLD) com `interact(who)` e `prompt() -> String`.
- Quebráveis e objetos físicos: `take_damage(info)`.

## Modelos
`Assets.model(nome) -> Node3D` (core/assets.gd) devolve `assets/models/<nome>.glb`, ou null se não existe. Com null, o módulo usa a malha detalhada que ele monta em código.
Os modelos vêm do Pagespool.
