#!/usr/bin/env bash
# Lab 3: imagen + JSON en IPFS (Pinata), deploy + verificación de PaymentReceipt y mint del token 0.
# Uso desde PowerShell, en la carpeta del proyecto:  bash pasarela/lab3.sh
# Si se corta, volvé a correrlo: retoma desde el último paso hecho (estado en lab3-estado.txt).
set -euo pipefail
export PATH="$HOME/.foundry/bin:$PATH"
cd "$(dirname "$0")"

CUENTA="curso-dapps"
OWNER_ADDRESS="0x3E92219A4CD8FEfa888ef2Cb2cb11a5b57B9675A"
RPC="https://sepolia.base.org"
GW="https://gateway.pinata.cloud/ipfs"
ESTADO="lab3-estado.txt"
SALIDAS="lab3-salidas.txt"

[ -f "$ESTADO" ] && source "$ESTADO"
guardar() { echo "$1=$2" >> "$ESTADO"; export "$1=$2"; }

# CID que Pinata le asigna a un archivo chico (CIDv1, raw, sha256): se calcula, no hace falta copiarlo.
cid_de() { python3 -c '
import hashlib,base64,sys
d=open(sys.argv[1],"rb").read()
print("b"+base64.b32encode(bytes([1,0x55,0x12,0x20])+hashlib.sha256(d).digest()).decode().lower().rstrip("="))' "$1"; }

# Espera a que el archivo esté subido a Pinata (lo busca por su CID en el gateway).
esperar_en_ipfs() {  # $1 archivo, $2 cid
  until curl -sfL --max-time 20 "$GW/$2" -o /dev/null; do
    echo
    echo "  >> Falta subir a Pinata:  pasarela/$1"
    echo "     En https://app.pinata.cloud : Agregar > File upload > Público, y elegí ese archivo."
    read -rp "     Cuando termine de subir, apretá Enter... " _
  done
  echo "  OK: $1 está en IPFS como $2"
}

echo "== 1/6 Contraseña de '$CUENTA' (se pide UNA sola vez) =="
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
export ETH_PASSWORD="$PWFILE"

echo; echo "== 2/6 Tests =="
forge test

echo; echo "== 3/6 Imagen en IPFS =="
IMAGE_CID=$(cid_de metadata/receipt-0.svg)
esperar_en_ipfs metadata/receipt-0.svg "$IMAGE_CID"

echo; echo "== 4/6 JSON en IPFS =="
cat > metadata/receipt-0.json <<EOF
{
  "name": "Recibo de pago #0",
  "description": "Comprobante de un pago realizado en la pasarela de KSM TRACE.",
  "image": "ipfs://$IMAGE_CID",
  "attributes": [
    { "trait_type": "Token de pago", "value": "PAGO" },
    { "trait_type": "Red", "value": "Base Sepolia" },
    { "trait_type": "Monto", "value": "10" }
  ]
}
EOF
JSON_CID=$(cid_de metadata/receipt-0.json)
esperar_en_ipfs metadata/receipt-0.json "$JSON_CID"
[ -z "$(grep -s IMAGE_CID "$ESTADO")" ] && guardar IMAGE_CID "$IMAGE_CID"
[ -z "$(grep -s JSON_CID "$ESTADO")" ] && guardar JSON_CID "$JSON_CID"

echo; echo "== 5/6 Deploy + verificación de PaymentReceipt =="
if [ -z "${NFT:-}" ]; then
  OUT=$(forge create src/PaymentReceipt.sol:PaymentReceipt --rpc-url "$RPC" --account "$CUENTA" \
        --password-file "$PWFILE" --broadcast --verify --verifier sourcify --chain 84532 \
        --constructor-args "$OWNER_ADDRESS" 2>&1 | tee /dev/stderr) || true
  ADDR=$(echo "$OUT" | grep -oE 'Deployed to: 0x[0-9a-fA-F]{40}' | grep -oE '0x[0-9a-fA-F]{40}' || true)
  [ -z "$ADDR" ] && { echo "!! El deploy falló. Revisá el mensaje de arriba y volvé a correr el script."; exit 1; }
  guardar NFT "$ADDR"
  guardar DEPLOY_TX "$(echo "$OUT" | grep -oE 'Transaction hash: 0x[0-9a-f]{64}' | grep -oE '0x[0-9a-f]{64}')"
fi
echo "NFT=$NFT"

echo; echo "== 6/6 Mint del token 0 =="
if [ -z "${MINT_TX:-}" ]; then
  guardar MINT_TX "$(cast send "$NFT" "mintReceipt(address,string)" "$OWNER_ADDRESS" "ipfs://$JSON_CID" \
    --rpc-url "$RPC" --account "$CUENTA" --password-file "$PWFILE" --json \
    | grep -oE '"transactionHash":"0x[0-9a-f]{64}"' | head -1 | grep -oE '0x[0-9a-f]{64}')"
fi
echo "MINT_TX=$MINT_TX"

echo
{
  echo "\$ cast call \$NFT \"tokenURI(uint256)(string)\" 0 --rpc-url \$BASE_SEPOLIA_RPC_URL"
  cast call "$NFT" "tokenURI(uint256)(string)" 0 --rpc-url "$RPC"
  echo
  echo "\$ cast call \$NFT \"ownerOf(uint256)(address)\" 0 --rpc-url \$BASE_SEPOLIA_RPC_URL"
  cast call "$NFT" "ownerOf(uint256)(address)" 0 --rpc-url "$RPC"
} | tee "$SALIDAS"

echo; echo "================ LISTO ================"
cat "$ESTADO"
echo "Avisale a Claude para que arme el PDF."
