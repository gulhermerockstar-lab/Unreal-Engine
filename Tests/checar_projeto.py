#!/usr/bin/env python3
"""Confere o que da para conferir sem a Unreal. Nao substitui o compilador: nomes e tipos da engine nao sao verificados."""
import json, re, sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
erros, avisos = [], []


def rel(p):
    return p.relative_to(RAIZ)


def limpar(t):
    """Troca comentarios e textos por espacos, mantendo as linhas."""
    branco = lambda m: re.sub(r"[^\n]", " ", m.group(0))
    return re.sub(r'R"(\w*)\(.*?\)\1"|//[^\n]*|/\*.*?\*/|"(?:\\.|[^"\\\n])*"|(?<![0-9a-fA-F])\'(?:\\.|[^\'\\\n])\'', branco, t, flags=re.S)


def fontes():
    for base in ("Source", "Tests"):
        for p in sorted((RAIZ / base).rglob("*")):
            if p.suffix in (".h", ".cpp", ".cs") and "bin" not in p.parts:
                yield p


codigo = {p: p.read_text(encoding="utf-8") for p in fontes()}
limpo = {p: limpar(t) for p, t in codigo.items()}

# --- chaves e parenteses
for p, t in limpo.items():
    pilha = []
    for i, c in enumerate(t):
        if c in "({[":
            pilha.append((c, i))
        elif c in ")}]":
            if not pilha or "({["[")}]".index(c)] != pilha.pop()[0]:
                erros.append(f"{rel(p)}:{t.count(chr(10), 0, i) + 1}: '{c}' sem par")
                pilha = []
                break
    if pilha:
        erros.append(f"{rel(p)}:{t.count(chr(10), 0, pilha[-1][1]) + 1}: '{pilha[-1][0]}' nunca fecha")

# --- includes do proprio projeto
nossos = {p.name for p in codigo if p.suffix == ".h"}
pastas = [RAIZ / "Source/RallyCore", RAIZ / "Source/RallyUnreal/Public", RAIZ / "Source/RallyUnreal/Private", RAIZ / "Source/RallyEditor",
          RAIZ / "Source/RallyEditor/Public", RAIZ / "Source/RallyEditor/Private", RAIZ / "Tests"]
for p, t in codigo.items():
    nomes = re.findall(r'^\s*#include\s+"([^"]+)"', t, re.M)
    for n in nomes:
        if n.endswith(".generated.h"):
            if n != p.stem + ".generated.h":
                erros.append(f"{rel(p)}: inclui {n}, devia ser {p.stem}.generated.h")
            if nomes[-1] != n:
                erros.append(f"{rel(p)}: {n} precisa ser o ultimo include")
            continue
        daqui = n.startswith("Rally") or n in nossos
        if daqui and not any((d / n).is_file() for d in [p.parent] + pastas):
            erros.append(f"{rel(p)}: include inexistente {n}")
    if p.suffix == ".h" and re.search(r"^\s*U(CLASS|STRUCT|ENUM)\s*\(", t, re.M) and p.stem + ".generated.h" not in nomes:
        erros.append(f"{rel(p)}: usa UCLASS/USTRUCT/UENUM sem incluir {p.stem}.generated.h")
    if "RallyCore" in p.parts:
        if p.suffix == ".h" and "#pragma once" not in t:
            erros.append(f"{rel(p)}: falta #pragma once")
        for ruim in re.finditer(r"\b(throw|try|catch|dynamic_cast|typeid)\b", limpo[p]):
            erros.append(f"{rel(p)}: '{ruim.group(0)}' nao funciona na Unreal (sem excecoes nem RTTI)")

# --- metodos declarados e nunca escritos
tudo = "\n".join(t for p, t in limpo.items() if p.suffix == ".cpp" and "Source" in p.parts)
tudo_h = "\n".join(t for p, t in limpo.items() if p.suffix == ".h")
metodos = 0
corpos = {}
for p, t in limpo.items():
    if p.suffix not in (".h", ".cpp") or "RallyCore" in p.parts or "Tests" in p.parts:
        continue
    for m in re.finditer(r"\b(?:class|struct)\s+(?:\w+_API\s+)?(\w+)\s*(?:final\s*)?(?::[^;{]*)?\{", t):
        nome, i, fundo = m.group(1), m.end(), 1
        corpo = []
        while i < len(t) and fundo:  # so o primeiro nivel da classe
            c = t[i]
            if c == "{":
                fundo += 1
                if fundo == 2: corpo.append("{}")
            elif c == "}": fundo -= 1
            elif fundo == 1: corpo.append(c)
            i += 1
        corpos.setdefault(nome, []).append("".join(corpo))
        for d in re.split(r"[;}]", "".join(corpo).replace("{}", "{};")):
            d = re.sub(r"\b(public|private|protected)\s*:", " ", d)
            marca = re.search(r"UFUNCTION\s*\(([^)]*)\)", d)
            d = re.sub(r"\bU(PROPERTY|FUNCTION)\s*\((?:[^()]|\([^()]*\))*\)|\bGENERATED_BODY\s*\(\)|\bSLATE_\w+\s*\([^)]*\)", " ", d).strip()
            if "{" in d or "=" in d.split(")")[-1] or not d or d.startswith(("DECLARE", "friend", "using", "typedef", "#")):
                continue
            if marca and "ImplementableEvent" in marca.group(1):
                continue
            f = re.match(r"^(?:[\w:<>,&*\s\[\]]*?[\s&*>])?(~?\w+)\s*\((?!\s*\))?[^=]*\)?\s*(?:const|override|final|noexcept|\s)*$", d, re.S)
            if not f or "(" not in d or f.group(1) in ("TEXT",):
                continue
            # membro com inicializador de ponteiro de funcao ou macro nao conta
            fn = f.group(1)
            if fn.isupper():
                continue
            metodos += 1
            alvo = rf"\b{re.escape(nome)}::{re.escape(fn)}(?:_Implementation)?\s*\("
            if not re.search(alvo, tudo) and not re.search(alvo, tudo_h):
                erros.append(f"{rel(p)}: {nome}::{fn} declarado e nunca definido")

