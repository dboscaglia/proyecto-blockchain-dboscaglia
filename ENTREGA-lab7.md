# Lab 7 — DApp end-to-end en Base Sepolia: notas para la entrega

## Contratos (Base Sepolia, chainId 84532)

| Contrato | Dirección |
|---|---|
| PagoToken | `0x4B2d60eB9366FAA9FC5f2cE2fC4bb1567858cA59` |
| PaymentReceipt | `0xe82AFba88B4EAd3b56ae7730ed45Ca6a0B9515C6` |
| PaymentGateway (v1, Parte A) | `0xd40f0E881A849Ffe8aAB9e9000F4b502253B88eb` |
| PaymentGateway v2 (con reembolsos, el que usa el frontend) | `0x6618aA98B17946Ee3f717EBa0381D03d2a2bB3Df` |

## Parte A: deploy completo con `script/Deploy.s.sol`

`forge script ... --broadcast --verify --verifier sourcify -vvvv` → `All (3) contracts were verified!`
(salida en `pasarela/lab7-deploy.txt`, hashes en `pasarela/broadcast/Deploy.s.sol/84532/run-latest.json`).

Pago de prueba con cast (10 PAGO al comercio `0x…bEEF`, orden `lab7-orden-1`):
- mint: `0xc00e87e1d801126f676368ee0107c8000d0acf0696325ac12b2267d4016fbda8`
- approve: `0xe4327ddd78382c46272f1b7627546a52d7da3fe3b8427c60d62487b73315e98d`
- pay: `0x2bb2f21edf008b257213c8b2989d74ccf7f10439578ec0e2b2d40962f7f7b20a`
- `minter()` = gateway; recibo #0 a `0x3E92…675A` con el URI del Lab 3; `pending(comercio)` = 9,75 PAGO; `accruedFees` = 0,25 PAGO.

## Parte B: frontend publicado

