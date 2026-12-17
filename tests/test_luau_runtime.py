"""Run the Roblox modules (roblox/src/**) under the stand-alone Luau VM against a
small Roblox API mock (tests/luau/mock_roblox.luau): blockout + signs + prompts +
lighting + vehicles + GarageSetup on an imported-.glb stand-in + track alignment.

Needs the `luau` CLI (https://github.com/luau-lang/luau/releases; scripts/
setup_cloud_env.sh installs it next to the bpy venv). Skipped when it's missing.
Every module is also compiled (syntax check) with `luau-compile` when available.
"""

from __future__ import annotations

import os
import shutil
import subprocess
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "roblox" / "src"
HERE = Path(__file__).resolve().parent / "luau"


def _tool(name: str) -> str | None:
    for cand in (os.environ.get("LUAU_BIN_DIR", ""), os.environ.get("GK_VENV", "/tmp/bv") + "/bin"):
        p = Path(cand) / name
        if cand and p.exists():
            return str(p)
    return shutil.which(name)


LUAU = _tool("luau")
LUAU_COMPILE = _tool("luau-compile")


def _long(s: str) -> str:
    eq = "=" * 4
    assert f"]{eq}]" not in s
    return f"[{eq}[\n{s}]{eq}]"


def harness() -> str:
    mods = {p.stem: p.read_text(encoding="utf-8") for p in sorted((SRC / "shared").glob("*.luau"))}
    lines = [
        "local mock = (function()", (HERE / "mock_roblox.luau").read_text(encoding="utf-8"), "end)()",
        "local SRC = {}",
    ]
    for name, text in mods.items():
        lines.append(f"SRC[{name!r}] = {_long(text)}")
    lines.append('''
local base = getfenv()
local cache = {}
local G = {}
for name in SRC do
	G[name] = { __module = name, Name = name }
end
local function typeof_(v)
	if type(v) == "table" then
		if rawget(v, "__vec") then return "Vector3" end
		if rawget(v, "__cf") then return "CFrame" end
		if rawget(v, "__props") then return "Instance" end
	end
	return base.typeof(v)
end
local envFor
local function req(m)
	local name = assert(m.__module, "require: not a module stand-in")
	if cache[name] == nil then
		local f = assert(loadstring(SRC[name], name))
		setfenv(f, envFor(name))
		cache[name] = f()
	end
	return cache[name]
end
function envFor(name)
	local env = {
		script = { Parent = G, Name = name },
		require = req, typeof = typeof_, game = mock.game, workspace = mock.workspace,
		Vector3 = mock.Vector3, Vector2 = mock.Vector2, CFrame = mock.CFrame, Color3 = mock.Color3, UDim = mock.UDim,
		UDim2 = mock.UDim2, Font = mock.Font, Enum = mock.Enum, Instance = mock.Instance,
		TweenInfo = mock.TweenInfo, OverlapParams = mock.OverlapParams, mock = mock, G = G,
		task = { spawn = function(f, ...) f(...) end },
	}
	return setmetatable(env, { __index = base })
end
local test = assert(loadstring(''' + _long((HERE / "smoke.luau").read_text(encoding="utf-8")) + ''', "smoke"))
setfenv(test, envFor("smoke"))
test()
print("ALL OK")
''')
    return "\n".join(lines)


@pytest.mark.skipif(LUAU_COMPILE is None, reason="luau-compile not installed")
@pytest.mark.parametrize("path", sorted(SRC.rglob("*.luau")), ids=lambda p: p.name)
def test_luau_compiles(path):
    r = subprocess.run([LUAU_COMPILE, "--binary", str(path)], capture_output=True)
    assert r.returncode == 0, r.stderr.decode() or r.stdout.decode()[-2000:]


@pytest.mark.skipif(LUAU is None, reason="luau CLI not installed")
def test_luau_runtime_smoke(tmp_path):
    f = tmp_path / "harness.luau"
    f.write_text(harness())
    r = subprocess.run([LUAU, str(f)], capture_output=True, text=True, timeout=300)
    out = r.stdout + r.stderr
    assert r.returncode == 0 and "ALL OK" in out, out[-4000:]
