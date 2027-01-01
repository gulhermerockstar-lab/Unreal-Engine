# Como gerar o APK

Dá para fazer tudo pelo navegador do celular (use o modo "site para computador"). Nenhum computador seu é necessário, mas é preciso **alugar por algumas horas uma máquina na nuvem**.

## Por que não sai só com o GitHub

- A engine é privada. Este projeto usa o **seu fork**, `gulhermerockstar-lab/UnrealEngine`, sempre no commit `57158df66100894d30bfab1ef1050c8ca62b4707` (versão 5.9.0).
- As imagens oficiais em Docker não servem: a receita delas (`Engine/Extras/Containers/Dockerfiles/linux`) usa `HostPlatformOnly=true` sem `WithAndroid=true`, e assim o Android fica de fora.
- As máquinas comuns do GitHub Actions têm pouco disco e limite de 6 horas por tarefa. Só a fonte com as dependências já ocupa mais de 50 GB, antes de compilar.

## O que falta

| # | O quê | Onde | Custo |
|---|---|---|---|
| 1 | Conta Epic ligada ao GitHub, convite aceito e fork da engine | epicgames.com, GitHub | grátis (**já feito**) |
| 2 | Token do GitHub que leia o seu fork da engine | GitHub | grátis |
| 3 | Chave de assinatura e 3 segredos | VM e GitHub | grátis |
| 4 | Máquina Ubuntu na nuvem | Google Cloud, AWS, Azure, Hetzner… | **pago por hora** |
| 5 | Variável `UE_RUNNER` | GitHub | grátis |

### 1. Liberar a Unreal

