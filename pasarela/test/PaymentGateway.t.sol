// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";
import {PagoToken} from "../src/PagoToken.sol";
import {PaymentReceipt} from "../src/PaymentReceipt.sol";
import {PaymentGateway, IReceiptNFT} from "../src/PaymentGateway.sol";

contract PaymentGatewayTest is Test {
    PagoToken token;
    PaymentReceipt nft;
    PaymentGateway gw;
    address owner = makeAddr("owner");
    address merchant = makeAddr("merchant");
    address payer;
    uint256 payerPk;
    bytes32 constant ORDER = keccak256("orden-1");

    function setUp() public {
        (payer, payerPk) = makeAddrAndKey("payer");
        token = new PagoToken(owner, 0);
        nft = new PaymentReceipt(owner);
        gw = new PaymentGateway(token, IReceiptNFT(address(nft)), owner, 250); // 2,5 %
        vm.startPrank(owner);
        nft.setReceiptURI("ipfs://cid");
        nft.setMinter(address(gw));
        vm.stopPrank();
        deal(address(token), payer, 1_000e6);
    }

    function _pay(uint256 amount, bytes32 ref) internal returns (uint256) {
        vm.startPrank(payer);
        token.approve(address(gw), amount);
        uint256 id = gw.pay(merchant, amount, ref);
        vm.stopPrank();
        return id;
    }

    function test_PaySplitsFeeAndMintsReceipt() public {
        vm.startPrank(payer);
        token.approve(address(gw), 100e6);
        vm.expectEmit(true, true, true, true);
        emit PaymentGateway.PaymentReceived(ORDER, payer, merchant, 100e6, 2.5e6, 0);
        uint256 id = gw.pay(merchant, 100e6, ORDER);
        vm.stopPrank();
        assertEq(gw.pending(merchant), 97.5e6);
        assertEq(gw.accruedFees(), 2.5e6);
        assertTrue(gw.paid(ORDER));
        assertEq(nft.ownerOf(id), payer);
        assertEq(token.balanceOf(address(gw)), 100e6);
    }

    function test_RevertWhen_OrderPaidTwice() public {
        _pay(100e6, ORDER);
        vm.startPrank(payer);
        token.approve(address(gw), 100e6);
        vm.expectRevert(abi.encodeWithSelector(PaymentGateway.OrderAlreadyPaid.selector, ORDER));
        gw.pay(merchant, 100e6, ORDER);
        vm.stopPrank();
    }

    function test_RevertWhen_BadInputs() public {
        vm.startPrank(payer);
        vm.expectRevert(PaymentGateway.ZeroAddress.selector);
        gw.pay(address(0), 1e6, ORDER);
        vm.expectRevert(PaymentGateway.ZeroAmount.selector);
        gw.pay(merchant, 0, ORDER);
        vm.stopPrank();
    }

    function test_RevertWhen_ConstructorInvalid() public {
        vm.expectRevert(PaymentGateway.ZeroAddress.selector);
        new PaymentGateway(token, IReceiptNFT(address(0)), owner, 0);
        vm.expectRevert(abi.encodeWithSelector(PaymentGateway.FeeTooHigh.selector, 1001, 1000));
        new PaymentGateway(token, IReceiptNFT(address(nft)), owner, 1001);
    }

    function test_MerchantWithdrawsOnce() public {
        _pay(100e6, ORDER);
        vm.prank(merchant);
        gw.withdraw();
        assertEq(token.balanceOf(merchant), 97.5e6);
        assertEq(gw.pending(merchant), 0);
        vm.prank(merchant);
        vm.expectRevert(PaymentGateway.NothingToWithdraw.selector);
        gw.withdraw();
    }

    function test_OwnerWithdrawsFees() public {
        _pay(100e6, ORDER);
        vm.prank(owner);
        gw.withdrawFees(owner);
        assertEq(token.balanceOf(owner), 2.5e6);
        assertEq(gw.accruedFees(), 0);
    }

    function test_PayWithPermit() public {
        uint256 deadline = block.timestamp + 1 hours;
        bytes32 structHash = keccak256(
            abi.encode(
                keccak256("Permit(address owner,address spender,uint256 value,uint256 nonce,uint256 deadline)"),
                payer, address(gw), 100e6, token.nonces(payer), deadline
            )
        );
        (uint8 v, bytes32 r, bytes32 s) =
            vm.sign(payerPk, keccak256(abi.encodePacked("\x19\x01", token.DOMAIN_SEPARATOR(), structHash)));
        vm.prank(payer);
        gw.payWithPermit(merchant, 100e6, ORDER, deadline, v, r, s);
        assertEq(gw.pending(merchant), 97.5e6);
    }

    function test_PayWithPermitFallsBackToAllowance() public {
        vm.startPrank(payer);
        token.approve(address(gw), 100e6);
        gw.payWithPermit(merchant, 100e6, ORDER, block.timestamp, 0, bytes32(0), bytes32(0)); // firma inválida
        vm.stopPrank();
        assertTrue(gw.paid(ORDER));
    }

    function test_PauseBlocksPay() public {
        vm.prank(owner);
        gw.pause();
        vm.startPrank(payer);
        token.approve(address(gw), 1e6);
        vm.expectRevert(Pausable.EnforcedPause.selector);
        gw.pay(merchant, 1e6, ORDER);
        vm.stopPrank();
    }

    function test_SetFeeBps() public {
        vm.startPrank(owner);
        gw.setFeeBps(1_000);
        assertEq(gw.feeBps(), 1_000);
        vm.expectRevert(abi.encodeWithSelector(PaymentGateway.FeeTooHigh.selector, 1001, 1000));
        gw.setFeeBps(1_001);
        vm.stopPrank();
    }

    function testFuzz_FeePlusNetEqualsAmount(uint96 amount, uint16 fee) public {
        amount = uint96(bound(amount, 1, 1_000e6));
        fee = uint16(bound(fee, 0, 1_000));
        vm.prank(owner);
        gw.setFeeBps(fee);
        _pay(amount, ORDER);
        assertEq(gw.pending(merchant) + gw.accruedFees(), amount);
    }
}
