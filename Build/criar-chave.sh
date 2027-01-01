#!/usr/bin/env bash
# Cria a chave que assina o APK. Rode numa maquina so sua (VM ou Google Cloud Shell), nunca no GitHub Actions: os arquivos
# das execucoes de um repositorio publico podem ser baixados por qualquer pessoa.
set -euo pipefail
destino="${1:-$HOME/rally-unreal.keystore}"; apelido="rally"
[ ! -e "$destino" ] || { echo "$destino ja existe; nao vou trocar: perder a chave impede atualizar o jogo." >&2; exit 1; }
command -v keytool > /dev/null || { echo "Instale o Java antes: sudo apt-get install -y openjdk-21-jre-headless" >&2; exit 1; }
read -rsp "Invente uma senha (so letras e numeros, 12 ou mais): " senha; echo
[[ "$senha" =~ ^[A-Za-z0-9]{12,}$ ]] || { echo "Senha recusada: use 12 ou mais letras e numeros." >&2; exit 1; }
umask 077
SENHA="$senha" keytool -genkeypair -keystore "$destino" -storetype PKCS12 -alias "$apelido" -keyalg RSA -keysize 4096 -validity 10000 \
	-storepass:env SENHA -keypass:env SENHA -dname "CN=Rally Unreal"
base64 -w0 "$destino" > "$destino.base64.txt"
cat <<F

Pronto. Guarde copias de $destino e da senha em lugar seguro: sem elas nao da para atualizar o jogo instalado.
No GitHub, Settings > Secrets and variables > Actions > New repository secret:
  ANDROID_KEYSTORE_BASE64    conteudo de $destino.base64.txt
  ANDROID_KEYSTORE_PASSWORD  a senha que voce digitou
  ANDROID_KEY_ALIAS          $apelido
Depois apague $destino.base64.txt.
F
