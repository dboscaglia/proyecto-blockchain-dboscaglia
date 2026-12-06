#!/usr/bin/env bash
# Lab 5: deploy del NFT nuevo + PaymentGateway en Base Sepolia, verificación y pago de prueba.
# Uso desde PowerShell, en la carpeta del proyecto:  bash pasarela/lab5.sh
# Si se corta, volvé a correrlo: retoma desde el último paso hecho (estado en lab5-estado.txt).
set -euo pipefail
export PATH="$HOME/.foundry/bin:$PATH"
cd "$(dirname "$0")"

CUENTA="curso-dapps"
ESTADO="lab5-estado.txt"
SALIDAS="lab5-salidas.txt"
MERCHANT="0x000000000000000000000000000000000000bEEF"   # comercio de prueba
MONTO="10000000000000000000"

# .env sin secretos (está en .gitignore)
cat > .env <<ENV
BASE_SEPOLIA_RPC_URL=https://sepolia.base.org
OWNER_ADDRESS=0x3E92219A4CD8FEfa888ef2Cb2cb11a5b57B9675A
TOKEN_ADDRESS=0x492460513C457bcEF342681e8112ecA4aD69BdCC
ENV
[ -f "$ESTADO" ] && source "$ESTADO"
[ -n "${RECEIPT_ADDRESS:-}" ] && echo "RECEIPT_ADDRESS=$RECEIPT_ADDRESS" >> .env
set -a; source .env; set +a
RPC="$BASE_SEPOLIA_RPC_URL"
guardar() { echo "$1=$2" >> "$ESTADO"; export "$1=$2"; }
hash_de() { grep -oE '"transactionHash":"0x[0-9a-f]{64}"' | head -1 | grep -oE '0x[0-9a-f]{64}'; }
verificado() { curl -sf --max-time 20 "https://sourcify.dev/server/check-by-addresses?addresses=$1&chainIds=84532" | grep -q '"perfect"\|"partial"'; }

echo "== 1/7 Contraseña de '$CUENTA' (se pide UNA sola vez) =="
PWFILE=$(mktemp /dev/shm/pw.XXXXXX); chmod 600 "$PWFILE"; trap 'rm -f "$PWFILE"' EXIT
for intento in 1 2 3; do
  read -rsp "Contraseña (no se ve al escribir): " PW; echo
  printf '%s' "$PW" > "$PWFILE"; unset PW
  if cast wallet address --account "$CUENTA" --password-file "$PWFILE" >/dev/null 2>&1; then
    echo "Contraseña correcta."; break
  fi
  echo "Contraseña incorrecta (intento $intento de 3)."
  [ "$intento" = 3 ] && { echo "!! Revisá la contraseña de '$CUENTA' y volvé a correr el script."; exit 1; }
done
W=(--account "$CUENTA" --password-file "$PWFILE")

echo; echo "== 2/7 Tests =="
forge test | tail -3

echo; echo "== 3/7 Deploy + verificación del PaymentReceipt nuevo =="
if [ -z "${RECEIPT_ADDRESS:-}" ]; then
  OUT=$(forge create src/PaymentReceipt.sol:PaymentReceipt --rpc-url "$RPC" "${W[@]}" \
        --broadcast --verify --verifier sourcify --chain 84532 \
        --constructor-args "$OWNER_ADDRESS" 2>&1 | tee /dev/stderr) || true
  ADDR=$(echo "$OUT" | grep -oE 'Deployed to: 0x[0-9a-fA-F]{40}' | grep -oE '0x[0-9a-fA-F]{40}' || true)
  [ -z "$ADDR" ] && { echo "!! El deploy falló. Revisá el mensaje de arriba y volvé a correr el script."; exit 1; }
  guardar RECEIPT_ADDRESS "$ADDR"
  guardar RECEIPT_TX "$(echo "$OUT" | grep -oE 'Transaction hash: 0x[0-9a-f]{64}' | grep -oE '0x[0-9a-f]{64}')"
  echo "RECEIPT_ADDRESS=$RECEIPT_ADDRESS" >> .env
fi
echo "RECEIPT_ADDRESS=$RECEIPT_ADDRESS"

