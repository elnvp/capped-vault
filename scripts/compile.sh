#!/usr/bin/env bash
set -euo pipefail

if ! command -v solc >/dev/null 2>&1; then
  echo "solc is required" >&2
  exit 1
fi

solc --version
solc --bin --abi CappedVault.sol >/tmp/capped-vault-artifacts.txt
echo "compiled CappedVault.sol"
