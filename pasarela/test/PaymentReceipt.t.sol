// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {PaymentReceipt} from "../src/PaymentReceipt.sol";

contract PaymentReceiptTest is Test {
    PaymentReceipt receipt;
    address owner = makeAddr("owner");
    address gateway = makeAddr("gateway");
    address alice = makeAddr("alice");
    string constant URI = "ipfs://bafyExampleCid/receipt-0.json";

    function setUp() public {
        receipt = new PaymentReceipt(owner);
        vm.startPrank(owner);
        receipt.setReceiptURI(URI);
        receipt.setMinter(gateway);
        vm.stopPrank();
    }

    function test_MinterMintsReceipt() public {
        vm.prank(gateway);
        uint256 id = receipt.mintReceipt(alice);
        assertEq(id, 0);
        assertEq(receipt.ownerOf(0), alice);
        assertEq(receipt.tokenURI(0), URI);
    }

    /// Otra cuenta (incluso el owner) no puede acuñar: solo el gateway.
    function test_RevertWhen_NonMinterMints() public {
        vm.expectRevert(abi.encodeWithSelector(PaymentReceipt.NotMinter.selector, alice));
        vm.prank(alice);
        receipt.mintReceipt(alice);

        vm.expectRevert(abi.encodeWithSelector(PaymentReceipt.NotMinter.selector, owner));
        vm.prank(owner);
        receipt.mintReceipt(alice);
    }

    function test_RevertWhen_NonOwnerSetsMinterOrURI() public {
        vm.startPrank(alice);
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, alice));
        receipt.setMinter(alice);
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, alice));
        receipt.setReceiptURI("ipfs://otro");
        vm.stopPrank();
    }

    function test_SetMinterEmitsEvent() public {
        vm.expectEmit(true, false, false, false);
        emit PaymentReceipt.MinterUpdated(alice);
        vm.prank(owner);
        receipt.setMinter(alice);
        assertEq(receipt.minter(), alice);
    }

    function testFuzz_IdsAreSequential(uint8 n) public {
        vm.startPrank(gateway);
        for (uint256 i = 0; i < n; i++) {
            assertEq(receipt.mintReceipt(alice), i);
        }
        vm.stopPrank();
        assertEq(receipt.balanceOf(alice), n);
    }

    function test_EmitReceiptIssued() public {
        vm.prank(gateway);
        vm.expectEmit(true, true, false, true);
        emit PaymentReceipt.ReceiptIssued(0, alice, URI);
        receipt.mintReceipt(alice);
    }

    function test_RevertWhen_QueryingNonExistentToken() public {
        vm.expectRevert();
        receipt.ownerOf(999);
    }

    function test_supportsInterface_ERC721AndMetadata() public view {
        assertTrue(receipt.supportsInterface(0x80ac58cd)); // ERC-721
        assertTrue(receipt.supportsInterface(0x5b5e139f)); // ERC-721 Metadata
        assertTrue(receipt.supportsInterface(0x49064906)); // ERC-4906 (URIStorage)
        assertFalse(receipt.supportsInterface(0xffffffff));
    }
}
