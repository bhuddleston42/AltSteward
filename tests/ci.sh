set -euo pipefail
lua5.1 tests/run.lua .
lua5.1 tests/run.lua . abilities
lua5.1 tests/run.lua . bags
lua5.1 tests/run.lua . equipment
lua5.1 tests/run.lua . counts
lua5.1 tests/run.lua . guild
lua5.1 tests/library-smoke.lua

lua5.1 tests/run.lua . progress
lua5.1 tests/run.lua . factions
lua5.1 tests/run.lua . gold
