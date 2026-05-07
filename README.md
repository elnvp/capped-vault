# capped-vault

CappedVault is a self-contained Solidity vault that tracks accounting deposits, enforces a global cap, and applies a per-user limit. The contract exposes `deposit(amount)` and `cap()` alongside admin controls for cap updates, limits, and pausing.

Compile with solc 0.8.20 or newer:

```sh
solc --bin --abi CappedVault.sol
```
