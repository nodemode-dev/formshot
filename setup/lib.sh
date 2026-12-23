#!/usr/bin/env bash
FSH_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export FSH_ROOT
fsh_say() { printf '[formshot] %s\n' "$*"; }
fsh_die() { printf '[formshot] error: %s\n' "$*" >&2; exit 1; }
fsh_os() {
  case "$(uname -s 2>/dev/null)" in
    Darwin) echo macos ;;
    Linux) echo linux ;;
    MINGW*|MSYS*|CYGWIN*) echo windows ;;
    *) echo unknown ;;
  esac
}
fsh_python() {
  local c
  for c in python3.14 python3.13 python3.12 python3 python; do
    if command -v "$c" >/dev/null 2>&1 && "$c" -c 'import sys; raise SystemExit(0 if sys.version_info >= (3, 12) else 1)' 2>/dev/null; then
      echo "$c"
      return 0
    fi
  done
  return 1
}
fsh_has_venv() { [ -f "$FSH_ROOT/backend/venv/bin/activate" ] || [ -f "$FSH_ROOT/backend/venv/Scripts/activate" ]; }
fsh_venv() {
  local act="$FSH_ROOT/backend/venv/bin/activate"
  [ -f "$act" ] || act="$FSH_ROOT/backend/venv/Scripts/activate"
  [ -f "$act" ] || fsh_die "backend venv missing, run ./formshot install"
  # shellcheck disable=SC1090
  source "$act"
}
fsh_target_triple() {
  if [ -n "${FSH_TARGET:-}" ]; then echo "$FSH_TARGET"; return 0; fi
  command -v rustc >/dev/null 2>&1 || return 1
  rustc -vV | awk '/^host:/ {print $2}'
}
fsh_exe() { [ "$(fsh_os)" = windows ] && echo ".exe" || echo ""; }
fsh_native_path() { if [ "$(fsh_os)" = windows ]; then cygpath -w "$1"; else printf '%s' "$1"; fi; }
fsh_toolchain() { sed -n 's/^channel *= *"\([^"]*\)".*/\1/p' "$FSH_ROOT/rust-toolchain.toml" 2>/dev/null; }
fsh_locked_version() {
  awk -v want="$1" '$0 == "name = \"" want "\"" { getline; gsub(/version = |"/, ""); print; exit }' "$FSH_ROOT/native/Cargo.lock" 2>/dev/null
}
fsh_form3d() {
  local py
  py="$(fsh_python)" || fsh_die "Python 3.12 or newer is needed to fetch the form3d pack"
  "$py" -I "$FSH_ROOT/setup/form3d.py" || fsh_die "the form3d pack is not in vendor/ (see native/form3d.json; FORM3D_ARCHIVE names a local copy)"
}
fsh_rust_env() {
  [ -d "$HOME/.cargo/bin" ] && PATH="$HOME/.cargo/bin:$PATH"
  export PATH
  unset RUSTC RUSTC_WORKSPACE_WRAPPER RUSTFLAGS CARGO_ENCODED_RUSTFLAGS CARGO_BUILD_RUSTFLAGS CARGO_BUILD_TARGET CARGO_TARGET_DIR CARGO_BUILD_TARGET_DIR CARGO_BUILD_RUSTC
  export RUSTC_WRAPPER="" CARGO_BUILD_RUSTC_WRAPPER=""
}
fsh_rust_fresh() {
  local target="$FSH_ROOT/src-tauri/target" now
  now="$(rustc -vV 2>/dev/null | tr '\n' ' ')"
  if [ -d "$target/release" ] && [ "$(cat "$target/.formshot-rustc" 2>/dev/null)" != "$now" ]; then
    fsh_say "the Rust compiler differs from the one that built src-tauri/target; cleaning it"
    ( cd "$FSH_ROOT/src-tauri" && cargo clean )
  fi
  mkdir -p "$target"
  printf '%s' "$now" > "$target/.formshot-rustc"
}
FSH_SIDECAR=formshot-engine-backend
FSH_ENGINE_FILES=formshot-engine-files
fsh_engine_bin() { printf '%s' "$FSH_ROOT/native/target/release/formshot-engine$(fsh_exe)"; }
fsh_py_module() {
  local manifest="$FSH_ROOT/native/crates/fsh-py/pyproject.toml" py
  py="$(fsh_python)" || { echo fsh_py; return 0; }
  "$py" -I -c '
import sys, tomllib
try:
    data = tomllib.load(open(sys.argv[1], "rb"))
except OSError:
    data = {}
name = data.get("tool", {}).get("maturin", {}).get("module-name") or data.get("project", {}).get("name") or "fsh_py"
print(name.rsplit(".", 1)[-1].replace("-", "_"))
' "$manifest"
}
