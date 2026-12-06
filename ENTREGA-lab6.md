# Lab 6 — Frontend de la pasarela: notas para la entrega

- App: `web/` (Next.js 16 + wagmi 2 + viem 2 + RainbowKit 2), rama `lab6-frontend`.
- Mint de 100 PAGO (terminal, `pasarela/lab6.sh`): `0x73dfc2a3e99c3270220f0814233ed93300000c5dabca9c2b1fd065e1c4668f40`
- Saldo con `cast call balanceOf` = 999999.999 PAGO, igual al de la app.
- Pago de 10 PAGO desde la app:
  - approve: `0xab9aba22d0c757666570add6972ae3bd30cff2876ccf69a61a5b3d9ece062997` (bloque 68229989)
  - pay: `0x0ca3a57339b0ab295c710dca591644119112804d5f2751fc17a97472abfba5e2` (bloque 68230095)
  - Evento `PaymentReceived` en los logs del pay; recibo NFT #2 acuñado a `0x3E92…675A`.
  - https://sepolia.basescan.org/tx/0x0ca3a57339b0ab295c710dca591644119112804d5f2751fc17a97472abfba5e2
- Pago previo de 0.001 PAGO desde la app: recibo NFT #1.
- Orden repetida: `cast call pay(...)` con `keccak256("orden-1")` → `OrderAlreadyPaid(0x2cec…036a)`.
- `npm run build`: sin errores (`pasarela/lab6-build.txt`).
