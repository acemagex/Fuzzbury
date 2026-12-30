"""Runs the tests of core/ in one of lupa's Luas. Started by tools/test-core.js.

    python lupa_run.py <repository> <lua51|lua55> [<folder that holds the package lupa>]

Ends with 0 when all passed, 1 when not, and 3 when this Lua isn't here.
"""
import importlib
import sys

root, which = sys.argv[1], sys.argv[2]
if len(sys.argv) > 3:
    sys.path.insert(0, sys.argv[3])
try:
    lua = importlib.import_module("lupa." + which).LuaRuntime()
except ImportError as why:
    print(f"no {which}: {why}")
    sys.exit(3)

lua.globals().FUZZBURY_ROOT = root.replace("\\", "/")
failed = lua.eval('dofile(FUZZBURY_ROOT .. "/tests/core/run.lua")')
sys.exit(0 if failed == 0 else 1)
