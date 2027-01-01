# Relatório de testes

## Resumo

| O quê | Situação |
|---|---|
| Núcleo em C++ (regras, física auxiliar, IA, economia) | <!--NUCLEO-->PREENCHER |
| Exportação do jogo original | <!--EXPORTACAO-->PREENCHER |
| Conferência do projeto (`checar_projeto.py`) | <!--PROJETO-->PREENCHER |
| Fluxos do GitHub e scripts | Sintaxe conferida com actionlint e shellcheck; **nunca executados por inteiro** |
| Conferidor de APK (`Tests/testar_conferidor.sh`) | 8 de 8: recusa pacote pequeno, sem dados, sem a engine, com x86, sem assinatura e com chave de teste ou provisória; aceita a estrutura certa. Usa pacotes de mentira criados só para este teste |
| Parada sem engine (`achar-engine.sh`) e criação da chave | Rodados: param com erro claro, não sobrescrevem a chave |
| Comandos de build | Conferidos lendo a fonte da 5.9 (commit `57158df`); a lista de dependências cortadas foi simulada com a ferramenta da própria engine (`--dry-run`: 97.024 de 130.240 arquivos) |
| Compilação na Unreal 5.9 | **Não feita**: a fonte está disponível, mas falta máquina com disco e tempo para compilá-la |
| Criação dos assets (`-run=RallyContent`) | **Não feita** |
| APK, assinatura, instalação | **Não existe APK** |
| Emulador e POCO X7 Pro | **Não testado** |
| FPS, temperatura, bateria, memória | **Não medidos**: 30 a 60 FPS é meta, não resultado |

## O que os testes sem a Unreal provam

- O núcleo compila com clang, sem exceções nem RTTI (como na Unreal), e roda sob os verificadores de memória e de comportamento indefinido.
- As regras dão os resultados esperados pelos testes em `Tests/test_*.cpp`.
- Os arquivos exportados abrem e têm conteúdo coerente.
- Chaves fechadas, includes do projeto existentes, métodos declarados e definidos, ini e json bem formados.

## O que eles não provam

- Que o código de `Source/RallyUnreal` e `Source/RallyEditor` compila. Nomes, tipos e assinaturas da engine não foram conferidos por compilador.
- Que o carro anda bem no Chaos, que a imagem está correta ou que o desempenho serve.

## Números

<!--NUMEROS-->PREENCHER

## O que o fluxo Android confere quando houver engine

`Build/conferir-apk.sh` recusa o APK se faltar qualquer item: zip íntegro, mais de 40 MB, só `arm64-v8a`, `libUnreal.so` ARM64, dados do jogo (`.pak`/`.ucas`) com mais de 10 MB, alinhamento de 16 KB, assinatura v2/v3 com a sua chave e modo de depuração desligado. Depois tenta abrir num emulador com tradução de ARM64 e anota "abriu", "fechou" ou "não testado" nas notas da versão. Enquanto não abrir, a versão sai como pré-lançamento.

## Roteiro no celular

1. Instalar e abrir; ver em Opções qual renderizador e qualidade foram escolhidos.
2. Uma corrida de 2 voltas em cada mapa, com 7 rivais: anotar FPS médio, travadas e fechamentos.
3. Bater forte, capotar, usar RESTAURAR, trocar câmera, mudar o clima.
4. Comprar um carro e uma peça, fechar o jogo, abrir e conferir se ficou salvo.
5. Quinze minutos seguidos: anotar FPS no começo e no fim, e queda da bateria.
