import type { NextConfig } from "next";

// wagmi -> @base-org/account -> @coinbase/cdp-sdk importa paquetes opcionales @x402/* que no se usan
// y no vienen instalados: se resuelven a un módulo vacío para que compile.
const x402 = [
  "core/client", "core/schemas", "core/server", "evm", "evm/exact/client", "evm/exact/server",
  "evm/upto/client", "evm/upto/server", "express", "extensions/bazaar", "fetch",
  "svm/exact/client", "svm/exact/server", "svm/upto/client", "svm/upto/server",
];

const nextConfig: NextConfig = {
  cacheComponents: true,
  partialPrefetching: true,
  turbopack: {
    resolveAlias: Object.fromEntries(x402.map((m) => [`@x402/${m}`, "./lib/empty-module.js"])),
  },
};

export default nextConfig;
