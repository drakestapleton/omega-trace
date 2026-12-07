#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# Pure seeded OM-2 build script for omega-trace (zero C, zero gcc, zero libc).
set -eu

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OS="$(uname -s)"
ARCH="$(uname -m)"
mkdir -p "$ROOT/build"

find_omc() {
  if [ -n "${OMC:-}" ] && [ -x "$OMC" ]; then
    printf '%s\n' "$OMC"
    return 0
  fi
  if command -v omc >/dev/null 2>&1; then
    command -v omc
    return 0
  fi
  for cand in \
    "$HOME/.local/bin/omc" \
    "$HOME/omega-mv/seed/out/omc" \
    "$HOME/canon/omega-mv/seed/out/omc"; do
    if [ -x "$cand" ]; then
      printf '%s\n' "$cand"
      return 0
    fi
  done
  echo "error: omc compiler not found. Set OMC=/path/to/omc or install via Homebrew (drakestapleton/omega/omc) or omega-mv." >&2
  exit 2
}

OMC_BIN="$(find_omc)"

compile_om() {
  src="$1"
  out="$2"
  tmp="$out.tmp.$$"
  if [ "$OS" = "Darwin" ]; then
    { printf 'target a64macos\n'; cat "$src"; } | "$OMC_BIN" > "$tmp"
    chmod 755 "$tmp"
    codesign -s - -f "$tmp" >/dev/null 2>&1
  elif [ "$OS" = "Linux" ] && [ "$ARCH" = "x86_64" ]; then
    { printf 'target x86linux\n'; cat "$src"; } | "$OMC_BIN" > "$tmp"
    chmod 755 "$tmp"
  else
    "$OMC_BIN" < "$src" > "$tmp"
    chmod 755 "$tmp"
  fi
  mv -f "$tmp" "$out"
}

compile_om "$ROOT/src/omega_trace.om"          "$ROOT/build/omega-trace"
compile_om "$ROOT/src/omega_trace_collider.om" "$ROOT/build/omega-trace-collider"
compile_om "$ROOT/src/omsc01_verify.om"        "$ROOT/build/omsc01-verify"

echo "Built pure-OM-2 binaries ($OS/$ARCH, omc=$OMC_BIN):"
for b in omega-trace omega-trace-collider omsc01-verify; do
  sz="$(wc -c < "$ROOT/build/$b" | tr -d ' ')"
  printf '  build/%-20s %s bytes\n' "$b" "$sz"
done
