# Gas and storage notes

## Scope

This note describes the storage model and expected gas behaviour of `CappedVault.sol`. The contract keeps accounting balances rather than native ETH, so deposit and withdrawal costs are dominated by storage writes and event logs.

## Storage layout

| Slot | Variable | Type | Notes |
| --- | --- | --- | --- |
| 0 | `cap` | `uint256` | Global ceiling. |
| 1 | `perUserLimit` | `uint256` | Per-account ceiling. |
| 2 | `totalDeposits` | `uint256` | Sum of all account balances. |
| 3 | `admin` | `address` | 20-byte value packed with `paused`. |
| 3 | `paused` | `bool` | Packed with `admin`. |
| 4 | `deposits` | `mapping` | One slot per touched account. |

The packing of `admin` and `paused` avoids an additional slot. The mapping occupies one base slot; each user balance is stored at a derived location.

## Gas observations

- A first deposit for a new user performs one zero-to-nonzero mapping write and two nonzero scalar writes.
- A subsequent deposit for an existing user updates the mapping value and the total, while the event adds log data.
- `previewDeposit` and `remainingFor` are view functions and do not write storage.
- Batch deposits amortise transaction overhead but still pay per-user storage costs.

## Invariants

1. `totalDeposits` equals the sum of all `deposits[user]` values.
2. `totalDeposits <= cap`.
3. `deposits[user] <= perUserLimit` for every user.
4. `perUserLimit <= cap` after every successful admin update.

## Measurement notes

Gas figures should be measured with the target solc version and optimiser settings. The contract does not depend on external calls, so measurements are deterministic apart from calldata size and storage warmth.
