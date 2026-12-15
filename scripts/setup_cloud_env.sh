#!/usr/bin/env bash
# Bootstrap headless Blender (bpy) + pytest for this repo in a fresh container.
#
#   bash scripts/setup_cloud_env.sh            # venv at /tmp/bv (default)
#   GK_VENV=.venv bash scripts/setup_cloud_env.sh
#
# Idempotent: does nothing if the venv already imports bpy. ~520 MB download,
# about a minute. Afterwards build with:
#   /tmp/bv/bin/python blender/build.py --stage 2 --render iso,top,interior
#
# bpy wheels are tied to one Python version: bpy 5.3.x <-> Python 3.13.
set -euo pipefail

VENV="${GK_VENV:-/tmp/bv}"
BPY_VERSION="${GK_BPY_VERSION:-5.3.1}"
PY="${GK_PYTHON:-python3.13}"

if [ -x "$VENV/bin/python" ] && "$VENV/bin/python" -c "import bpy, pytest" >/dev/null 2>&1; then
  echo "bpy already available in $VENV ($("$VENV/bin/python" -c 'import bpy; print(bpy.app.version_string)' 2>/dev/null | tail -1))"
  exit 0
fi

if ! command -v "$PY" >/dev/null 2>&1; then
  echo "error: $PY not found (bpy $BPY_VERSION needs Python 3.13). Set GK_PYTHON=/path/to/python3.13" >&2
  exit 1
fi

# Shared libraries the bpy wheel loads even when headless (no-op if present / not root).
if command -v apt-get >/dev/null 2>&1 && [ "$(id -u)" = "0" ]; then
  missing=""
  for lib in libxrender1 libxi6 libxkbcommon0 libsm6 libgl1 libxxf86vm1 libxfixes3; do
    dpkg -s "$lib" >/dev/null 2>&1 || missing="$missing $lib"
  done
  if [ -n "$missing" ]; then
    echo "installing system libs:$missing"
    apt-get update -qq && apt-get install -y -qq $missing >/dev/null || echo "warning: apt-get failed; continuing"
  fi
fi

echo "creating venv $VENV with bpy==$BPY_VERSION (this downloads ~520 MB)"
"$PY" -m venv "$VENV"
"$VENV/bin/pip" install -q --disable-pip-version-check "bpy==$BPY_VERSION" pytest
"$VENV/bin/python" -c "import bpy; print('bpy', bpy.app.version_string, 'ready in $VENV')" 2>/dev/null | tail -1
