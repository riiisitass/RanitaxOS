#!/usr/bin/env bash
# RanitaxOS: repositorio + ISO.
# Uso (dentro de WSL, como builder):  ./build.sh          → out/ranitaxos-<fecha>-x86_64.iso
#                                     ./build.sh --test   → además [ranitax-testing] y out/ranitaxos-<fecha>-test-x86_64.iso
set -euo pipefail
cd "$(dirname "$0")"
case ${1:-} in
    "")     bash scripts/build-repo.sh && bash scripts/build-iso.sh ;;
    --test) bash scripts/build-repo.sh --testing && TEST=1 bash scripts/build-iso.sh ;;
    *)      echo "Uso: ./build.sh [--test]" >&2; exit 2 ;;
esac
