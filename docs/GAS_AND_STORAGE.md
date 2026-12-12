# Gas and Storage Notes

## Series layout
The `Series` struct is stored in a mapping keyed by `uint256 seriesId`. The fields separate pricing from accounting:
- `price` and `redemptionValue` are fixed at creation.
- `issueClose` and `maturity` are `uint64` timestamps, which keeps the window metadata compact.
- `cap`, `sold`, `redeemed`, and `proceeds` track supply and cash.
- `exists` distinguishes an unset series from a valid series with zero accounting values.

## Purchase path
`buy` performs one storage load for the series and one balance update. The function rejects zero quantity, closed issues, and cap overflows before accepting payment. No external call occurs on this path, so the reentrancy lock is not strictly required here but is kept for a uniform state transition pattern.

## Redemption path
`redeem` checks maturity before mutating balances. The payout is `redemptionValue * quantity`, and the external transfer happens after the balance and redeemed counters are updated. A failed transfer reverts the whole call.

Maturity is a hard boundary. Before `maturity`, `redeem` reverts with `MaturityNotReached`; at or after `maturity`, the holder can redeem any quantity up to the recorded balance. The series remains readable after maturity, and `isOpen` becomes false once the issue window closes or the cap is reached.

## View helpers
`quoteCost`, `quoteRedemption`, and `quoteBatch` are read-only. `quoteBatch` checks array lengths and series existence, then returns a new `uint256[]`. These helpers are intended for off-chain quoting and do not change storage.

## Event log
`SeriesCreated`, `BondPurchased`, `BondRedeemed`, and `ProceedsWithdrawn` carry indexed series identifiers. `BondPurchased` records quantity and cost; `BondRedeemed` records quantity and payout. Consumers can reconstruct holder activity from these events without scanning balances.
