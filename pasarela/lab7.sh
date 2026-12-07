#!/usr/bin/env bash
# Lab 7: mide el gas de approve, pay, withdraw y withdrawFees en Base Sepolia.
# El comercio es tu propia cuenta, para poder retirar (0x...bEEF no tiene clave).
# Uso desde PowerShell, en la carpeta del proyecto:  bash pasarela/lab7.sh
set -euo pipefail
export PATH="$HOME/.foundry/bin:$PATH"
cd "$(dirname "$0")"
R=https://sepolia.base.org
OWNER=0x3E92219A4CD8FEfa888ef2Cb2cb11a5b57B9675A
[ -f lab7-estado.txt ] && source lab7-estado.txt   # direcciones del deploy del Lab 7
TOKEN=${TOKEN:-0x492460513C457bcEF342681e8112ecA4aD69BdCC}
GATEWAY=${GATEWAY:-0xA974E07236C7F0C3E7CC311b7036209027f0c798}
MONTO=10000000   # 10 PAGO (6 decimales)
OUT=lab7-gas-retiros.txt

PWFILE=$(mktemp /dev/shm/pw.XXXXXX); chmod 600 "$PWFILE"; trap 'rm -f "$PWFILE"' EXIT
for intento in 1 2 3; do
  read -rsp "Contraseña de curso-dapps (no se ve al escribir): " PW; echo
  printf '%s' "$PW" > "$PWFILE"; unset PW
  cast wallet address --account curso-dapps --password-file "$PWFILE" >/dev/null 2>&1 && { echo "Contraseña correcta."; break; }
  echo "Contraseña incorrecta (intento $intento de 3)."
  [ "$intento" = 3 ] && exit 1
done
W=(--account curso-dapps --password-file "$PWFILE" --rpc-url $R --json)

medir() {  # $1 operación, resto: cast send ...
  local op=$1; shift
  local j; j=$(cast send "$@" "${W[@]}")
  local tx g
  tx=$(echo "$j" | grep -oE '"transactionHash":"0x[0-9a-f]{64}"' | head -1 | grep -oE '0x[0-9a-f]{64}')
  g=$(cast to-dec "$(echo "$j" | grep -oE '"gasUsed":"0x[0-9a-f]+"' | grep -oE '0x[0-9a-f]+')")
  echo "$op|$tx|$g" | tee -a "$OUT"
}

: > "$OUT"
REF=$(cast keccak "lab7-$(date +%s)")
medir "approve"       $TOKEN   "approve(address,uint256)" $GATEWAY $MONTO
medir "pay"           $GATEWAY "pay(address,uint256,bytes32)" $OWNER $MONTO $REF
echo "pending(owner) = $(cast call $GATEWAY 'pending(address)(uint256)' $OWNER --rpc-url $R)"
medir "withdraw"      $GATEWAY "withdraw()"
medir "withdrawFees"  $GATEWAY "withdrawFees(address)" $OWNER
echo; echo "== LISTO: resultados en pasarela/$OUT. Avisale a Claude. =="
