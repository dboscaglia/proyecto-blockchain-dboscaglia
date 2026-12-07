#!/usr/bin/env bash
# Lab 7 Parte A: deploy completo (token, NFT, gateway) en Base Sepolia, verificación y pago de prueba con cast.
# Uso desde PowerShell, en la carpeta del proyecto:  bash pasarela/lab7-deploy.sh
# Si se corta, volvé a correrlo: retoma desde el último paso hecho (estado en lab7-estado.txt).
set -euo pipefail
export PATH="$HOME/.foundry/bin:$PATH"
cd "$(dirname "$0")"
set -a; source .env; set +a
R="$BASE_SEPOLIA_RPC_URL"
ESTADO=lab7-estado.txt
MERCHANT=0x000000000000000000000000000000000000bEEF
MONTO=10000000   # 10 PAGO
[ -f "$ESTADO" ] && source "$ESTADO"
guardar() { echo "$1=$2" >> "$ESTADO"; export "$1=$2"; }
hash_de() { grep -oE '"transactionHash":"0x[0-9a-f]{64}"' | head -1 | grep -oE '0x[0-9a-f]{64}'; }
verificado() { curl -sf --max-time 20 "https://sourcify.dev/server/v2/contract/84532/$1" | grep -qE '"match":"(exact_)?match"'; }

echo "== 1/6 Contraseña de curso-dapps =="
PWFILE=$(mktemp /dev/shm/pw.XXXXXX); chmod 600 "$PWFILE"; trap 'rm -f "$PWFILE"' EXIT
for intento in 1 2 3; do
  read -rsp "Contraseña (no se ve al escribir): " PW; echo
  printf '%s' "$PW" > "$PWFILE"; unset PW
  cast wallet address --account curso-dapps --password-file "$PWFILE" >/dev/null 2>&1 && { echo "Contraseña correcta."; break; }
  echo "Contraseña incorrecta (intento $intento de 3)."
  [ "$intento" = 3 ] && exit 1
done
W=(--account curso-dapps --password-file "$PWFILE")
{
  echo "\$ cast wallet address --account curso-dapps"; cast wallet address "${W[@]}"
  echo "\$ git check-ignore .env"; git check-ignore .env
} | tee lab7-setup.txt

echo; echo "== 2/6 Tests =="
forge test | tail -1

echo; echo "== 3/6 Simulación (sin broadcast) =="
if [ -z "${GATEWAY:-}" ]; then
  forge script script/Deploy.s.sol:Deploy --rpc-url base_sepolia "${W[@]}" --sender "$OWNER_ADDRESS" 2>&1 | tee lab7-simulacion.txt | tail -12

  echo; echo "== 4/6 Deploy + verificación =="
  forge script script/Deploy.s.sol:Deploy --rpc-url base_sepolia "${W[@]}" --sender "$OWNER_ADDRESS" \
    --broadcast --verify --verifier sourcify --chain 84532 -vvvv 2>&1 | sed 's/\x1b\[[0-9;]*m//g' > lab7-deploy.txt || true
  grep -E "PagoToken:|PaymentReceipt:|PaymentGateway:|contracts were verified|Error" lab7-deploy.txt | tail -6
  addr() { grep -oE "$1: +0x[0-9a-fA-F]{40}" lab7-deploy.txt | tail -1 | grep -oE '0x[0-9a-fA-F]{40}' || true; }
  T=$(addr PagoToken); N=$(addr PaymentReceipt); G=$(addr PaymentGateway)
  [ -z "$G" ] && { echo "!! El deploy falló. Mirá pasarela/lab7-deploy.txt y volvé a correr."; exit 1; }
  guardar TOKEN "$T"; guardar NFT "$N"; guardar GATEWAY "$G"
else
  echo "(ya desplegado: GATEWAY=$GATEWAY)"
fi

echo; echo "== 5/6 Verificación en Sourcify =="
for par in "$TOKEN src/PagoToken.sol:PagoToken" "$NFT src/PaymentReceipt.sol:PaymentReceipt" "$GATEWAY src/PaymentGateway.sol:PaymentGateway"; do
  set -- $par
  for i in 1 2 3; do
    verificado "$1" && { echo "OK verificado: $1"; break; }
    echo "  $1 sin verificar; reintento en 60 s con forge verify-contract..."; sleep 60
    forge verify-contract "$1" "$2" --verifier sourcify --chain 84532 --rpc-url "$R" --guess-constructor-args 2>&1 | tail -1 || true
  done
done

echo; echo "== 6/6 Pago de prueba con cast =="
WS=(--rpc-url "$R" "${W[@]}" --json)
[ -z "${MINT_TX:-}" ]    && guardar MINT_TX    "$(cast send $TOKEN "mint(address,uint256)" $OWNER_ADDRESS 100000000 "${WS[@]}" | hash_de)"
[ -z "${APPROVE_TX:-}" ] && guardar APPROVE_TX "$(cast send $TOKEN "approve(address,uint256)" $GATEWAY $MONTO "${WS[@]}" | hash_de)"
[ -z "${PAY_TX:-}" ]     && guardar PAY_TX     "$(cast send $GATEWAY "pay(address,uint256,bytes32)" $MERCHANT $MONTO "$(cast keccak "lab7-orden-1")" "${WS[@]}" | hash_de)"
{
  echo "\$ cast call \$NFT \"minter()(address)\"";               cast call $NFT "minter()(address)" --rpc-url "$R"
  echo "\$ cast call \$NFT \"ownerOf(uint256)(address)\" 0";      cast call $NFT "ownerOf(uint256)(address)" 0 --rpc-url "$R"
  echo "\$ cast call \$NFT \"tokenURI(uint256)(string)\" 0";      cast call $NFT "tokenURI(uint256)(string)" 0 --rpc-url "$R"
  echo "\$ cast call \$GATEWAY \"pending(address)(uint256)\" $MERCHANT"; cast call $GATEWAY "pending(address)(uint256)" $MERCHANT --rpc-url "$R"
  echo "\$ cast call \$GATEWAY \"accruedFees()(uint256)\"";      cast call $GATEWAY "accruedFees()(uint256)" --rpc-url "$R"
} | tee lab7-salidas.txt

echo; echo "================ LISTO ================"; cat "$ESTADO"; echo "Avisale a Claude."