echo; echo "== 4/7 DeployGateway: simulación (sin broadcast) y deploy =="
if [ -z "${GATEWAY_ADDRESS:-}" ]; then
  forge script script/DeployGateway.s.sol --rpc-url "$RPC" "${W[@]}" --sender "$OWNER_ADDRESS" 2>&1 | tee lab5-dry-run.txt | tail -8
  forge script script/DeployGateway.s.sol --rpc-url "$RPC" "${W[@]}" --sender "$OWNER_ADDRESS" \
    --broadcast --verify --verifier sourcify --chain 84532 2>&1 | tee lab5-deploy.txt | tail -15 || true
  ADDR=$(grep -oE 'PaymentGateway: 0x[0-9a-fA-F]{40}' lab5-deploy.txt | grep -oE '0x[0-9a-fA-F]{40}' | tail -1 || true)
  [ -z "$ADDR" ] && { echo "!! El deploy del gateway falló. Mirá pasarela/lab5-deploy.txt y volvé a correr."; exit 1; }
  guardar GATEWAY_ADDRESS "$ADDR"
fi
echo "GATEWAY_ADDRESS=$GATEWAY_ADDRESS"

echo; echo "== 5/7 Verificación en Sourcify =="
for par in "$RECEIPT_ADDRESS src/PaymentReceipt.sol:PaymentReceipt" "$GATEWAY_ADDRESS src/PaymentGateway.sol:PaymentGateway"; do
  set -- $par
  for i in 1 2 3; do
    verificado "$1" && { echo "OK verificado: $1"; break; }
    echo "  $1 todavía no figura verificado; reintento con forge verify-contract (espera 60 s)..."
    sleep 60
    forge verify-contract "$1" "$2" --verifier sourcify --chain 84532 --rpc-url "$RPC" --guess-constructor-args 2>&1 | tail -2 || true
  done
done

echo; echo "== 6/7 Pago de prueba (mint, approve, pay) =="
if [ -z "${PAY_TX:-}" ]; then
  [ -z "${MINT_TX:-}" ] && guardar MINT_TX "$(cast send "$TOKEN_ADDRESS" "mint(address,uint256)" "$OWNER_ADDRESS" "$MONTO" --rpc-url "$RPC" "${W[@]}" --json | hash_de)"
  [ -z "${APPROVE_TX:-}" ] && guardar APPROVE_TX "$(cast send "$TOKEN_ADDRESS" "approve(address,uint256)" "$GATEWAY_ADDRESS" "$MONTO" --rpc-url "$RPC" "${W[@]}" --json | hash_de)"
  guardar PAY_TX "$(cast send "$GATEWAY_ADDRESS" "pay(address,uint256,bytes32)" "$MERCHANT" "$MONTO" "$(cast keccak "orden-1")" --rpc-url "$RPC" "${W[@]}" --json | hash_de)"
fi
echo "PAY_TX=$PAY_TX"

echo; echo "== 7/7 Comprobaciones =="
{
  echo "\$ cast call \$RECEIPT_ADDRESS \"minter()(address)\""; cast call "$RECEIPT_ADDRESS" "minter()(address)" --rpc-url "$RPC"
  echo "\$ cast call \$RECEIPT_ADDRESS \"receiptURI()(string)\""; cast call "$RECEIPT_ADDRESS" "receiptURI()(string)" --rpc-url "$RPC"
  echo "\$ cast call \$GATEWAY_ADDRESS \"pending(address)(uint256)\" $MERCHANT"; cast call "$GATEWAY_ADDRESS" "pending(address)(uint256)" "$MERCHANT" --rpc-url "$RPC"
  echo "\$ cast call \$GATEWAY_ADDRESS \"accruedFees()(uint256)\""; cast call "$GATEWAY_ADDRESS" "accruedFees()(uint256)" --rpc-url "$RPC"
  echo "\$ cast call \$RECEIPT_ADDRESS \"ownerOf(uint256)(address)\" 0"; cast call "$RECEIPT_ADDRESS" "ownerOf(uint256)(address)" 0 --rpc-url "$RPC"
} | tee "$SALIDAS"

echo; echo "================ LISTO ================"
cat "$ESTADO"
echo "Avisale a Claude."
