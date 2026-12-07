# Lab 7 — DApp end-to-end en Base Sepolia: notas para la entrega

## Contratos (Base Sepolia, chainId 84532)

| Contrato | Dirección |
|---|---|
| PagoToken | `0x4B2d60eB9366FAA9FC5f2cE2fC4bb1567858cA59` |
| PaymentReceipt | `0xe82AFba88B4EAd3b56ae7730ed45Ca6a0B9515C6` |
| PaymentGateway | `0xd40f0E881A849Ffe8aAB9e9000F4b502253B88eb` |

## Parte A: deploy completo con `script/Deploy.s.sol`

`forge script ... --broadcast --verify --verifier sourcify -vvvv` → `All (3) contracts were verified!`
(salida en `pasarela/lab7-deploy.txt`, hashes en `pasarela/broadcast/Deploy.s.sol/84532/run-latest.json`).

Pago de prueba con cast (10 PAGO al comercio `0x…bEEF`, orden `lab7-orden-1`):
- mint: `0xc00e87e1d801126f676368ee0107c8000d0acf0696325ac12b2267d4016fbda8`
- approve: `0xe4327ddd78382c46272f1b7627546a52d7da3fe3b8427c60d62487b73315e98d`
- pay: `0x2bb2f21edf008b257213c8b2989d74ccf7f10439578ec0e2b2d40962f7f7b20a`
- `minter()` = gateway; recibo #0 a `0x3E92…675A` con el URI del Lab 3; `pending(comercio)` = 9,75 PAGO; `accruedFees` = 0,25 PAGO.

## Gas medido en transacciones reales (deploy del Lab 5)

Gas usado según `cast receipt`. El costo incluye la comisión de L2 (gasUsed × precio) y la de L1 (l1Fee).
Precio de gas en Base Sepolia: 0,005–0,006 gwei.

| Operación | Transacción | Gas usado | Costo (ETH) |
|---|---|---:|---:|
| Deploy PagoToken | [`0xaa5d279b…`](https://sepolia.basescan.org/tx/0xaa5d279b347d18b01f4aceb89e105d7ae3113a0e4f3c95299b03117aa43a8a2b) | 1.906.004 | 0.000009530 |
| Deploy PaymentReceipt | [`0x5affc84a…`](https://sepolia.basescan.org/tx/0x5affc84a3cc90adbd6fbcec6abadc01cfed5efa18827aabbf6b76869cb976ae5) | 1.438.439 | 0.000007192 |
| Deploy PaymentGateway | [`0xf615899c…`](https://sepolia.basescan.org/tx/0xf615899c80a2491367d7bc9dd271711c93c34242432a45fe59f876bffdcfd198) | 845.476 | 0.000005073 |
| setMinter | [`0xa0b7f2e5…`](https://sepolia.basescan.org/tx/0xa0b7f2e599c83d2d23c625caf341cc0f8f7c9ac19bb965eaaeb4608fcecdf9cb) | 47.335 | 0.000000284 |
| setReceiptURI | [`0x9cd9b287…`](https://sepolia.basescan.org/tx/0x9cd9b28706dcf347d5aa93ad272e41510093f1cbef4ffa05e1f26dc108db0178) | 114.199 | 0.000000685 |
| mint PAGO | [`0x650c4a7c…`](https://sepolia.basescan.org/tx/0x650c4a7c2564fcce8e859f843c0ffcb6ca4d129f35871c1303c3356e2762a692) | 37.051 | 0.000000222 |
| approve (cast) | [`0x63c67c53…`](https://sepolia.basescan.org/tx/0x63c67c537e06be54fa670766fef8c3f2976d5657fb3c28247210cc735eafe91d) | 46.951 | 0.000000282 |
| pay (cast. recibo #0) | [`0x815b0200…`](https://sepolia.basescan.org/tx/0x815b02000deb6709ff342d9a2062e775a530c0d8b7b5f2560393327e551a106c) | 309.459 | 0.000001857 |
| transfer PAGO | [`0x5d0c4320…`](https://sepolia.basescan.org/tx/0x5d0c4320c78aa38621d176107ca4f9ec876ac2fc25a81356336f712a204662c2) | 51.903 | 0.000000311 |
| approve (app) | [`0xab9aba22…`](https://sepolia.basescan.org/tx/0xab9aba22d0c757666570add6972ae3bd30cff2876ccf69a61a5b3d9ece062997) | 209.640 | 0.000001258 |
| pay (app. recibo #2) | [`0x0ca3a573…`](https://sepolia.basescan.org/tx/0x0ca3a57339b0ab295c710dca591644119112804d5f2751fc17a97472abfba5e2) | 389.506 | 0.000002337 |

Observaciones:
- Los deploys son lo más caro (PagoToken 1,9 M de gas, por incluir ERC20Permit y Ownable).
- `pay` cuesta ~310 k de gas: transfiere el token, actualiza el saldo pendiente y la comisión, y acuña el NFT con su URI (lo más caro).
- Desde la app, `approve` y `pay` gastan más (210 k y 390 k) porque la wallet usa una cuenta inteligente:
  la transacción pasa por un contrato intermediario que agrega su propio costo.
- Con el gas a 0,006 gwei, un pago completo (approve + pay) cuesta menos de 0,000003 ETH.

Salida cruda: `pasarela/lab7-gas-onchain.txt`. `withdraw` y `withdrawFees` se miden con `pasarela/lab7.sh`.
