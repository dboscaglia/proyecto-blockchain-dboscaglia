// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {PaymentReceipt} from "../src/PaymentReceipt.sol";

contract PaymentReceiptTest is Test {
    PaymentReceipt receipt;
    address owner = makeAddr("owner");
    address alice = makeAddr("alice");
    string constant URI = "ipfs://bafyExampleCid/receipt-0.json";

    function setUp() public {
        receipt = new PaymentReceipt(owner);
    }

    function test_OwnerMintsReceipt() public {
        vm.prank(owner);
        uint256 id = receipt.mintReceipt(alice, URI);
        assertEq(id, 0);
        assertEq(receipt.ownerOf(0), alice);
        assertEq(receipt.tokenURI(0), URI);
    }

    function test_RevertWhen_NonOwnerMints() public {
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, alice));
        vm.prank(alice);
        receipt.mintReceipt(alice, URI);
    }

    function testFuzz_IdsAreSequential(uint8 n) public {
        vm.startPrank(owner);
        for (uint256 i = 0; i < n; i++) {
            assertEq(receipt.mintReceipt(alice, URI), i);
        }
        vm.stopPrank();
        assertEq(receipt.balanceOf(alice), n);
    }

    // --- TESTS PROPIOS ---

    // 1. Test que verifica que el evento ReceiptIssued se emite correctamente
    function test_EmitReceiptIssued() public {
        vm.prank(owner);
        // Esperamos que se emita el evento: (checkTopic1, checkTopic2, checkData)
        vm.expectEmit(true, true, false, true);
        emit PaymentReceipt.ReceiptIssued(0, alice, URI);
        receipt.mintReceipt(alice, URI);
    }

    // 2. Test que verifica que consultar un ID inexistente revierte
    function test_RevertWhen_QueryingNonExistentToken() public {
        // ERC721 revierte con "ERC721NonexistentToken" cuando el token no existe
        vm.expectRevert(); 
        receipt.ownerOf(999);
    }
}
