# Lab 5 — PaymentGateway: notas para el informe

## ¿Por qué `bound` y no `vm.assume` para el monto?

`vm.assume` descarta la entrada y Foundry genera otra. Con un `uint256` al azar, casi ningún valor
cae entre 1 y 1_000e18 (≈2^70 de 2^256), así que se descartarían prácticamente todas las corridas
y el test fallaría por `max_test_rejects` o casi no probaría nada. `bound` en cambio *mapea* cualquier
valor al rango con aritmética modular: no descarta ninguna corrida, las 256 prueban algo útil y sigue
cubriendo los bordes (1 y 1_000e18). `vm.assume` conviene solo cuando el descarte es raro, como
`stranger != merchant` (1 caso en 2^160).

## Invariantes y experimento de rotura

`forge test --match-contract Invariant -vv` → `invariant_balanceMatchesAccounting` e `invariant_solvent`
pasan (64 runs × 50 llamadas = 3200 llamadas, 0 reverts). Salida: `pasarela/lab5-invariant-ok.txt`.

Experimento: cambiamos `pending[merchant] += amount - fee` por `pending[merchant] += amount`.
`invariant_solvent` falla con `40 < 41`: con un solo `pay(0, 0, 40)` (secuencia reducida a 1 llamada) el gateway
debe 40 al comercio + 1 de comisión, pero solo tiene 40. `invariant_balanceMatchesAccounting` sigue
pasando, porque solo mira lo que entró y salió de verdad: por eso hacen falta los dos. Además aparecen
219 reverts en `withdraw` (el gateway ya no tiene fondos para todos). Captura:
`entrega/lab5-invariant-falla.png` (salida completa en `pasarela/lab5-invariant-falla.txt`).
Después restauramos el contrato y los 40 tests vuelven a pasar.

## Deploy en Base Sepolia (chainId 84532)

| Contrato | Dirección | Verificación |
|---|---|---|
| PagoToken (Lab 2, sin cambios) | `0x492460513C457bcEF342681e8112ecA4aD69BdCC` | Blockscout |
| PaymentReceipt (nuevo, con minter) | `0x35D2080f06c450ec9E74607f3683304e9760703d` | Sourcify exact match |
| PaymentGateway | `0xA974E07236C7F0C3E7CC311b7036209027f0c798` | Sourcify exact match |

- Deploy del NFT: `0x5affc84a3cc90adbd6fbcec6abadc01cfed5efa18827aabbf6b76869cb976ae5`
- `minter()` del NFT devuelve el gateway; `receiptURI()` = `ipfs://bafkreihdch7dp7tvg7ohlrsqyqmdr5kpw4pkcrxwag72zuzrbl22b36r6y`.
- Pago de prueba (`orden-1`, 10e18 al comercio `0x…bEEF`):
  - mint: `0x650c4a7c2564fcce8e859f843c0ffcb6ca4d129f35871c1303c3356e2762a692`
  - approve: `0x63c67c537e06be54fa670766fef8c3f2976d5657fb3c28247210cc735eafe91d`
  - **pay (para el Lab 6): `0x815b02000deb6709ff342d9a2062e775a530c0d8b7b5f2560393327e551a106c`**
- Resultado: `pending(comercio)` = 9.75e18, `accruedFees` = 0.25e18 (2,5 %), recibo #0 acuñado al pagador.

Links:
- https://base-sepolia.blockscout.com/address/0xA974E07236C7F0C3E7CC311b7036209027f0c798?tab=contract
- https://base-sepolia.blockscout.com/address/0x35D2080f06c450ec9E74607f3683304e9760703d?tab=contract
- https://base-sepolia.blockscout.com/tx/0x815b02000deb6709ff342d9a2062e775a530c0d8b7b5f2560393327e551a106c
