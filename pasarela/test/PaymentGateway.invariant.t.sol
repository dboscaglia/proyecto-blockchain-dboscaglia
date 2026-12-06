// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {PaymentGateway, IReceiptNFT} from "../src/PaymentGateway.sol";
import {PagoToken} from "../src/PagoToken.sol";
import {PaymentReceipt} from "../src/PaymentReceipt.sol";
import {GatewayHandler} from "./handlers/GatewayHandler.sol";

contract PaymentGatewayInvariantTest is Test {
    PagoToken token;
    PaymentReceipt nft;
    PaymentGateway gw;
    GatewayHandler handler;
    address owner = makeAddr("owner");

    function setUp() public {
        token = new PagoToken(owner, 0);
        nft = new PaymentReceipt(owner);
        gw = new PaymentGateway(token, IReceiptNFT(address(nft)), owner, 250);
        vm.startPrank(owner);
        nft.setReceiptURI("ipfs://bafkreihdch7dp7tvg7ohlrsqyqmdr5kpw4pkcrxwag72zuzrbl22b36r6y");
        nft.setMinter(address(gw));
        vm.stopPrank();

        handler = new GatewayHandler(token, gw, owner);
        targetContract(address(handler));
    }

    /// Lo que entró menos lo que salió es exactamente lo que tiene el gateway.
    function invariant_balanceMatchesAccounting() public view {
        assertEq(token.balanceOf(address(gw)), handler.totalPaid() - handler.totalWithdrawn());
    }

    /// Solvencia: el gateway puede pagar todo lo que debe (comisiones + saldos de comercios).
    function invariant_solvent() public view {
        uint256 owed = gw.accruedFees();
        for (uint256 i = 0; i < handler.merchantsLength(); i++) {
            owed += gw.pending(handler.merchants(i));
        }
        assertGe(token.balanceOf(address(gw)), owed);
    }
}
