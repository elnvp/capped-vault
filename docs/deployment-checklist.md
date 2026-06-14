# Deployment checklist

## Preflight

- Compile with the target solc 0.8.20+ release.
- Confirm the constructor arguments: global cap and per-user limit.
- Confirm the per-user limit is greater than zero and no greater than the global cap.
- Record the intended admin address.

## Deployment

- Deploy `CappedVault` from the admin account.
- Verify the emitted `AdminUpdated`, `CapUpdated`, and `PerUserLimitUpdated` events.
- Read `cap()`, `perUserLimit()`, and `limits()` and compare them with the deployment plan.

## Post-deployment

- Exercise `previewDeposit` for a fresh account.
- Deposit a small amount and confirm `deposits(account)` and `totalDeposits`.
- Withdraw the amount and confirm the accounting returns to zero.
- Pause deposits and confirm a deposit reverts with `DepositsPaused`.

## Operations

- Keep the admin account under multisignature control when the vault holds material balances.
- Re-run the compile helper after any source change.
- Review cap and per-user limit changes before execution.
