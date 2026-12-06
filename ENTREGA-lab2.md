# Entrega Lab 2 — PagoToken (borrador para el PDF)

**Integrantes:** _completar_

---

## 1. Repositorio

https://github.com/dboscaglia/proyecto-blockchain-dboscaglia/tree/lab2

- Contrato: `pasarela/src/PagoToken.sol`
- Tests: `pasarela/test/PagoToken.t.sol`
- Script de deploy: `pasarela/script/DeployPagoToken.s.sol`
- No hay claves privadas ni `.env` en el repo (`.env` está en `.gitignore`).

## 2. Contrato en Base Sepolia

- Dirección: `0x492460513C457bcEF342681e8112ecA4aD69BdCC`
- Explorador (verificado en Blockscout, full match, Solc 0.8.39): https://base-sepolia.blockscout.com/address/0x492460513C457bcEF342681e8112ecA4aD69BdCC?tab=contract
- Owner: `0x3E92219A4CD8FEfa888ef2Cb2cb11a5b57B9675A`

## 3. Hashes de transacciones

| Acción | Hash |
|---|---|
| Deploy | [`0xaa5d279b347d18b01f4aceb89e105d7ae3113a0e4f3c95299b03117aa43a8a2b`](https://base-sepolia.blockscout.com/tx/0xaa5d279b347d18b01f4aceb89e105d7ae3113a0e4f3c95299b03117aa43a8a2b) |
| `transfer` 100 PAGO (cast) | [`0x5d0c4320c78aa38621d176107ca4f9ec876ac2fc25a81356336f712a204662c2`](https://base-sepolia.blockscout.com/tx/0x5d0c4320c78aa38621d176107ca4f9ec876ac2fc25a81356336f712a204662c2) |
| `approve` 50 PAGO (cast) | [`0xb686392e1881efcf956283be09541d068adea0921a9f924015afd5ec786b31d7`](https://base-sepolia.blockscout.com/tx/0xb686392e1881efcf956283be09541d068adea0921a9f924015afd5ec786b31d7) |

Comandos usados:
```bash
cast send $TOKEN "transfer(address,uint256)" 0x000000000000000000000000000000000000dEaD 100000000 --rpc-url https://sepolia.base.org --account curso-dapps
cast send $TOKEN "approve(address,uint256)"  0x000000000000000000000000000000000000dEaD 50000000  --rpc-url https://sepolia.base.org --account curso-dapps
```

## 4. `forge test -vv` y reporte de gas

Pegar el contenido de `pasarela/forge-test-vv.txt` (21 tests, 0 fallidos) y de `pasarela/gas-token.txt`.

## 5. Captura

Captura de la pestaña **Contract** en Blockscout, con el código fuente visible.

## 6. Respuestas

**¿Por qué esos decimales y ese suministro? ¿Cómo cambia la lectura en el frontend?**
Elegí 6 decimales, como USDC, porque PagoToken representa dinero y con 6 decimales alcanza para centavos con margen de sobra. Además, los montos quedan alineados con las stablecoins que una pasarela real va a manejar. El suministro inicial es 1.000.000 PAGO (`1_000_000e6` unidades mínimas): alcanza para probar muchos pagos y es fácil de leer. On-chain todo se guarda en unidades enteras, así que el frontend tiene que dividir por `10**decimals()`: `1500000` se muestra como 1,5 PAGO, pero con 18 decimales sería 0,0000000000015. Si se usan decimales equivocados, los montos que se muestran o se cobran salen mal en varios órdenes de magnitud.

**¿Qué resuelve `permit` frente a `approve` y qué cuidado hay que tener con las firmas?**
Con `approve`, el usuario tiene que mandar una transacción on-chain y tener ETH para el gas antes de poder pagar. Con `permit` (EIP-2612), firma un mensaje off-chain y cualquiera, por ejemplo la pasarela, lo envía y paga el gas. Hay que cuidar que la firma tenga un `deadline` corto y un monto acotado (nada de montos infinitos), y que el dominio EIP-712 (nombre, chainId, contrato) sea el correcto. El nonce evita que la misma firma se use dos veces, pero una firma filtrada sirve hasta que vence. Por eso nunca hay que firmar mensajes que no se entienden: es un vector de phishing común.

**¿Qué pasa con el gas con `approve` + `transferFrom`? ¿Cómo lo mejora `permit`?**
Son dos transacciones separadas, cada una con su costo base de 21.000 gas. En mis tests, `approve` cuesta ~46.900 gas y `transferFrom` ~42.000 de promedio (hasta ~58.400 cuando el receptor no tenía saldo). Además, el usuario espera dos confirmaciones y paga las dos. Con `permit`, el usuario firma gratis off-chain y la pasarela puede ejecutar `permit` + `transferFrom` en una sola transacción: un solo costo base, una sola confirmación, y el usuario no necesita ETH. El costo total baja y la experiencia de pago se parece a la de una tarjeta.

**¿Quién puede acuñar tokens y qué riesgo implica para quien los recibe?**
Solo el `owner` (la cuenta que desplegó el contrato) puede llamar a `mint`, porque está protegido con `onlyOwner`. El riesgo es la centralización: el owner puede emitir tokens sin límite e inflar el suministro, y así diluir el valor de lo que recibe un comercio. Si roban la clave del owner, el atacante puede acuñar a voluntad. Para mitigarlo se puede usar una multisig como owner, poner un tope de suministro (`ERC20Capped`), agregar un timelock, o renunciar a la propiedad (`renounceOwnership`) si no hace falta emitir más.

**¿Diferencia entre desplegado y verificado? ¿Por qué importa para un comercio?**
Un contrato desplegado es solo bytecode en la cadena: nadie puede leer qué hace sin descompilarlo. Uno verificado tiene publicado el código fuente, y el explorador comprobó que al compilarlo da exactamente ese bytecode. Así cualquiera puede auditar que no haya mint oculto, comisiones escondidas o funciones para congelar fondos. Para un comercio que va a recibir pagos en PagoToken, la verificación es la base de la confianza: le permite leer las reglas reales del token en vez de creer en la palabra del desarrollador.
