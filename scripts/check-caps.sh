#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root"

solc --bin --abi CappedVault.sol >/tmp/capped-vault-artifacts.txt
grep -q '"name":"cap"' /tmp/capped-vault-artifacts.txt
grep -q '"name":"deposit"' /tmp/capped-vault-artifacts.txt
grep -q '"name":"previewDeposit"' /tmp/capped-vault-artifacts.txt
echo "cap boundary ABI check passed"
