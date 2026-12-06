#!/usr/bin/env bash
# Regenera los ABI tipados del frontend. Uso: bash web/abi.sh (volver a correr si cambia un contrato)
set -euo pipefail
export PATH="$HOME/.foundry/bin:$PATH"
cd "$(dirname "$0")/../pasarela"
mkdir -p ../web/abi
echo "export const gatewayAbi = $(forge inspect PaymentGateway abi --json) as const;" > ../web/abi/gateway.ts
echo "export const tokenAbi = $(forge inspect PagoToken abi --json) as const;" > ../web/abi/token.ts
