#!/usr/bin/env bash
# Deploy + verificación + transfer + approve de PagoToken en Base Sepolia.
# Uso (dentro de WSL, en la carpeta pasarela):  bash entregar.sh
set -euo pipefail
export PATH="$HOME/.foundry/bin:$PATH"
cd "$(dirname "$0")"

CUENTA="curso-dapps"
SENDER="0x3e92219a4cd8fefa888ef2cb2cb11a5b57b9675a"
RPC="https://sepolia.base.org"
BLOCKSCOUT="https://base-sepolia.blockscout.com"
SUPPLY="1000000000000"   # 1_000_000e6 (6 decimales)

echo "== 1/5 Tests =="
forge test

echo
read -rp "Dirección DESTINO para transfer/approve (Enter = 0x...dEaD): " DESTINO
DESTINO="${DESTINO:-0x000000000000000000000000000000000000dEaD}"

echo
echo "== 2/5 Deploy (te pide la contraseña de '$CUENTA') =="
forge script script/DeployPagoToken.s.sol:DeployPagoToken \
  --rpc-url "$RPC" --account "$CUENTA" --sender "$SENDER" --broadcast

RUN="broadcast/DeployPagoToken.s.sol/84532/run-latest.json"
TOKEN=$(grep -m1 '"contractAddress"' "$RUN" | grep -oE '0x[0-9a-fA-F]{40}')
DEPLOY_HASH=$(grep -m1 '"hash"' "$RUN" | grep -oE '0x[0-9a-fA-F]{64}')
echo "Contrato: $TOKEN"
echo "Tx deploy: $DEPLOY_HASH"

echo
echo "== 3/5 Verificación en Blockscout =="
sleep 10
forge verify-contract "$TOKEN" src/PagoToken.sol:PagoToken \
  --chain 84532 --verifier blockscout --verifier-url "$BLOCKSCOUT/api/" \
  --constructor-args "$(cast abi-encode 'constructor(address,uint256)' "$SENDER" "$SUPPLY")" \
  --watch || echo "!! La verificación falló: volvé a correr solo este paso más tarde."

echo
echo "== 4/5 Transfer 100 PAGO (contraseña de nuevo) =="
TRANSFER_HASH=$(cast send "$TOKEN" "transfer(address,uint256)" "$DESTINO" 100000000 \
  --rpc-url "$RPC" --account "$CUENTA" --json | grep -oE '"transactionHash":"0x[0-9a-f]{64}"' | grep -oE '0x[0-9a-f]{64}')
echo "Tx transfer: $TRANSFER_HASH"

echo
echo "== 5/5 Approve 50 PAGO (contraseña de nuevo) =="
APPROVE_HASH=$(cast send "$TOKEN" "approve(address,uint256)" "$DESTINO" 50000000 \
  --rpc-url "$RPC" --account "$CUENTA" --json | grep -oE '"transactionHash":"0x[0-9a-f]{64}"' | grep -oE '0x[0-9a-f]{64}')
echo "Tx approve: $APPROVE_HASH"

cat > datos-entrega.txt <<EOF
Contrato PagoToken: $TOKEN
Explorador:         $BLOCKSCOUT/address/$TOKEN?tab=contract
Tx deploy:          $DEPLOY_HASH
Tx transfer:        $TRANSFER_HASH
Tx approve:         $APPROVE_HASH
Destino usado:      $DESTINO
EOF

echo
echo "================ LISTO ================"
cat datos-entrega.txt
echo "(guardado en pasarela/datos-entrega.txt)"
