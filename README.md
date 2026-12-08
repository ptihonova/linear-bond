# linear-bond

A self-contained Solidity bond series contract with fixed maturity, fixed redemption value, and event logging for purchases and redemptions.

The implementation keeps series parameters and holder balances on-chain. Each series has an issue window, a cap, and a maturity timestamp; buys require exact payment, and redemptions unlock only at maturity.

Requires solc 0.8.20 or newer.

```sh
./scripts/compile.sh
```
