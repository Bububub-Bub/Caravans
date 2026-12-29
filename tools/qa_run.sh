#!/usr/bin/env bash
set -euo pipefail
seed="${1:?нужен seed}"
mkdir -p build/qa
log="build/qa/run_${seed}.log"
./build/linux/Caravans.x86_64 -- --seed="${seed}" 2>&1 | tee "$log"
echo "--- ERROR/WARNING: $(grep -cE 'ERROR|WARNING' "$log" || true)"
echo "--- стартовая строка: $(grep -c 'Caravans: товаров' "$log" || true)"
