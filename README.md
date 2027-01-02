# Zona Cinza

FPS em primeira pessoa numa siderúrgica abandonada, feito do zero em Godot 4.8. Roda em Windows, navegador e Android, e gera o projeto do Xcode para iOS.

![Combate no galpão](docs/img/combate.jpg)

## Jogar

1. Abra a pasta `game` no [Godot 4.8](https://godotengine.org/download) e aperte F5; ou
2. baixe um pacote pronto em **Actions → Compilação → Artifacts**.

Para compilar na sua máquina: `game/tools/build.sh windows web android`. O resultado sai em `build/`.

| Ação | Teclado e mouse | Controle |
|---|---|---|
| Andar, olhar | W A S D, mouse | analógicos |
| Correr, pular, agachar | Shift, Espaço, C | L3, A, B |
| Atirar, mirar, recarregar | botões do mouse, R | RT, LT, X |
| Granada, faca, usar | G, V, F | veja em Configurações |
| Inclinar | Q, E | direcional |

Todas as teclas mudam em **Configurações → Teclas**. No celular há joystick virtual e botões que se arrastam em **Configurações → Toque e HUD**.

## O que tem

- **Um mapa completo**: galpão com fornos e passarelas, escritórios de dois andares, galeria subterrânea, pátio de contêineres e trilhos.
- **Seis modos**: campanha com cinco missões, sobrevivência, mata-mata, mata-mata em equipes, exploração livre e treinamento.
- **Bots** que veem, ouvem, buscam cobertura, flanqueiam, lançam granadas e se comunicam, com sete temperamentos e quatro dificuldades.
- **Seis armas** com acessórios, camuflagens, recuo, penetração e queda de bala.
- **Seis perfis gráficos**, resolução dinâmica e progressão salva.

O que ficou de fora e por quê está em [docs/LIMITACOES.md](docs/LIMITACOES.md). Licenças em [docs/CREDITOS.md](docs/CREDITOS.md).

## Desenvolver

- `game/tests/run_all.sh` roda os testes sem janela.
- `game/tools/bake.sh industrial` refaz o mapa depois de mudar `game/world/maps/industrial_build.gd`.
- [docs/CONTRATOS.md](docs/CONTRATOS.md) descreve como os módulos se falam, e [PROGRESS.md](PROGRESS.md) o andamento.
- No GitHub, todo envio roda os testes. A compilação roda em `main`, em etiquetas `v*` e quando a mensagem do commit tem `[compilar]`.
