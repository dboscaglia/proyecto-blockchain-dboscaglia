#!/usr/bin/env bash
# Lab 6: mint de PAGO, saldo con cast y prueba de orden repetida.
# Uso desde PowerShell, en la carpeta del proyecto:  bash pasarela/lab6.sh
set -uo pipefail
export PATH="$HOME/.foundry/bin:$PATH"
cd "$(dirname "$0")"
RPC=https://sepolia.base.org
OWNER=0x3E92219A4CD8FEfa888ef2Cb2cb11a5b57B9675A
TOKEN=0x492460513C457bcEF342681e8112ecA4aD69BdCC
GATEWAY=0xA974E07236C7F0C3E7CC311b7036209027f0c798
MERCHANT=0x000000000000000000000000000000000000bEEF

if [ "${1:-}" != "--sin-mint" ]; then
  echo "== 1. Mint de 100 PAGO (100 * 10^6) a tu cuenta =="
  PWFILE=$(mktemp /dev/shm/pw.XXXXXX); chmod 600 "$PWFILE"; trap 'rm -f "$PWFILE"' EXIT
  for intento in 1 2 3; do
    read -rsp "Contraseña de curso-dapps (no se ve al escribir): " PW; echo
    printf '%s' "$PW" > "$PWFILE"; unset PW
    cast wallet address --account curso-dapps --password-file "$PWFILE" >/dev/null 2>&1 && { echo "Contraseña correcta."; break; }
    echo "Contraseña incorrecta (intento $intento de 3)."
    [ "$intento" = 3 ] && { echo "!! Revisá la contraseña y volvé a correr."; exit 1; }
  done
  cast send $TOKEN "mint(address,uint256)" $OWNER 100000000 --account curso-dapps --password-file "$PWFILE" --rpc-url $RPC | grep -E "transactionHash|status"
fi

echo; echo "== 2. Saldo con cast (compará con la app) =="
echo "\$ cast call \$TOKEN \"balanceOf(address)(uint256)\" $OWNER"
B=$(cast call $TOKEN "balanceOf(address)(uint256)" $OWNER --rpc-url $RPC | cut -d' ' -f1)
echo "$B  ->  $(cast format-units "$B" 6) PAGO"

echo; echo "== 3. Orden repetida: pay con orderRef = keccak256(\"orden-1\"), ya pagada en el Lab 5 =="
echo "\$ cast call \$GATEWAY \"pay(address,uint256,bytes32)\" \$MERCHANT 10000000 \$(cast keccak \"orden-1\") --from $OWNER"
cast call $GATEWAY "pay(address,uint256,bytes32)" $MERCHANT 10000000 "$(cast keccak "orden-1")" --from $OWNER --rpc-url $RPC 2>&1 | head -3
