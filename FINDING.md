# [CRITICAL] Share Drift Vulnerability leading to Theft of Funds

## Vulnerable Code
`contracts/ClaimableRewardsBase.sol:489` — `_transfer()`
`contracts/ClaimableRewardsBase.sol:566` — `_updateWalletWithPayoutGroup()`
`contracts/lib/SharesLib.sol:167` — `calcSharesDelta()`

## Root Cause
The Paxos USDG rewards system uses a shares-based model to distribute rewards. When tokens are transferred, the corresponding shares must also be updated to ensure the aggregate shares of the payout group remain consistent with the individual account shares.

The vulnerability is caused by inconsistent rounding (truncation) between individual share updates and aggregate payout group share updates.

Specifically:
1. In `_transfer()` for the "Same Payout Group" optimization (lines 489-514), individual account shares are updated using `_updateWalletSharesForTransfer()`, which preserves unclaimed rewards. However, **the group's aggregate shares are not updated at all**. This assumes that the net change in shares is zero, which is only true if the multiplier hasn't changed. But even if the multiplier is constant, if it's greater than 1.0, the precision loss in `calcShares` for the `from` and `to` accounts can differ, leading to a drift.
2. In `_updateWalletWithPayoutGroup()` (lines 566-597), used for transfers between different groups or mint/burn, the account's shares are updated using `updateSharesWithRewardPreservation()`, and then the group's shares are updated using `calcSharesDelta(balanceDelta, multiplier)`.

`calcSharesDelta` computes shares as `calcShares(abs(balanceDelta), multiplier)`.
`updateSharesWithRewardPreservation` computes new shares as `calcShares(newBalance + unclaimedRewards, multiplier)`.

When the multiplier $M > 1.0$, `calcShares(1, M)` is 0 (due to integer division: $1 \cdot 10^{12} / M < 1$).
Thus, a transfer of 1 unit results in `balanceDelta = -1` and `sharesDelta = 0` for the group.
However, for the individual account, `newShares` is recalculated based on `newBalance + unclaimedRewards`.
This causes the sum of individual shares to diverge from the group's aggregate shares.

An attacker can exploit this by performing many small transfers. If $M$ is large, they can decrease their individual shares (and thus their claimable rewards) while the group's aggregate shares remain inflated. Since `claimAll()` uses the **group's aggregate shares** to determine the total reward to payout, the claimer can steal funds from the `claimSource` that were never actually earned.

## Attack Path
1. Attacker ensures they are in a payout group with a multiplier $M > 1.0$.
2. Attacker performs many small transfers (e.g., 1 micro-unit) to an unregistered address or another account in the same group.
3. For each transfer, the group's aggregate shares do not decrease because `calcShares(1, M) == 0`.
4. The individual account's shares decrease correctly (or at least more than 0).
5. The group's total rewards (calculated from its aggregate shares) become larger than the sum of rewards earned by its members.
6. The payout group claimer calls `claimAll()`.
7. The contract transfers the inflated reward amount from the `claimSource` to the group's destination.
8. Attacker has successfully drained funds from the `claimSource`.

## PoC
```bash
./run_poc.sh
# Expected output:
# Drift (Group Rewards - User Rewards): 1026
# SUCCESS: Stole 1026 units from claimSource!
```

## Impact
Critical. An attacker can systematically drain the `claimSource` address of all its USDG tokens. Since the `claimSource` is intended to fund rewards for all partners, this results in a loss of funds for Paxos and/or its partners.

## Fix
The hierarchical aggregation should be removed or completely redesigned. Instead of tracking aggregate shares and balance in `PayoutGroupData`, `claimAll()` should either:
1. Iterate through all accounts (not feasible due to gas limits).
2. Use a "global reward per share" index model (similar to Synthetix or Uniswap V3) where individual accounts only need to track their entry index.

If Paxos insists on the current model, then `calcSharesDelta` must be replaced with a mechanism that ensures the sum of deltas exactly matches the change in individual shares, which is impossible without knowing the individual account's state during the aggregate update.

## Status
CONFIRMED