- URL pública (Vercel, Root Directory `web`, variables `NEXT_PUBLIC_*` cargadas en el proyecto): https://proyecto-blockchain-dboscaglia.vercel.app/
- Pago completo desde el navegador con una wallet distinta a la del deploy (`0x2363…326c`, a la que se le acuñaron PAGO con `pasarela/mint-a.sh`):
  - approve: [`0xcb50233b…fb2e`](https://sepolia.basescan.org/tx/0xcb50233b345fb37a3430a610d341bf9238ec36f6e383d1c4aa8be365331afb2e)
  - pay (10 PAGO, comisión 0,25, recibo #1): [`0x78eeab01…b561`](https://sepolia.basescan.org/tx/0x78eeab0172d8f2b193746d928037e9247d506dc965eaee322f9a1302da14b561)
  - `ownerOf(1)` del NFT = `0x236342721Fc8042AdA92B66F633D5658aFA4326c`.

## Parte C: gas y costo estimado en mainnet

Datos del día (lunes 7/12/2026, 17:19 UTC):

| Dato | Valor | Fuente |
|---|---|---|
| Gas Ethereum mainnet (Standard) | 0,299 gwei | https://etherscan.io/gastracker (consultado 7/12/2026 17:19 UTC) |
| Gas Base mainnet (Standard) | 0,005 gwei | https://basescan.org/gastracker (consultado 7/12/2026 17:19 UTC) |
| L1 data fee típico en Base mainnet | 3,6 × 10⁻⁹ ETH por transacción (mediana) | Recibos del bloque 67.368.025 de Base mainnet con `cast rpc eth_getBlockReceipts` contra https://mainnet.base.org (20 transacciones con `l1Fee`; p25–p75: 3,6–4,0 × 10⁻⁹ ETH) |
| Precio del ETH | US$ 1.457,16 | https://etherscan.io/chart/etherprice (encabezado de Etherscan, 7/12/2026 17:19 UTC) |

Fórmulas: Ethereum `costo_ETH = gasUsed × 0,299 / 1e9`; Base `costo_ETH = gasUsed × 0,005 / 1e9 + l1_data_fee`.

**Supuesto del L1 data fee (estimación):** para las operaciones chicas se usa la mediana observada en Base mainnet (3,6 × 10⁻⁹ ETH).
Los deploys mandan mucho más bytecode, así que esa mediana se escala por la relación entre el `l1Fee` del deploy y el de una
transacción chica (`approve`) en Base Sepolia. El `l1Fee` de la testnet depende del precio de los blobs de la testnet y no es
representativo de mainnet: solo se usa como proporción entre transacciones.

| Operación | gasUsed | Fuente del gasUsed | Ethereum (ETH) | Ethereum (USD) | Base (ETH) | Base (USD) | Ethereum / Base |
|---|---:|---|---:|---:|---:|---:|---:|
| Deploy PagoToken | 1.095.134 | [Base Sepolia](https://sepolia.basescan.org/tx/0x874cefb102c93825a01de88fca35d2532e5c5a8974b3e16c4f792515f68e1a1f) | 0,00032745 | 0,4771 | 0,000005602 | 0,008163 | 58× |
| Deploy PaymentReceipt | 1.438.439 | [Base Sepolia](https://sepolia.basescan.org/tx/0xc0fcc2644ebb20c6aeddee9688b09954fa696002fa973f475ee78c0c82ad5e20) | 0,00043009 | 0,6267 | 0,000007343 | 0,010700 | 59× |
| Deploy PaymentGateway | 845.476 | [Base Sepolia](https://sepolia.basescan.org/tx/0x4cbcea27bc52c75fba18bf15bbe79b63123d167f93cbed0a9ce5716f846fa65d) | 0,00025280 | 0,3684 | 0,000004316 | 0,006289 | 59× |
| setMinter | 47.323 | [Base Sepolia](https://sepolia.basescan.org/tx/0x90ac0109c5cfb583c3241b6a61770ad2353d5405102c555a242ca4d3c68f7a95) | 0,00001415 | 0,0206 | 0,000000240 | 0,000350 | 59× |
| setReceiptURI | 114.199 | [Base Sepolia](https://sepolia.basescan.org/tx/0xccf2a8f7823e0b3076c8bedf2c82548c37ba8e65487dbafe9c719d7623f87bb3) | 0,00003415 | 0,0498 | 0,000000576 | 0,000839 | 59× |
| mint PAGO | 36.411 | [Base Sepolia](https://sepolia.basescan.org/tx/0xc00e87e1d801126f676368ee0107c8000d0acf0696325ac12b2267d4016fbda8) | 0,00001089 | 0,0159 | 0,000000186 | 0,000271 | 59× |
| approve (cast) | 46.342 | [Base Sepolia](https://sepolia.basescan.org/tx/0xe4327ddd78382c46272f1b7627546a52d7da3fe3b8427c60d62487b73315e98d) | 0,00001386 | 0,0202 | 0,000000235 | 0,000343 | 59× |
| pay (cast) | 313.193 | [Base Sepolia](https://sepolia.basescan.org/tx/0x2bb2f21edf008b257213c8b2989d74ccf7f10439578ec0e2b2d40962f7f7b20a) | 0,00009364 | 0,1365 | 0,000001570 | 0,002287 | 60× |
| approve (app, smart account) | 209.640 | [Base Sepolia](https://sepolia.basescan.org/tx/0xab9aba22d0c757666570add6972ae3bd30cff2876ccf69a61a5b3d9ece062997) | 0,00006268 | 0,0913 | 0,000001053 | 0,001534 | 60× |
| pay (app, smart account) | 389.506 | [Base Sepolia](https://sepolia.basescan.org/tx/0x0ca3a57339b0ab295c710dca591644119112804d5f2751fc17a97472abfba5e2) | 0,00011646 | 0,1697 | 0,000001953 | 0,002846 | 60× |
| withdraw (comercio) | 43.541 | forge --gas-report (promedio) | 0,00001302 | 0,0190 | 0,000000221 | 0,000323 | 59× |
| withdrawFees (owner) | 51.481 | forge --gas-report (promedio) | 0,00001539 | 0,0224 | 0,000000261 | 0,000380 | 59× |
| pay (v2, guarda el pago) | 324.000 | [Base Sepolia](https://sepolia.basescan.org/tx/0xa1d1466f6c63763bd24f5d230b53ba0cbf2c37517d31cf8edcb6b7459b776aec) | 0,00009688 | 0,1412 | 0,000001624 | 0,002366 | 60× |
| refund (v2, comercio) | 50.845 | [Base Sepolia](https://sepolia.basescan.org/tx/0xf59f696b1d3425c2c0663b5af352b0e16b581670a001a20f7772668a58ea86c0) | 0,00001520 | 0,0222 | 0,000000258 | 0,000376 | 59× |

Las filas «app, smart account» son el mismo approve y pay hechos desde la interfaz con una wallet de cuenta inteligente, que suma el costo de su contrato intermediario.
Las filas «v2» son del gateway con reembolsos (extensión): `pay` sube ~11 k de gas porque guarda los datos del pago para poder reembolsarlo.

### Escenario de negocio: 1.000 pagos

Cada pago son dos transacciones del pagador: `approve` (46.342 gas) + `pay` (313.193 gas) = 359.535 gas (valores reales de Base Sepolia).

| Red | Costo por pago | 1.000 pagos | Sobre un pago promedio de US$ 20 |
|---|---:|---:|---:|
| Ethereum mainnet | 0,00010750 ETH = US$ 0,157 | US$ 157 | 0,78 % |
| Base mainnet | 0,000001805 ETH = US$ 0,00263 | US$ 2,63 | 0,013 % |

Supuesto: pago promedio de US$ 20 (un servicio de trazabilidad de un implante en KSM TRACE).

**¿Tiene sentido cobrar en cada red? ¿Quién absorbe el costo?**
Con el gas de hoy (0,299 gwei, muy bajo para Ethereum), un pago en mainnet cuesta ~US$ 0,16: el 0,78 % de un pago de US$ 20,
aceptable pero frágil. El costo es lineal en el precio del gas: si subiera a 10 gwei (hipótesis), cada pago costaría ~US$ 5,2
(26 % del monto) y cobrar pagos chicos dejaría de tener sentido. En Base el pago cuesta ~US$ 0,003 (0,013 %), unas 60 veces menos,
y sigue siendo despreciable aunque el gas se multiplique. En este diseño el gas de `approve` y `pay` lo paga quien paga; el comercio
solo paga `withdraw`, que gracias al patrón pull hace una vez para muchos pagos. En Ethereum el comercio tendría que subsidiarlo
(meta-transacciones o paymaster) o poner un monto mínimo; en Base el pagador lo puede absorber sin notarlo, o el comercio lo puede
patrocinar con un paymaster para mejorar la experiencia. `payWithPermit` ahorraría además la transacción de `approve`.

## Extensión: reembolsos con plazo

`refund(orderRef)` en `PaymentGateway`: el comercio puede devolver el neto de un pago al pagador dentro de los 7 días
(`REFUND_WINDOW`). La comisión no se devuelve. Se descuenta del saldo pendiente del comercio (si ya retiró, revierte con
`InsufficientPending`), no se puede reembolsar dos veces y funciona aunque la pasarela esté pausada. Emite `Refunded`.

- Tests: 8 nuevos (incluye fuzz y el borde del último segundo del plazo) y una acción `refund` en el handler de invariantes;
  50 tests en total, cobertura de `PaymentGateway.sol` 100 % (`pasarela/lab7-coverage.txt`, `pasarela/lab7-gas-report.txt`).
- Deploy del gateway v2 con `script/DeployGateway.s.sol` (mismo token y NFT; `setMinter` pasa al v2), verificado en Sourcify.
  Script: `pasarela/lab7-refund.sh`.
- Prueba en Base Sepolia (pagador y comercio = `0x3E92…675A`, para poder reembolsar con la misma cuenta):
  - pay 10 PAGO: [`0xa1d1466f…6aec`](https://sepolia.basescan.org/tx/0xa1d1466f6c63763bd24f5d230b53ba0cbf2c37517d31cf8edcb6b7459b776aec)
  - refund 9,75 PAGO: [`0xf59f696b…86c0`](https://sepolia.basescan.org/tx/0xf59f696b1d3425c2c0663b5af352b0e16b581670a001a20f7772668a58ea86c0)
  - Después: `payments(orden).refunded` = true, `pending(comercio)` = 0, `minter()` = gateway v2.
- Pago desde la URL de Vercel con el gateway v2 (frontend actualizado): [`0x55c2aea0…d808`](https://sepolia.basescan.org/tx/0x55c2aea0983a350f6d449b2e806de016a23f75b9435039ea0c33eb6a0e95d808)

## Respuestas

**1. ¿Qué parte del costo de una transacción en Base depende de Ethereum y por qué?**
El L1 data fee. Base es un rollup de OP Stack: publica los datos de cada transacción (comprimidos, como blobs) en Ethereum para heredar su seguridad y disponibilidad de datos, y le cobra al usuario ese espacio. Depende del base fee y del blob fee de Ethereum y del tamaño de la transacción: por eso un deploy paga mucho más L1 fee que un `approve`. Se ve en el recibo como `l1Fee`.

**2. ¿Por qué no podés usar el precio de gas de la testnet para estimar costos de producción?**
Porque en la testnet el ETH no vale nada, casi no hay demanda de espacio y el precio del gas está en el mínimo; el precio de los blobs de Sepolia tampoco refleja el de Ethereum. Lo único que se traslada es el gasUsed, porque la EVM ejecuta igual. El precio del gas, el L1 fee y el precio del ETH hay que tomarlos de mainnet el día del cálculo, con fuente.

**3. ¿Qué operación de tu DApp es la más cara en gas y cómo podrías reducirla?**
Sin contar los deploys, `pay` (~324 k de gas en la v2): la mayor parte es acuñar el NFT de recibo y guardar su URI completa por token, y en la v2 también guardar los datos del pago para el reembolso. Se reduce devolviendo una URI común en `tokenURI` en vez de guardarla por token, usando `_mint` en lugar de `_safeMint`, empaquetando mejor el struct del pago y usando `payWithPermit` para ahorrar el `approve` (~46 k).

**4. ¿Qué riesgos nuevos introduce operar en una L2 frente a Ethereum mainnet?**
El secuenciador es centralizado: puede caerse o censurar (queda la vía lenta de forzar la inclusión desde L1). Los retiros a L1 dependen del bridge y tienen 7 días de desafío. Los contratos del sistema son actualizables por un multisig o consejo de seguridad. El L1 fee varía con la congestión de Ethereum y puede haber reorgs antes de la finalidad en L1.

**5. ¿Qué cambiarías en el deploy para llevarlo a mainnet de forma segura?**
El owner pasaría a un multisig (Safe) con timelock para mint, comisión y pausa, y el script le transferiría la propiedad al final. Antes: auditoría, ensayo sobre un fork de mainnet (`anvil --fork-url`) y chequeo del `chainId` en el script. Usaría una stablecoin real (USDC) en lugar de un token con mint ilimitado, una wallet de hardware para el deploy y un plan de respuesta a incidentes con `pause`.
