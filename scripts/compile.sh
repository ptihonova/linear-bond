#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="${ROOT}/build"

mkdir -p "${OUT}"
solc --bin --abi "${ROOT}/src/LinearBond.sol" -o "${OUT}" --overwrite
printf 'compiled %s\n' "${ROOT}/src/LinearBond.sol"
