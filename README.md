# Pasarela de pagos KSM TRACE

DApp de pagos con token ERC-20 sobre **Base Sepolia**: el cliente paga un servicio, el comercio cobra con patrón *pull*, la pasarela retiene una comisión y cada pago emite un **recibo NFT**. Incluye reembolsos con plazo.

- **Frontend publicado:** https://proyecto-blockchain-dboscaglia.vercel.app/
- **Autor:** Diego Boscaglia — Desarrollo de Aplicaciones y DApps Blockchain (UNLu)

## Caso de uso

KSM TRACE ofrece trazabilidad de implantes médicos. Las clínicas y distribuidores pagan cada servicio (registro y seguimiento de un implante) con un token estable de prueba (`PAGO`, 6 decimales, como USDC). El pago queda registrado en la cadena, el pagador recibe un NFT que funciona como comprobante verificable y el comercio retira lo cobrado cuando quiere.

## Modelo de negocio

| Actor | Qué hace | Qué paga / cobra |
|---|---|---|
| Pagador (clínica) | `approve` + `pay` desde el frontend | Paga el monto y el gas de sus transacciones |
| Comercio (KSM TRACE) | `withdraw` acumulado (pull); `refund` dentro de 7 días | Cobra el monto menos la comisión |
| Pasarela (owner) | Fija la comisión, pausa, `withdrawFees` | Cobra **2,5 %** (`feeBps = 250`, tope 10 %) de cada pago |

