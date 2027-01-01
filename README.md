# Rally Unreal

Rally em 3D para Android, recriado na **Unreal Engine 5.9** a partir do [Rally Car](https://github.com/gulhermerockstar-lab/rally-car), que foi feito em Unity e não é alterado por este projeto.

> **Ainda não existe APK.** O código está escrito, mas não foi compilado na Unreal: falta uma máquina grande o bastante para compilar a engine. O que falta está em [docs/COMPILAR.md](docs/COMPILAR.md); o que foi e o que não foi testado, em [docs/TESTES.md](docs/TESTES.md).

## Como as partes se ligam

| Pasta | O que é |
|---|---|
| `Source/RallyCore` | Regras do jogo em C++ puro, testadas sem a Unreal |
| `Source/RallyUnreal` | O jogo: carro com Chaos Vehicles, corrida, cenário, interface, som |
| `Source/RallyEditor` | Transforma o conteúdo exportado em assets da Unreal |
| `Tools/Exporter` | Lê o jogo original e exporta carros, pistas, sons e texturas |
| `Tests` | Testes do núcleo e conferência do projeto |
| `Build` | Geração, assinatura e conferência do APK; preparo da máquina na nuvem |

Detalhes em [docs/ARQUITETURA.md](docs/ARQUITETURA.md).

## Testar sem a Unreal

Precisa de clang ou gcc, Python 3 e .NET 8:

```bash
bash Tools/Exporter/run.sh   # cria SourceArt/ e Content/Data/
bash Tests/run.sh
```

## Gerar o APK

Siga [docs/COMPILAR.md](docs/COMPILAR.md). Depois de preparada a máquina: **Actions > APK Android > Run workflow**. Com a versão preenchida, o arquivo `Rally-Unreal-Android.apk` sai em **Releases**.

## Licenças

Autores dos modelos, fotos e fonte: [CREDITOS.md](CREDITOS.md). A Unreal Engine não está neste repositório e não pode ser redistribuída.
