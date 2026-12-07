#!/usr/bin/env bash
# Lab 7 (extensión): despliega el PaymentGateway v2 con reembolsos, lo hace minter del NFT, paga y reembolsa.
# El token y el NFT del Lab 7 no cambian. Uso desde PowerShell:  bash pasarela/lab7-refund.sh
# Si se corta, volvé a correrlo: retoma desde el último paso (estado en lab7-refund-estado.txt).
set -euo pipefail
export PATH="$HOME/.foundry/bin:$PATH"
cd "$(dirname "$0")"
set -a; source .env; set +a
source lab7-estado.txt                       # TOKEN y NFT del deploy de la Parte A
export TOKEN_ADDRESS=$TOKEN RECEIPT_ADDRESS=$NFT
R="$BASE_SEPOLIA_RPC_URL"; ESTADO=lab7-refund-estado.txt; MONTO=10000000
[ -f "$ESTADO" ] && source "$ESTADO"
guardar() { echo "$1=$2" >> "$ESTADO"; export "$1=$2"; }
gas_de() { cast to-dec "$(cast receipt "$1" gasUsed --rpc-url "$R")"; }
hash_de() { grep -oE '"transactionHash":"0x[0-9a-f]{64}"' | head -1 | grep -oE '0x[0-9a-f]{64}'; }
verificado() { curl -sf --max-time 20 "https://sourcify.dev/server/v2/contract/84532/$1" | grep -qE '"match":"(exact_)?match"'; }

PWFILE=$(mktemp /dev/shm/pw.XXXXXX); chmod 600 "$PWFILE"; trap 'rm -f "$PWFILE"' EXIT
for intento in 1 2 3; do
  read -rsp "Contraseña de curso-dapps (no se ve al escribir): " PW; echo
  printf '%s' "$PW" > "$PWFILE"; unset PW
  cast wallet address --account curso-dapps --password-file "$PWFILE" >/dev/null 2>&1 && { echo "Contraseña correcta."; break; }
  echo "Contraseña incorrecta (intento $intento de 3)."; [ "$intento" = 3 ] && exit 1
done
W=(--account curso-dapps --password-file "$PWFILE")

echo "== 1/4 Tests =="; forge test | tail -1

echo; echo "== 2/4 Deploy + verificación del gateway v2 =="
if [ -z "${GATEWAY2:-}" ]; then
  forge script script/DeployGateway.s.sol --rpc-url base_sepolia "${W[@]}" --sender "$OWNER_ADDRESS" \
    --broadcast --verify --verifier sourcify --chain 84532 2>&1 | sed 's/\x1b\[[0-9;]*m//g' > lab7-refund-deploy.txt || true
  G=$(grep -oE 'PaymentGateway: 0x[0-9a-fA-F]{40}' lab7-refund-deploy.txt | tail -1 | grep -oE '0x[0-9a-fA-F]{40}' || true)
  [ -z "$G" ] && { echo "!! Falló el deploy. Mirá pasarela/lab7-refund-deploy.txt"; exit 1; }
  guardar GATEWAY2 "$G"
fi
echo "GATEWAY2=$GATEWAY2"
for i in 1 2 3; do
  verificado "$GATEWAY2" && { echo "OK verificado en Sourcify"; break; }
  echo "  sin verificar; reintento en 60 s..."; sleep 60
  forge verify-contract "$GATEWAY2" src/PaymentGateway.sol:PaymentGateway --verifier sourcify --chain 84532 --rpc-url "$R" --guess-constructor-args 2>&1 | tail -1 || true
done

echo; echo "== 3/4 Pago y reembolso (comercio = tu cuenta, para poder reembolsar) =="
REF=$(cast keccak "lab7-reembolso-1")
WS=(--rpc-url "$R" "${W[@]}" --json)
[ -z "${APPROVE2_TX:-}" ] && guardar APPROVE2_TX "$(cast send $TOKEN "approve(address,uint256)" $GATEWAY2 $MONTO "${WS[@]}" | hash_de)"
[ -z "${PAY2_TX:-}" ]     && guardar PAY2_TX     "$(cast send $GATEWAY2 "pay(address,uint256,bytes32)" $OWNER_ADDRESS $MONTO $REF "${WS[@]}" | hash_de)"
[ -z "${REFUND_TX:-}" ]   && guardar REFUND_TX   "$(cast send $GATEWAY2 "refund(bytes32)" $REF "${WS[@]}" | hash_de)"

echo; echo "== 4/4 Comprobaciones y gas =="
{
  echo "\$ cast call \$NFT \"minter()(address)\"";  cast call $NFT "minter()(address)" --rpc-url "$R"
  echo "\$ cast call \$GATEWAY2 \"payments(bytes32)\" $REF"; cast call $GATEWAY2 "payments(bytes32)(address,uint64,bool,address,uint96)" $REF --rpc-url "$R"
  echo "\$ cast call \$GATEWAY2 \"pending(address)(uint256)\" \$OWNER"; cast call $GATEWAY2 "pending(address)(uint256)" $OWNER_ADDRESS --rpc-url "$R"
  echo "gasUsed approve: $(gas_de $APPROVE2_TX)"
  echo "gasUsed pay (v2): $(gas_de $PAY2_TX)"
  echo "gasUsed refund: $(gas_de $REFUND_TX)"
} | tee lab7-refund-salidas.txt
echo; echo "================ LISTO ================"; cat "$ESTADO"
echo "En Vercel cambiá NEXT_PUBLIC_GATEWAY_ADDRESS por $GATEWAY2 y avisale a Claude."
