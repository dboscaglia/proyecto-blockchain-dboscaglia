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
