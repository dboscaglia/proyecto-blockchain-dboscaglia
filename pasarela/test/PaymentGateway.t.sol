// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {IERC20Errors} from "@openzeppelin/contracts/interfaces/draft-IERC6093.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";
import {PaymentGateway, IReceiptNFT} from "../src/PaymentGateway.sol";
import {PagoToken} from "../src/PagoToken.sol";
import {PaymentReceipt} from "../src/PaymentReceipt.sol";

/// Montos en e18 como en la consigna; PAGO tiene 6 decimales pero deal escribe el saldo directo.
contract PaymentGatewayTest is Test {
    PaymentGateway gw;
    PagoToken token;
    PaymentReceipt nft;
    address owner = makeAddr("owner");
    address merchant = makeAddr("merchant");
    address alice = makeAddr("alice");

    bytes32 constant PERMIT_TYPEHASH =
        keccak256("Permit(address owner,address spender,uint256 value,uint256 nonce,uint256 deadline)");

    function setUp() public {
        token = new PagoToken(owner, 0);
        nft = new PaymentReceipt(owner);
        gw = new PaymentGateway(token, IReceiptNFT(address(nft)), owner, 250);
        vm.startPrank(owner);
        nft.setReceiptURI("ipfs://bafkreihdch7dp7tvg7ohlrsqyqmdr5kpw4pkcrxwag72zuzrbl22b36r6y");
        nft.setMinter(address(gw));
        vm.stopPrank();
        deal(address(token), alice, 1_000e18);
    }

    function _pay(uint256 amount, bytes32 ref) internal returns (uint256 id) {
        vm.startPrank(alice);
        token.approve(address(gw), amount);
        id = gw.pay(merchant, amount, ref);
        vm.stopPrank();
    }

    function _signPermit(uint256 pk, address signer, uint256 value, uint256 deadline)
        internal
        view
        returns (uint8 v, bytes32 r, bytes32 s)
    {
        bytes32 structHash =
            keccak256(abi.encode(PERMIT_TYPEHASH, signer, address(gw), value, token.nonces(signer), deadline));
        bytes32 digest = keccak256(abi.encodePacked("\x19\x01", token.DOMAIN_SEPARATOR(), structHash));
        (v, r, s) = vm.sign(pk, digest);
    }

    function test_pay_creditsMerchantAndMintsReceipt() public {
        vm.startPrank(alice);
        token.approve(address(gw), 100e18);
        uint256 id = gw.pay(merchant, 100e18, "order-1");
        vm.stopPrank();

        assertEq(nft.ownerOf(id), alice);
        assertEq(gw.pending(merchant), 97.5e18);
        assertEq(gw.accruedFees(), 2.5e18);
        assertTrue(gw.paid("order-1"));
        assertEq(token.balanceOf(address(gw)), 100e18);
    }

    // Evento
    function test_pay_emitsPaymentReceived() public {
        vm.startPrank(alice);
        token.approve(address(gw), 100e18);
        vm.expectEmit(true, true, true, true, address(gw));
        emit PaymentGateway.PaymentReceived("order-1", alice, merchant, 100e18, 2.5e18, 0);
        gw.pay(merchant, 100e18, "order-1");
        vm.stopPrank();
    }

    // Sin allowance
    function test_RevertWhen_NoAllowance() public {
        vm.prank(alice);
        vm.expectRevert(
            abi.encodeWithSelector(IERC20Errors.ERC20InsufficientAllowance.selector, address(gw), 0, 100e18)
        );
        gw.pay(merchant, 100e18, "order-1");
    }

    // Orden duplicada
    function test_RevertWhen_OrderAlreadyPaid() public {
        _pay(100e18, "order-1");
        vm.startPrank(alice);
        token.approve(address(gw), 100e18);
        vm.expectRevert(abi.encodeWithSelector(PaymentGateway.OrderAlreadyPaid.selector, bytes32("order-1")));
        gw.pay(merchant, 100e18, "order-1");
        vm.stopPrank();
    }

    // Monto cero (y comercio cero)
    function test_RevertWhen_ZeroAmountOrZeroMerchant() public {
        vm.startPrank(alice);
        vm.expectRevert(PaymentGateway.ZeroAmount.selector);
        gw.pay(merchant, 0, "order-1");
        vm.expectRevert(PaymentGateway.ZeroAddress.selector);
        gw.pay(address(0), 1e18, "order-1");
        vm.stopPrank();
    }

    // Retiro (pull over push)
    function test_withdraw_thenNothingToWithdraw() public {
        _pay(100e18, "order-1");
        vm.startPrank(merchant);
        gw.withdraw();
        assertEq(token.balanceOf(merchant), 97.5e18);
        assertEq(gw.pending(merchant), 0);
        vm.expectRevert(PaymentGateway.NothingToWithdraw.selector);
        gw.withdraw();
        vm.stopPrank();
    }

    function test_withdrawFees_onlyOwner() public {
        _pay(100e18, "order-1");
        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, alice));
        gw.withdrawFees(alice);

        vm.prank(owner);
        gw.withdrawFees(owner);
        assertEq(token.balanceOf(owner), 2.5e18);
        assertEq(gw.accruedFees(), 0);
    }

    function test_RevertWhen_WithdrawFeesInvalid() public {
        vm.startPrank(owner);
        vm.expectRevert(PaymentGateway.NothingToWithdraw.selector);
        gw.withdrawFees(owner);
        vm.expectRevert(PaymentGateway.ZeroAddress.selector);
        gw.withdrawFees(address(0));
        vm.stopPrank();
    }

    function test_unpause_allowsPayAgain() public {
        vm.startPrank(owner);
        gw.pause();
        gw.unpause();
        vm.stopPrank();
        _pay(1e18, "order-1");
        assertTrue(gw.paid("order-1"));
    }

    // Pausa
    function test_RevertWhen_Paused() public {
        vm.prank(owner);
        gw.pause();
        vm.startPrank(alice);
        token.approve(address(gw), 1e18);
        vm.expectRevert(Pausable.EnforcedPause.selector);
        gw.pay(merchant, 1e18, "order-1");
        vm.stopPrank();
    }

    // Control de acceso y tope de comisión
    function test_RevertWhen_NonOwnerSetsFee() public {
        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, alice));
        gw.setFeeBps(100);
    }

    function test_RevertWhen_FeeTooHigh() public {
        vm.prank(owner);
        vm.expectRevert(abi.encodeWithSelector(PaymentGateway.FeeTooHigh.selector, 1_001, 1_000));
        gw.setFeeBps(1_001);

        vm.expectRevert(abi.encodeWithSelector(PaymentGateway.FeeTooHigh.selector, 1_001, 1_000));
        new PaymentGateway(token, IReceiptNFT(address(nft)), owner, 1_001);
        vm.expectRevert(PaymentGateway.ZeroAddress.selector);
        new PaymentGateway(token, IReceiptNFT(address(0)), owner, 0);
    }

    // Permit y tiempo
    function test_payWithPermit_validSignature() public {
        (address signer, uint256 pk) = makeAddrAndKey("signer");
        deal(address(token), signer, 100e18);
        uint256 deadline = block.timestamp + 1 hours;
        (uint8 v, bytes32 r, bytes32 s) = _signPermit(pk, signer, 100e18, deadline);

        vm.prank(signer);
        uint256 id = gw.payWithPermit(merchant, 100e18, "order-1", deadline, v, r, s);
        assertEq(nft.ownerOf(id), signer);
        assertEq(gw.pending(merchant), 97.5e18);
        assertEq(token.nonces(signer), 1);
    }

    function test_RevertWhen_PermitExpired() public {
        (address signer, uint256 pk) = makeAddrAndKey("signer");
        deal(address(token), signer, 100e18);
        uint256 deadline = block.timestamp + 1 hours;
        (uint8 v, bytes32 r, bytes32 s) = _signPermit(pk, signer, 100e18, deadline);

        vm.warp(deadline + 1);
        // el permit vencido falla dentro del try/catch y pay revierte por falta de allowance
        vm.prank(signer);
        vm.expectRevert(
            abi.encodeWithSelector(IERC20Errors.ERC20InsufficientAllowance.selector, address(gw), 0, 100e18)
        );
        gw.payWithPermit(merchant, 100e18, "order-1", deadline, v, r, s);
    }

    function test_payWithPermit_fallsBackToAllowance() public {
        vm.startPrank(alice);
        token.approve(address(gw), 100e18);
        gw.payWithPermit(merchant, 100e18, "order-1", block.timestamp, 0, bytes32(0), bytes32(0));
        vm.stopPrank();
        assertTrue(gw.paid("order-1"));
    }

    // Fuzz: el monto se reparte exacto entre comercio y comisión, sin perder ni crear tokens
    function testFuzz_pay_splitsAmountExactly(uint256 amount, uint16 feeBps) public {
        amount = bound(amount, 1, 1_000e18);
        feeBps = uint16(bound(feeBps, 0, gw.MAX_FEE_BPS()));
        vm.prank(owner);
        gw.setFeeBps(feeBps);
        _pay(amount, "order-1");
        assertEq(gw.pending(merchant) + gw.accruedFees(), amount);
        assertEq(token.balanceOf(address(gw)), amount);
    }

    // Fuzz: nadie más que el comercio puede retirar su saldo
    function testFuzz_withdraw_onlyOwnBalance(address stranger) public {
        vm.assume(stranger != merchant); // descarte de 1 en 2^160: assume es razonable
        _pay(100e18, "order-1");
        vm.prank(stranger);
        vm.expectRevert(PaymentGateway.NothingToWithdraw.selector);
        gw.withdraw();
        assertEq(gw.pending(merchant), 97.5e18);
    }

    // --- Extensión: reembolsos con plazo ---

    function test_refund_returnsNetToPayer() public {
        _pay(100e18, "order-1");
        vm.expectEmit(true, true, true, true, address(gw));
        emit PaymentGateway.Refunded("order-1", alice, merchant, 97.5e18);
        vm.prank(merchant);
        gw.refund("order-1");

        assertEq(token.balanceOf(alice), 1_000e18 - 2.5e18); // solo pierde la comisión
        assertEq(gw.pending(merchant), 0);
        assertEq(gw.accruedFees(), 2.5e18);
        (,, bool refunded,,) = gw.payments("order-1");
        assertTrue(refunded);
        assertTrue(gw.paid("order-1")); // la orden no se puede volver a pagar
    }

    function test_refund_worksAtLastSecondOfWindow() public {
        _pay(100e18, "order-1");
        vm.warp(block.timestamp + gw.REFUND_WINDOW());
        vm.prank(merchant);
        gw.refund("order-1");
    }

    function test_RevertWhen_RefundAfterWindow() public {
        _pay(100e18, "order-1");
        vm.warp(block.timestamp + gw.REFUND_WINDOW() + 1);
        vm.prank(merchant);
        vm.expectRevert(abi.encodeWithSelector(PaymentGateway.RefundWindowExpired.selector, bytes32("order-1")));
        gw.refund("order-1");
    }

    function test_RevertWhen_RefundByNonMerchant() public {
        _pay(100e18, "order-1");
        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(PaymentGateway.NotMerchant.selector, alice));
        gw.refund("order-1");
    }

    function test_RevertWhen_RefundTwice() public {
        _pay(100e18, "order-1");
        vm.startPrank(merchant);
        gw.refund("order-1");
        vm.expectRevert(abi.encodeWithSelector(PaymentGateway.AlreadyRefunded.selector, bytes32("order-1")));
        gw.refund("order-1");
        vm.stopPrank();
    }

    function test_RevertWhen_RefundUnknownOrder() public {
        vm.prank(merchant);
        vm.expectRevert(abi.encodeWithSelector(PaymentGateway.UnknownOrder.selector, bytes32("nada")));
        gw.refund("nada");
    }

    function test_RevertWhen_RefundAfterMerchantWithdrew() public {
        _pay(100e18, "order-1");
        vm.startPrank(merchant);
        gw.withdraw();
        vm.expectRevert(abi.encodeWithSelector(PaymentGateway.InsufficientPending.selector, 0, 97.5e18));
        gw.refund("order-1");
        vm.stopPrank();
    }

    function testFuzz_refund_withinWindow(uint256 amount, uint256 elapsed) public {
        amount = bound(amount, 1, 1_000e18);
        elapsed = bound(elapsed, 0, gw.REFUND_WINDOW());
        _pay(amount, "order-1");
        uint256 net = gw.pending(merchant);
        vm.warp(block.timestamp + elapsed);
        vm.prank(merchant);
        gw.refund("order-1");
        assertEq(token.balanceOf(alice), 1_000e18 - (amount - net));
        assertEq(token.balanceOf(address(gw)), gw.accruedFees());
    }
}