1. Crie ou abra sua conta em [epicgames.com](https://www.epicgames.com) e aceite o contrato da Unreal Engine.
2. Na conta, abra **Apps and Accounts** (Apps e contas), escolha **GitHub** e autorize.
3. A Epic manda um e-mail convidando para a organização **EpicGames** no GitHub. **Aceite o convite**; ele vence em alguns dias.
4. Confirme: [github.com/EpicGames/UnrealEngine](https://github.com/EpicGames/UnrealEngine) deve abrir. Erro 404 quer dizer que ainda não foi liberado.

### 2. Token para baixar a engine

Se você saiu da organização EpicGames no GitHub, seu fork some: mantenha-se nela.

1. GitHub > foto do perfil > **Settings > Developer settings > Personal access tokens > Fine-grained tokens > Generate new token**.
2. **Repository access > Only select repositories > UnrealEngine**. Em **Permissions > Contents**, marque **Read-only**. Validade: 7 dias.
3. Se o script responder que o token não lê o fork, crie um **Tokens (classic)** só com **repo**. Esse dá acesso a todos os seus repositórios; por isso é a segunda opção.

Digite o token apenas na pergunta do script, não mande em conversa nem guarde em arquivo, e **apague-o** depois do download.

### 4. Máquina na nuvem

Ubuntu 22.04 ou 24.04, x86_64. Tamanho sugerido: **16 a 32 núcleos, 64 GB de memória, disco SSD de 500 GB**. Não precisa de placa de vídeo.

| Conta do disco | Tamanho | Origem |
|---|---|---|
| Fonte da engine, com o histórico mínimo | 9 GB | medido |
| Dependências (`Commit.gitdeps.xml`), tudo | 93 GB (33 GB baixados) | somado do arquivo |
| Dependências com os cortes do script | 45 GB (14 GB baixados) | somado do arquivo e simulado |
| Arquivos compilados, Android SDK, cozimento | 150 GB ou mais | **estimativa** |

Tempos, também **estimativas não medidas**: de 3 a 10 horas na primeira vez, porque a parte Android da engine é compilada no primeiro APK, e de 1 a 3 horas nas seguintes. Veja o preço por hora no provedor antes de criar e ative um alerta de gastos. **Desligue a máquina quando terminar**; o disco continua sendo cobrado até ser apagado.

Abra o terminal da máquina pelo navegador (no Google Cloud, botão **SSH**) e rode, como usuário comum:

```bash
sudo apt-get update && sudo apt-get install -y git tmux
git clone https://github.com/gulhermerockstar-lab/rally-unreal
tmux new -s rally          # continua rodando se o celular desconectar; para voltar: tmux attach -t rally
bash rally-unreal/Build/nuvem/preparar-vm.sh
```

O script instala JDK 21, Android SDK 36, build-tools 36.0.0 e NDK r27c, baixa e compila a Unreal 5.9, pede o código do runner e fica esperando.

Opções:

- **Já tem uma Unreal 5.9 com Android na máquina?** `UE_ROOT=/pasta/da/engine bash …/preparar-vm.sh`.
- **`MODO=fonte`** (padrão) compila as ferramentas e o editor com os plugins usados, e o Android junto com o jogo. É o caminho mais curto.
- **`MODO=instalada`** gera a engine "instalada" com Android. No Linux isso é previsto pela própria Epic: em `InstalledEngineBuild.xml`, o passo **Make Installed Build Linux** inclui o alvo Android quando `WithAndroid=true` (com `HostPlatformOnly=true` o padrão é `false`). Compila todos os módulos, para `arm64` e `x64`, então gasta bem mais disco e horas; só compensa se for usar a engine em vários projetos.

### 3. Chave de assinatura

Em outra janela da mesma máquina: `bash rally-unreal/Build/criar-chave.sh`. Ele diz o que copiar para **Settings > Secrets and variables > Actions > Secrets** do repositório:

- `ANDROID_KEYSTORE_BASE64`
- `ANDROID_KEYSTORE_PASSWORD`
- `ANDROID_KEY_ALIAS`

Guarde a chave e a senha. Sem elas não há como atualizar o jogo já instalado.

### 5. Ligar o fluxo

No repositório, **Settings > Secrets and variables > Actions > Variables**: crie `UE_RUNNER` com o valor `unreal-android`.

Depois, **Actions > APK Android > Run workflow**. Deixe a versão vazia na primeira vez, para só gerar. Quando funcionar, rode de novo com `v0.1.0` para publicar.

O fluxo para com erro explicado se faltar algo, e recusa o APK que não tiver ARM64, a biblioteca da engine, os dados do jogo ou a assinatura certa. Se a máquina estiver desligada, a tarefa **Compilar com a Unreal** fica esperando na fila (até 24 h): cancele.

## Espere erros na primeira compilação

Este código nunca passou pelo compilador da Unreal. É provável que a primeira execução pare em erros de C++. Eles aparecem em **Compilar com a Unreal**; mande o texto para o Claude corrigir e rode de novo. Só a primeira compilação da engine é demorada.

## Segurança

- **Runner próprio em repositório público:** o GitHub desaconselha, porque código enviado por estranhos pode rodar na máquina. Aqui o fluxo só roda por você (**Run workflow** ou tag `v*`), nunca em `pull_request`, e o runner atende uma execução e se desliga. Mais seguro: deixe o repositório **privado** enquanto compila. Em **Settings > Actions > General**, exija aprovação para colaboradores externos.
- Não use a máquina para mais nada e apague-a no fim.
- **Não redistribua a engine:** nada de imagem Docker pública, artefato ou release com ela. O APK pronto pode ser distribuído conforme o [contrato da Unreal](https://www.unrealengine.com/eula).

## Gerar direto na máquina, sem o GitHub Actions

Precisa do .NET 8 (`sudo apt-get install -y dotnet-sdk-8.0`):

```bash
cd rally-unreal
set -a; . ~/rally-ambiente.env; set +a
bash Tools/Exporter/run.sh
export CHAVE=~/rally-unreal.keystore CHAVE_NOME=rally
read -rs CHAVE_SENHA; export CHAVE_SENHA
bash Build/gerar-apk.sh        # Saida/Rally-Unreal-Android.apk
```

## Instalar

No celular, baixe o APK em **Releases**, abra e permita instalar dessa fonte. Precisa de Android ARM64 com Vulkan.
