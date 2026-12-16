# Vodka sem AVX2 — atualização automática

Este repositório **não guarda o código do Vodka** (skuza-oss/vodka). Guarda só:
- `patches/no-avx2.patch`: o patch sem AVX2;
- `scripts/apply-fork-changes.sh`: faz o launcher atualizar **daqui** e compila para CPU sem AVX2;
- o workflow, que todo dia vê se saiu tag nova no Vodka, aplica tudo, compila e publica a Release
  (`vodka-win64.zip` + `SHA256SUMS.txt`).

O launcher compilado por aqui já aponta para as Releases deste repositório, então o botão de
atualizar do próprio launcher traz a versão nova **com** o patch.

## Se o workflow falhar em "Patch nao aplicou"
O Vodka mexeu nas linhas que o patch toca. Refaça o patch:
```bash
git clone https://github.com/skuza-oss/vodka src && cd src && git checkout <tag>
git apply --3way ../patches/no-avx2.patch     # resolva os conflitos
git add -A && git diff --cached > ../patches/no-avx2.patch
```
Falha em "Apontar o atualizador": o Vodka mudou o `updater.rs`; ajuste `scripts/apply-fork-changes.sh`.

Créditos: patch baseado em Elzu400/vodka-ivybridge. Licença GPL-3.0, como o original.
