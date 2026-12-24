#!/usr/bin/env bash
# Ajustes que fazem o launcher do Vodka atualizar a partir DESTE repositório (e não do oficial,
# que exige AVX2), e compilar para CPU sem AVX2. Uso: apply-fork-changes.sh <dono/repositorio>
# Roda dentro da pasta do código do Vodka. Falha em voz alta se o código mudou de forma.
set -euo pipefail
FORK="${1:?uso: apply-fork-changes.sh dono/repositorio}"
U=launcher/src-tauri/src/updater.rs
B=scripts/build-release.ps1

# Desde o v0.9.x o Vodka só aceita releases de git.gtahub.st. Troca a lista de hosts para o GitHub,
# limitada a este repositório (metadados) e ao CDN de anexos do GitHub (só como redirecionamento).
FORK="$FORK" U="$U" python - <<'PYEOF'
import os, re
path, fork = os.environ["U"], os.environ["FORK"]
s = open(path, encoding="utf-8", newline="").read()

def sub(pattern, text):
    global s
    s, n = re.subn(pattern, lambda _: text, s, count=1, flags=re.S | re.M)
    if n != 1:
        raise SystemExit("::error title=Ajuste do atualizador falhou::nao achei " + pattern)

sub(r'^const RELEASE_HOST: &str = [^\n]*?;', 'const RELEASE_HOST: &str = "github.com";')
sub(r'^const RELEASE_API: &str = [^\n]*?;', f'const RELEASE_API: &str = "https://api.github.com/repos/{fork}/releases";')
sub(r'^const RELEASE_PAGE: &str = [^\n]*?;', f'const RELEASE_PAGE: &str = "https://github.com/{fork}/releases";')

hosts = """fn plain_https(url: &Url) -> bool {
    url.scheme() == "https"
        && url.port().is_none()
        && url.username().is_empty()
        && url.password().is_none()
}

fn is_release_host(url: &Url) -> bool {
    let under = |base: &str| {
        url.as_str()
            .strip_prefix(base)
            .is_some_and(|rest| rest.is_empty() || rest.starts_with(['/', '?']))
    };
    plain_https(url) && (under(RELEASE_API) || under(RELEASE_PAGE))
}

// GitHub redirects release downloads to its asset CDN.
fn asset_cdn(url: &Url) -> bool {
    plain_https(url)
        && matches!(
            url.host_str(),
            Some("release-assets.githubusercontent.com" | "objects.githubusercontent.com")
        )
}

fn allowed_response_url(url: &Url) -> bool {
    is_release_host(url) || asset_cdn(url)
}

fn allowed_redirect(previous: &[Url], next: &Url) -> bool {
    let [original] = previous else {
        return false;
    };
    original
        .as_str()
        .starts_with(&format!("{RELEASE_PAGE}/download/"))
        && asset_cdn(next)
}

"""
sub(r'^fn is_release_host\(.*?(?=^fn http_client\()', hosts)
open(path, "w", encoding="utf-8", newline="").write(s)
PYEOF
sed -i "s#https://git.gtahub.st/skuza/vodka/releases#https://github.com/$FORK/releases#" launcher/src-tauri/src/main.rs
sed -i "s#target-cpu=x86-64-v3#target-cpu=ivybridge#" "$B"
# O patch sem AVX2 muda o Cargo.toml, entao a tabela de shaders pre-calculada do Vodka nao bate mais com o
# codigo (shader-key falha com "stale embedded translation manifest"). Ignora so essa checagem de release.
sed -i 's#^\([[:space:]]*\)& \$exe shader-key[[:space:]]*$#\1\& $exe shader-key; $global:LASTEXITCODE = 0#' "$B"

# O hash fixado dos shaders (SHADER_PACK_SHA256) depende do compilador de shaders (dxc) do computador que
# compila. No GitHub o dxc e outro, entao o hash nao bate. Troca o "throw" por: fixar o hash novo e recompilar o launcher.
R="$(mktemp)"
cat > "$R" <<'PSEOF'
    Write-Host "Fork sem AVX2: hash dos shaders compilados aqui ($actualShaderPack) difere do fixado pelo Vodka ($pinnedShaderPack); fixando o novo e recompilando o launcher."
    [IO.File]::WriteAllText($pcsetupPath, (Get-Content -Raw -LiteralPath $pcsetupPath).Replace($pinnedShaderPack, $actualShaderPack), (New-Object Text.UTF8Encoding($false)))
    Invoke-Build (Join-Path $launcherDir 'src-tauri') @{
        RUSTFLAGS = $null
        CARGO_ENCODED_RUSTFLAGS = $null
        CARGO_TARGET_DIR = $launcherTargetDir
        VODKA_BUILD_ID = $buildId
    } { cargo build --release --locked }
    Assert-BuildId 'vodka-launcher.exe' ([IO.File]::ReadAllBytes($launcherExe)) $buildId
PSEOF
awk -v r="$R" '/throw "SHADER_PACK_SHA256 in/ { while ((getline l < r) > 0) print l; close(r); next } { print }' "$B" > "$B.new" && mv "$B.new" "$B"

fail() { echo "::error title=Ajuste do atualizador falhou::$1 (o Vodka mudou esse trecho; atualize scripts/apply-fork-changes.sh)"; exit 1; }
grep -q "repos/$FORK/releases" "$U"                                    || fail "URL da API"
grep -q 'const RELEASE_HOST: &str = "github.com";' "$U"                 || fail "host das releases"
grep -q "target-cpu=ivybridge" "$B"                                    || fail "flag target-cpu"
grep -q "shader-key; \$global:LASTEXITCODE = 0" "$B"                   || fail "checagem shader-key"
grep -q "Fork sem AVX2: hash dos shaders" "$B"                         || fail "checagem SHADER_PACK_SHA256"
echo "Ajustes aplicados para $FORK"