En Base un pago (`approve` + `pay`) cuesta ~US$ 0,003, el 0,013 % de un pago de US$ 20; en Ethereum mainnet ~US$ 0,16 (ver [comparativa de gas](#comparativa-de-gas)).

## Arquitectura

```mermaid
flowchart LR
  U[Pagador<br/>wallet] -->|1. approve| T[PagoToken<br/>ERC-20 + Permit]
  U -->|2. pay / payWithPermit| G[PaymentGateway<br/>Ownable · Pausable · ReentrancyGuard]
  G -->|safeTransferFrom| T
  G -->|mintReceipt| R[PaymentReceipt<br/>ERC-721 recibo]
  R -->|NFT| U
  M[Comercio] -->|withdraw · refund| G
  O[Owner] -->|setFeeBps · pause · withdrawFees| G
  FE[Frontend Next.js<br/>wagmi + RainbowKit<br/>Vercel] -.lee saldo / envía tx.-> G
  FE -.-> T
```

| Contrato | Rol |
|---|---|
| [`PagoToken`](pasarela/src/PagoToken.sol) | ERC-20 con `permit` (EIP-2612); `mint` solo del owner |
| [`PaymentReceipt`](pasarela/src/PaymentReceipt.sol) | ERC-721; solo el `minter` (la pasarela) acuña recibos |
| [`PaymentGateway`](pasarela/src/PaymentGateway.sol) | Cobra, separa comisión, acumula saldos (pull), emite el recibo, reembolsa |

## Contratos en Base Sepolia (chainId 84532)

Todos verificados en Sourcify (`exact_match`) y visibles con código en Blockscout.

| Contrato | Dirección |
|---|---|
| PagoToken | [`0x4B2d60eB9366FAA9FC5f2cE2fC4bb1567858cA59`](https://base-sepolia.blockscout.com/address/0x4B2d60eB9366FAA9FC5f2cE2fC4bb1567858cA59?tab=contract) |
| PaymentReceipt | [`0xe82AFba88B4EAd3b56ae7730ed45Ca6a0B9515C6`](https://base-sepolia.blockscout.com/address/0xe82AFba88B4EAd3b56ae7730ed45Ca6a0B9515C6?tab=contract) |
| **PaymentGateway v2** (con reembolsos, el que usa el frontend) | [`0x6618aA98B17946Ee3f717EBa0381D03d2a2bB3Df`](https://base-sepolia.blockscout.com/address/0x6618aA98B17946Ee3f717EBa0381D03d2a2bB3Df?tab=contract) |
| PaymentGateway v1 (Lab 7, sin reembolsos, ya no es minter) | [`0xd40f0E881A849Ffe8aAB9e9000F4b502253B88eb`](https://base-sepolia.blockscout.com/address/0xd40f0E881A849Ffe8aAB9e9000F4b502253B88eb?tab=contract) |

## Seguridad

- **CEI:** `pay`, `refund`, `withdraw` y `withdrawFees` actualizan el estado antes de transferir.
- **ReentrancyGuard:** `nonReentrant` en `pay`, `refund`, `withdraw` y `withdrawFees`.
- **Pausable:** el owner puede pausar los pagos; `withdraw` y `refund` siguen funcionando para no bloquear fondos.
- **Control de acceso:** `Ownable` en configuración y comisiones; solo la pasarela acuña recibos; solo el comercio de un pago puede reembolsarlo.
- **Tokens:** `SafeERC20`; saldos con patrón pull (el comercio retira, la pasarela no empuja fondos).

### Slither ([salida completa](pasarela/reportes/slither.txt))

`slither . --filter-paths "lib|test|script"` → 102 detectores, 5 resultados:

| # | Detector | Dónde | Clasificación | Justificación |
|---|---|---|---|---|
| 1 | missing-zero-check | `PaymentReceipt.setMinter` | Bajo · aceptado | Solo el owner lo llama y puede corregirlo con otra llamada; el contrato ya está desplegado. |
| 2 | reentrancy-benign | `PaymentGateway.payWithPermit` | Falso positivo | La llamada previa es `permit` sobre nuestro propio token; `pay` es `nonReentrant` y sigue CEI. |
| 3 | reentrancy-events | `PaymentGateway.payWithPermit` | Informativo | El evento se emite después de acuñar el recibo para incluir su `receiptId`; mismo análisis que #2. |
| 4 | timestamp | `PaymentGateway.refund` | Informativo · aceptado | El plazo es de 7 días; la manipulación posible del timestamp (segundos) es irrelevante. |
| 5 | missing-inheritance | `PaymentReceipt` / `IReceiptNFT` | Informativo | La interfaz mínima vive en el gateway para no acoplar los contratos. |

### Aderyn ([salida completa](pasarela/reportes/aderyn.md))

Aderyn fue retirado por Cyfrin (repositorio archivado, sin binarios), así que se compiló desde el código fuente (v0.6.8, `cargo build --release`). `aderyn . --src src` → 1 High y 7 Low:

| # | Hallazgo | Dónde | Clasificación | Justificación |
|---|---|---|---|---|
| H-1 | Storage array edited with memory | `PaymentReceipt.mintReceipt` (`_setTokenURI(tokenId, receiptURI)`) | Falso positivo | Se pasa el URI común (storage) a un parámetro `memory` a propósito: se copia el valor y se guarda en el token. No se busca modificar `receiptURI`; un test verifica el `tokenURI` del recibo acuñado. |
| L-1 | Centralization risk | `onlyOwner` en token, NFT y gateway | Aceptado (por diseño) | En mainnet el owner sería un multisig con timelock. |
| L-2 | Large numeric literal | `amount * feeBps / 10_000` | Informativo | Es la base de puntos básicos; ya usa separador `_`. |
| L-3 | `nonReentrant` no es el primer modificador | `pay`, `withdrawFees` | Informativo | Los modificadores previos (`whenNotPaused`, `onlyOwner`) no hacen llamadas externas. |
| L-4 | PUSH0 opcode | `pragma ^0.8.24` | No aplica | Base soporta PUSH0 (Shanghai). |
| L-5 | State change without event | `PaymentReceipt.setReceiptURI` | Bajo · aceptado | Solo owner; mejora posible: emitir un evento. |
| L-6 | Address set without checks | `PaymentReceipt.setMinter` | Bajo · aceptado | Igual que el hallazgo 1 de Slither. |
| L-7 | Pragma no fijo | `^0.8.24` | Informativo | Se compila siempre con `solc = 0.8.24` (foundry.toml); para mainnet conviene fijarlo. |

La auditoría completa con Slither del Lab 4 está en [`Entrega-Lab4-Auditoria.docx`](Entrega-Lab4-Auditoria.docx).

## Tests

51 tests en verde: unitarios, fuzz (256 runs) e invariantes (64 runs × 50 de profundidad, con handler).

| Contrato | Líneas | Ramas | Funciones |
|---|---:|---:|---:|
| PagoToken | 100 % | — | 100 % |
| PaymentReceipt | 100 % | 100 % | 100 % |
| PaymentGateway | 100 % | 100 % | 100 % |

Invariantes: el saldo de la pasarela es exactamente lo que entró menos lo que salió, y siempre alcanza para pagar lo que debe (saldos de comercios + comisiones).

Reportes: [`forge-test.txt`](pasarela/reportes/forge-test.txt) · [`coverage.txt`](pasarela/reportes/coverage.txt) · [`gas-report.txt`](pasarela/reportes/gas-report.txt).
(`ImplantTraceToken` es el ejercicio de personalización del Lab 2 y no forma parte de la pasarela.)

## Cómo correrlo

Requisitos: [Foundry](https://book.getfoundry.sh/), Node 20+.

```bash
# Contratos
cd pasarela
forge install            # dependencias (forge-std, openzeppelin)
forge build
forge test               # unit + fuzz + invariant
forge coverage --no-match-coverage "script|test"
forge test --gas-report

# Frontend
cd ../web
cp .env.example .env.local   # completar NEXT_PUBLIC_WC_PROJECT_ID (Reown)
npm install
npm run dev                  # http://localhost:3000
```

## Cómo desplegar

Sin claves privadas en el repo: se firma con un keystore cifrado de Foundry y las variables van en `pasarela/.env` (en `.gitignore`; ver [`.env.example`](pasarela/.env.example)).

```bash
cast wallet import curso-dapps --interactive        # una sola vez: guarda la clave cifrada
cd pasarela && cp .env.example .env                 # RPC y OWNER_ADDRESS
source .env
forge script script/Deploy.s.sol --rpc-url base_sepolia \
  --account curso-dapps --sender $OWNER_ADDRESS \
  --broadcast --verify --verifier sourcify --chain 84532
```

`Deploy.s.sol` despliega token, NFT y pasarela, hace `setMinter(gateway)` y `setReceiptURI`. Para desplegar solo una pasarela nueva sobre el mismo token y NFT: `script/DeployGateway.s.sol` (lo usa [`lab7-refund.sh`](pasarela/lab7-refund.sh)).

Frontend: Vercel con Root Directory `web` y las variables `NEXT_PUBLIC_*` de [`web/.env.example`](web/.env.example).

## Comparativa de gas

gasUsed real de Base Sepolia; precios de Ethereum y Base mainnet del 7/12/2026. Tabla completa con fuentes: [`pasarela/lab7-tabla-gas.md`](pasarela/lab7-tabla-gas.md).

| Operación | gasUsed | Ethereum (USD) | Base (USD) |
|---|---:|---:|---:|
| approve | 46.342 | 0,0202 | 0,000343 |
| pay (v1) | 313.193 | 0,1365 | 0,002287 |
| pay (v2, guarda el pago) | 324.000 | 0,1412 | 0,002366 |
| refund | 50.845 | 0,0222 | 0,000376 |
| withdraw | 43.541 | 0,0190 | 0,000323 |

**Metodología:** Ethereum `costo = gasUsed × 0,299 gwei`; Base `costo = gasUsed × 0,005 gwei + L1 data fee` (mediana de 3,6 × 10⁻⁹ ETH observada en Base mainnet). ETH = US$ 1.457,16. **Fuentes:** etherscan.io/gastracker, basescan.org/gastracker, recibos del bloque 67.368.025 de Base mainnet (`eth_getBlockReceipts`), precio del ETH de Etherscan.

## Extensión propia: reembolsos con plazo

`refund(orderRef)`: el comercio devuelve el neto de un pago al pagador dentro de **7 días** (`REFUND_WINDOW`). La comisión no se devuelve; revierte si el pago no existe, si no lo pide el comercio de ese pago, si ya se reembolsó, si venció el plazo o si el comercio ya retiró esos fondos. Funciona aunque la pasarela esté pausada y emite `Refunded`.

- 8 tests (incluye fuzz y el último segundo del plazo) y una acción `refund` en el handler de invariantes.
- Probado en Base Sepolia: [pay](https://sepolia.basescan.org/tx/0xa1d1466f6c63763bd24f5d230b53ba0cbf2c37517d31cf8edcb6b7459b776aec) y [refund](https://sepolia.basescan.org/tx/0xf59f696b1d3425c2c0663b5af352b0e16b581670a001a20f7772668a58ea86c0).

## Estructura

```
pasarela/   contratos (src), tests (test), scripts de deploy (script), reportes
web/        frontend Next.js publicado en Vercel
entrega/    capturas de las entregas
ENTREGA-lab*.md, Entrega-Lab*.docx   entregas de cada laboratorio
```
