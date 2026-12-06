# Lab 5 — PaymentGateway: notas para el informe

## ¿Por qué `bound` y no `vm.assume` para el monto?

`vm.assume` descarta la entrada y Foundry genera otra. Con un `uint256` al azar, casi ningún valor
cae entre 1 y 1_000e18 (≈2^70 de 2^256), así que se descartarían prácticamente todas las corridas
y el test fallaría por `max_test_rejects` o casi no probaría nada. `bound` en cambio *mapea* cualquier
valor al rango con aritmética modular: no descarta ninguna corrida, las 256 prueban algo útil y sigue
cubriendo los bordes (1 y 1_000e18). `vm.assume` conviene solo cuando el descarte es raro, como
`stranger != merchant` (1 caso en 2^160).
