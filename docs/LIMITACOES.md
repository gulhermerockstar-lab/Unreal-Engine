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
- Os três soldados foram criados nele. O plano grátis tem um limite de criações por dia.
- Os corpos do plugin não são pensados para rostos realistas; de perto, o aliado de rosto descoberto parece mais simples que o resto.

## Lojas e iOS
- O APK sai assinado com uma chave de teste: instala direto no aparelho, mas a Play Store não aceita. Com os segredos `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_ALIAS` e `ANDROID_KEYSTORE_PASSWORD` no GitHub, sai com a sua chave.
- O IPA sai sem assinatura. Para instalar no iPhone é preciso uma conta de desenvolvedor da Apple.
- O executável do Windows não é assinado, e o Windows avisa na primeira abertura.

## Web
- Usa o renderizador simples: sem iluminação global, névoa volumétrica nem reflexos de tela. As texturas vão pela metade do tamanho. O primeiro carregamento baixa cerca de 80 MB.

## Assets
- As texturas de foto vêm da Poly Haven, em 2048 no Windows e 1024 no celular. ambientCG e OpenGameArt estão bloqueados no ambiente, e nada veio do Sketchfab.
