## Foundry

**Foundry is a blazing fast, portable and modular toolkit for Ethereum application development written in Rust.**

Foundry consists of:

- **Forge**: Ethereum testing framework (like Truffle, Hardhat and DappTools).
- **Cast**: Swiss army knife for interacting with EVM smart contracts, sending transactions and getting chain data.
- **Anvil**: Local Ethereum node, akin to Ganache, Hardhat Network.
- **Chisel**: Fast, utilitarian, and verbose solidity REPL.

## Documentation

https://book.getfoundry.sh/

## Usage

### Build

```shell
$ forge build
```

### Test

```shell
$ forge test
```

### Format

```shell
$ forge fmt
```

### Gas Snapshots

```shell
$ forge snapshot
```

### Anvil

```shell
$ anvil
```

### Deploy

```shell
$ forge script script/Counter.s.sol:CounterScript --rpc-url <your_rpc_url> --private-key <your_private_key>
```

### Cast

```shell
$ cast <subcommand>
```

### Help

```shell
$ forge --help
$ anvil --help
$ cast --help
```
## Rol del Token y Personalización (Parte B)

### Rol del token en la arquitectura
Para este proyecto considero que no es necesario desarrollar un token ERC-20 propio. La plataforma no necesita una criptomoneda para identificar implantes, registrar movimientos ni verificar controles de calidad. Cada implante se identifica mediante un ID único y su información se almacena en una estructura de datos dentro de un Smart Contract. El uso de un token propio agregaría complejidad técnica y regulatoria sin generar un beneficio concreto para el funcionamiento de la solución. Las operaciones comerciales podrían continuar realizándose mediante transferencias bancarias y medios de pago tradicionales. Blockchain se utilizaría exclusivamente como infraestructura de trazabilidad y verificación.

### Personalización aplicada al contrato (`src/ImplantTraceToken.sol`)
* **Nombre y símbolo:** **Implant Traceability Token (`ITRC`)**. Se reemplazó *Pago Token / PGT* por una denominación coherente con el dominio de trazabilidad del sistema, evitando connotaciones de moneda especulativa o token de pago comercial.
* **Decimales (`18`):** Se mantienen **18 decimales** (estándar por defecto de ERC-20 en OpenZeppelin), conservando compatibilidad plena con herramientas, billeteras y librerías del ecosistema EVM sin introducir escalas atípicas.
* **Suministro inicial y receptor:** El suministro inicial (`initialSupply`) se acuña en el constructor y se asigna íntegramente a `initialOwner` (la cuenta administradora/operadora responsable del despliegue), sin requerir esquemas de distribución comercial.
* **Función `mint` (eliminada):** Se decidió **sacar `mint`** para mantener un suministro fijo desde el despliegue y no incorporar privilegios adicionales de emisión que aumenten la superficie de control/riesgo del `owner` ni la complejidad del contrato, ya que el registro y control de los implantes se resuelven mediante estructuras de datos en el Smart Contract y no mediante emisión de tokens.