set -euo pipefail
lua5.1 tests/run.lua .
lua5.1 tests/run.lua . abilities
lua5.1 tests/library-smoke.lua
