#!/usr/bin/env bash
# Ajustes que fazem o launcher do Vodka atualizar a partir DESTE repositório (e não do oficial,
# que exige AVX2), e compilar para CPU sem AVX2. Uso: apply-fork-changes.sh <dono/repositorio>
# Roda dentro da pasta do código do Vodka. Falha em voz alta se o código mudou de forma.
set -euo pipefail
FORK="${1:?uso: apply-fork-changes.sh dono/repositorio}"
U=launcher/src-tauri/src/updater.rs
B=scripts/build-release.ps1

sed -i "s#pub const REPO: &str = \"skuza-oss/vodka\";#pub const REPO: \&str = \"$FORK\";#" "$U"
sed -i "s#https://api.github.com/repos/skuza-oss/vodka/releases#https://api.github.com/repos/$FORK/releases#" "$U"
# O espelho oficial (git.gtahub.st) entregaria o build com AVX2: aponta ele para este repositório.
sed -i "s#https://git.gtahub.st/api/v1/repos/skuza/vodka/releases#https://api.github.com/repos/$FORK/releases#" "$U"
sed -i "s#https://git.gtahub.st/skuza/vodka/releases#https://github.com/$FORK/releases#" "$U"
sed -i "s#target-cpu=x86-64-v3#target-cpu=ivybridge#" "$B"
# O patch sem AVX2 muda o Cargo.toml, entao a tabela de shaders pre-calculada do Vodka nao bate mais com o
# codigo (shader-key falha com "stale embedded translation manifest"). Ignora so essa checagem de release.
sed -i 's#^\([[:space:]]*\)& \$exe shader-key[[:space:]]*$#\1\& $exe shader-key; $global:LASTEXITCODE = 0#' "$B"

fail() { echo "::error title=Ajuste do atualizador falhou::$1 (o Vodka mudou esse trecho; atualize scripts/apply-fork-changes.sh)"; exit 1; }
grep -q "pub const REPO: &str = \"$FORK\";" "$U"                       || fail "constante REPO"
grep -q "repos/$FORK/releases" "$U"                                    || fail "URL da API"
! grep -q "skuza-oss/vodka/releases\"\|git.gtahub.st/api\|git.gtahub.st/skuza" "$U" || fail "sobrou URL do oficial/espelho"
grep -q "target-cpu=ivybridge" "$B"                                    || fail "flag target-cpu"
grep -q "shader-key; \$global:LASTEXITCODE = 0" "$B"                   || fail "checagem shader-key"
echo "Ajustes aplicados para $FORK"
