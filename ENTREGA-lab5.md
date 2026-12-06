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
