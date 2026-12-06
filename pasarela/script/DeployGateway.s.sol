// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script, console} from "forge-std/Script.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {PaymentGateway, IReceiptNFT} from "../src/PaymentGateway.sol";
import {PaymentReceipt} from "../src/PaymentReceipt.sol";

/// Despliega el gateway (comisión 2,5 %) y lo habilita como minter del NFT recibo.
contract DeployGateway is Script {
    string constant RECEIPT_URI = "ipfs://bafkreihdch7dp7tvg7ohlrsqyqmdr5kpw4pkcrxwag72zuzrbl22b36r6y"; // JSON del Lab 3

    function run() external returns (PaymentGateway gateway) {
        address owner = vm.envAddress("OWNER_ADDRESS");
        IERC20 token = IERC20(vm.envAddress("TOKEN_ADDRESS"));
        PaymentReceipt nft = PaymentReceipt(vm.envAddress("RECEIPT_ADDRESS"));

        vm.startBroadcast();
        gateway = new PaymentGateway(token, IReceiptNFT(address(nft)), owner, 250);
        nft.setMinter(address(gateway));
        nft.setReceiptURI(RECEIPT_URI);
        vm.stopBroadcast();

        console.log("PaymentGateway:", address(gateway));
    }
}
