# Deployment Checklist

- Compile `src/LinearBond.sol` with solc 0.8.20 or newer and confirm the ABI includes `buy`, `redeem`, `quoteBatch`, and `isOpen`.
- Deploy from the treasury account that will act as `owner`.
- Choose a nonzero `seriesId` and set `price`, `redemptionValue`, `issueClose`, `maturity`, and `cap` before announcing the sale.
- Confirm `issueClose` is in the future and `maturity` is later than `issueClose`.
- Decide whether sale proceeds remain in the contract for redemptions or are withdrawn to a treasury address.
- Fund or retain enough balance to cover `redemptionValue * sold` at maturity.
- Verify that `BondPurchased` and `BondRedeemed` events are indexed by the expected series identifier.
- Run `./scripts/compile.sh` before deployment and keep the produced ABI with the release notes.
