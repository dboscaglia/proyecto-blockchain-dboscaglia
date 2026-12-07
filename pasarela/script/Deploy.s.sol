// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script, console} from "forge-std/Script.sol";
import {PagoToken} from "../src/PagoToken.sol";
import {PaymentReceipt} from "../src/PaymentReceipt.sol";
import {PaymentGateway, IReceiptNFT} from "../src/PaymentGateway.sol";

/// Lab 7: despliega toda la pasarela (ERC-20, NFT recibo y gateway) y deja configurados los permisos.
/// Correr con --account curso-dapps --sender $OWNER_ADDRESS (si no, setMinter revierte con OwnableUnauthorizedAccount).
contract Deploy is Script {
    uint16 constant FEE_BPS = 250; // 2,5 %
    uint256 constant INITIAL_SUPPLY = 1_000_000e6; // 1.000.000 PAGO (6 decimales)
    string constant RECEIPT_URI = "ipfs://bafkreihdch7dp7tvg7ohlrsqyqmdr5kpw4pkcrxwag72zuzrbl22b36r6y"; // JSON del Lab 3

    function run() external returns (PagoToken token, PaymentReceipt nft, PaymentGateway gateway) {
        address owner = vm.envAddress("OWNER_ADDRESS");

        vm.startBroadcast();
        token = new PagoToken(owner, INITIAL_SUPPLY);
        nft = new PaymentReceipt(owner);
        gateway = new PaymentGateway(token, IReceiptNFT(address(nft)), owner, FEE_BPS);
        nft.setMinter(address(gateway)); // el gateway es el único que puede emitir recibos
        nft.setReceiptURI(RECEIPT_URI);
        vm.stopBroadcast();

        console.log("PagoToken:      ", address(token));
        console.log("PaymentReceipt: ", address(nft));
        console.log("PaymentGateway: ", address(gateway));
    }
}
