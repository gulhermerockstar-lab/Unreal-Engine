# Limitações conhecidas

## Não existe ainda
- **Multiplayer pela internet.** Exige servidor e contas. As partidas são contra bots, sem internet.
- **Outros mapas.** Só o complexo industrial está pronto; cidade, floresta, túneis, base e montanhas ficaram para depois.
- **Dirigir ou nadar.**

## Não foi testado
- **Placa de vídeo de verdade e celular.** O ambiente de desenvolvimento desenha por software, a cerca de um quadro por segundo. A meta de 60 quadros por segundo não foi medida.
- **Controles DualSense e Xbox, giroscópio e vibração.** O código existe, mas nenhum aparelho foi ligado.
- **Som de ouvido.** Os arquivos foram conferidos por programa, não escutados.
- **O executável dentro do Windows.** O conteúdo dele foi carregado e rodou no Godot para Linux.

## Plugin 3D Game Maker (Pagespool)
- Os projetos de texto do plugin não aceitam arquivos de imagem nem de som. Por isso o jogo é um projeto Godot próprio neste repositório, e não um projeto salvo no plugin.
- Um soldado foi gerado nele, mas o download do modelo está bloqueado pela rede do ambiente. Os soldados atuais são feitos por código.

## Lojas e iOS
- O APK sai assinado com uma chave de teste: instala direto no aparelho, mas a Play Store não aceita. Com os segredos `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_ALIAS` e `ANDROID_KEYSTORE_PASSWORD` no GitHub, sai com a sua chave.
- O IPA sai sem assinatura. Para instalar no iPhone é preciso uma conta de desenvolvedor da Apple.
- O executável do Windows não é assinado, e o Windows avisa na primeira abertura.

## Web
- Usa o renderizador simples: sem iluminação global, névoa volumétrica nem reflexos de tela. As texturas vão pela metade do tamanho. O primeiro carregamento baixa cerca de 75 MB.

## Assets
- Poly Haven, ambientCG e OpenGameArt estão bloqueados no ambiente. Texturas, armas, mapa e soldados foram gerados por código. Nada veio do Sketchfab.
