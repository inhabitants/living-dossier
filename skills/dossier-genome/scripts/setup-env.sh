#!/usr/bin/env bash
# Living Dossier: creates an isolated environment with samtools, bcftools and htslib via micromamba, no sudo.
#
# Usage:   bash setup-env.sh [environment_folder]
# Default: ~/dossier-bio
# Needs:   bash, curl, sha256sum or shasum. Linux or macOS. On Windows, run it inside WSL.
# Time:    a few minutes, depending on your connection.
#
# Note: the environment path must not contain ":" (it breaks Java tools and some binaries).
set -euo pipefail

# micromamba is pinned: this version, these files, nothing else. The download only becomes
# executable after its SHA-256 matches. To update, change the version and the four hashes together:
# https://github.com/mamba-org/micromamba-releases/releases publishes a .sha256 next to each file.
MM_VERSION="2.10.0-0"

ENV_DIR="${1:-$HOME/dossier-bio}"
case "$ENV_DIR" in
  *:*) echo "The environment path must not contain ':' -> $ENV_DIR" >&2; exit 1 ;;
esac

MM="$(command -v micromamba || true)"
if [ -z "$MM" ]; then
  case "$(uname -s)-$(uname -m)" in
    Linux-x86_64)  PLAT=linux-64;      MM_SHA256=443d1d661dae658b6759b11202ab3f914678e4a0fff571d27c0d574182d1b520 ;;
    Linux-aarch64) PLAT=linux-aarch64; MM_SHA256=5a4b89f59e08f077d2110b791b803ee0984478e2768fe3274d9300ee6bff603d ;;
    Darwin-arm64)  PLAT=osx-arm64;     MM_SHA256=ac64879196cd2dac613001da3ca6692d50a2ae1610abea22de054de24dae6476 ;;
    Darwin-x86_64) PLAT=osx-64;        MM_SHA256=7145a006d7885546b4e3fdfb5115eafa8a8a19b7e11f3d1fdb7ae3ac25bae2dc ;;
    *) echo "Unsupported platform: $(uname -s)-$(uname -m). On Windows, use WSL." >&2; exit 1 ;;
  esac
  mkdir -p "$HOME/.local/bin"
  MM="$HOME/.local/bin/micromamba"
  TMP="$(mktemp "$HOME/.local/bin/micromamba.XXXXXX")"
  trap 'rm -f "$TMP"' EXIT

  echo "Downloading micromamba $MM_VERSION ($PLAT)..."
  curl -fsSL --proto '=https' -o "$TMP" \
    "https://github.com/mamba-org/micromamba-releases/releases/download/$MM_VERSION/micromamba-$PLAT"

  if command -v sha256sum >/dev/null; then
    GOT="$(sha256sum "$TMP")"
  elif command -v shasum >/dev/null; then
    GOT="$(shasum -a 256 "$TMP")"
  else
    echo "Need sha256sum or shasum to verify micromamba. Nothing was installed." >&2; exit 1
  fi
  GOT="${GOT%% *}"
  if [ "$GOT" != "$MM_SHA256" ]; then
    echo "micromamba checksum mismatch. Nothing was installed." >&2
    echo "  expected $MM_SHA256" >&2
    echo "  got      $GOT" >&2
    exit 1
  fi
  echo "Checksum OK."
  chmod 755 "$TMP"
  mv -f "$TMP" "$MM"
fi

echo "Creating environment at $ENV_DIR..."
"$MM" create -y -p "$ENV_DIR" -c conda-forge -c bioconda samtools bcftools htslib

"$ENV_DIR/bin/samtools" --version | head -1
"$ENV_DIR/bin/bcftools" --version | head -1
echo
echo "Done. Use $ENV_DIR/bin/samtools and $ENV_DIR/bin/bcftools"
echo "or pass those paths as the last argument of the other scripts."
