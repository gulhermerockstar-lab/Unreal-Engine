class_name Layers
extends RefCounted
## Máscaras de colisão (valor do bit, não o número da camada).

const WORLD := 1
const PLAYER := 2
const BOTS := 4
const PROPS := 8
const HITBOX := 16
const INTERACT := 32
const DEBRIS := 64
## O que uma bala acerta. Os corpos dos combatentes ficam de fora: valem as hitboxes.
const BULLET := WORLD | PROPS | HITBOX
const SIGHT := WORLD | PROPS
