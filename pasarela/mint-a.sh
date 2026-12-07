#!/usr/bin/env bash
# Acuña PAGO del token del Lab 7 a otra dirección. Uso: bash pasarela/mint-a.sh <direccion> [cantidad_PAGO]
set -euo pipefail
export PATH="$HOME/.foundry/bin:$PATH"
cd "$(dirname "$0")"
source lab7-estado.txt
R=https://sepolia.base.org
A=${1:?Falta la dirección}; C=${2:-1000}
PWFILE=$(mktemp /dev/shm/pw.XXXXXX); chmod 600 "$PWFILE"; trap 'rm -f "$PWFILE"' EXIT
for intento in 1 2 3; do
  read -rsp "Contraseña de curso-dapps (no se ve al escribir): " PW; echo
  printf '%s' "$PW" > "$PWFILE"; unset PW
  cast wallet address --account curso-dapps --password-file "$PWFILE" >/dev/null 2>&1 && { echo "Contraseña correcta."; break; }
  echo "Contraseña incorrecta (intento $intento de 3)."; [ "$intento" = 3 ] && exit 1
done
cast send "$TOKEN" "mint(address,uint256)" "$A" "$(cast parse-units "$C" 6)" --account curso-dapps --password-file "$PWFILE" --rpc-url $R | grep -E "status|transactionHash"
echo "Saldo de $A: $(cast format-units "$(cast call "$TOKEN" "balanceOf(address)(uint256)" "$A" --rpc-url $R | cut -d' ' -f1)" 6) PAGO"
echo "ETH de $A: $(cast balance "$A" --ether --rpc-url $R)"