# --- definicoes sem declaracao
for p, t in limpo.items():
    if p.suffix != ".cpp" or "Source" not in p.parts:
        continue
    for linha in t.splitlines():  # definicoes comecam na margem
        m = re.match(r"(?:[\w:<>,&* ]+[ &*])?([UAFSI]Rally\w*)::(~?\w+)\s*\(", linha)
        if not m or linha.rstrip().endswith(";") or m.group(1) == m.group(2).lstrip("~"):
            continue
        if not any(re.search(rf"\b{re.escape(m.group(2))}\s*\(", c) for c in corpos.get(m.group(1), [])):
            erros.append(f"{rel(p)}: {m.group(1)}::{m.group(2)} definido sem declaracao")

# --- json e uproject
for p in list(RAIZ.glob("*.uproject")) + list((RAIZ / "Content/Data").glob("*.json")) + list((RAIZ / "Content/Data/worlds").glob("*.json")):
    try:
        json.loads(p.read_text(encoding="utf-8"))
    except ValueError as e:
        erros.append(f"{rel(p)}: {e}")
for modulo in json.loads((RAIZ / "RallyUnreal.uproject").read_text())["Modules"]:
    n = modulo["Name"]
    if not (RAIZ / f"Source/{n}/{n}.Build.cs").is_file():
        erros.append(f"falta Source/{n}/{n}.Build.cs")
    if not re.search(rf"IMPLEMENT_(PRIMARY_GAME_)?MODULE\s*\([^)]*\b{n}\b", "\n".join(t for p, t in codigo.items() if n in p.parts)):
        erros.append(f"modulo {n} sem IMPLEMENT_MODULE")

# --- ini
inis = sorted((RAIZ / "Config").rglob("*.ini")) if (RAIZ / "Config").is_dir() else []
valores = {}
for p in inis:
    secao = None
    for n, linha in enumerate(p.read_text(encoding="utf-8").splitlines(), 1):
        linha = linha.strip()
        if not linha or linha[0] == ";":
            continue
        if linha[0] == "[":
            if not linha.endswith("]"):
                erros.append(f"{rel(p)}:{n}: secao mal fechada")
            secao = linha.strip("[]")
        elif "=" not in linha and linha[0] != "!":
            erros.append(f"{rel(p)}:{n}: linha sem '='")
        elif secao is None:
            erros.append(f"{rel(p)}:{n}: chave fora de secao")
        else:
            k, _, v = linha.partition("=")
            valores.setdefault((secao, k.lstrip("+.-!")), []).append(v.strip().strip('"'))
            if re.search(r"(Store|Key)Password", k) and v.strip():
                erros.append(f"{rel(p)}:{n}: senha de assinatura no repositorio")
android = "/Script/AndroidRuntimeSettings.AndroidRuntimeSettings"
pacote = "/Script/UnrealEd.ProjectPackagingSettings"
for secao, chave, quer in ((android, "bBuildForArm64", "true"), (android, "bSupportsVulkan", "true"), (android, "bPackageDataInsideApk", "true"),
                           (pacote, "DirectoriesToAlwaysStageAsUFS", "data"), (pacote, "DirectoriesToAlwaysCook", "/game/gerado"),
                           ("/Script/EngineSettings.GameMapsSettings", "GameDefaultMap", "/engine/maps/entry")):
    tem = " ".join(valores.get((secao, chave), [])).lower()
    if quer not in tem:
        erros.append(f"Config: {chave} devia ter '{quer}' em [{secao}] (achei '{tem}')")

for a in avisos: print("aviso ", a)
for e in erros: print("ERRO  ", e)
print(f"projeto: {len(codigo)} arquivos de codigo, {len(inis)} ini, {metodos} metodos procurados, {len(erros)} erros")
sys.exit(1 if erros else 0)
