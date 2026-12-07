// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {PaymentGateway} from "../../src/PaymentGateway.sol";

/// Handler: el fuzzer llama pay, withdraw y withdrawFees en cualquier orden con entradas válidas.
contract GatewayHandler is Test {
    IERC20 public token;
    PaymentGateway public gw;
    address public owner;

    address[] public payers;
    address[] public merchants;

    // ghost variables
    uint256 public totalPaid;
    uint256 public totalWithdrawn;
    uint256 private _nonce;
    bytes32[] private _orders;

    constructor(IERC20 token_, PaymentGateway gw_, address owner_) {
        token = token_;
        gw = gw_;
        owner = owner_;
        payers.push(makeAddr("payer1"));
        payers.push(makeAddr("payer2"));
        payers.push(makeAddr("payer3"));
        merchants.push(makeAddr("merchant1"));
        merchants.push(makeAddr("merchant2"));
        merchants.push(makeAddr("merchant3"));
    }

    function payersLength() external view returns (uint256) {
        return payers.length;
    }

    function merchantsLength() external view returns (uint256) {
        return merchants.length;
    }

    function pay(uint256 payerSeed, uint256 merchantSeed, uint256 amount) external {
        address payer = payers[payerSeed % payers.length];
        address merchant = merchants[merchantSeed % merchants.length];
        amount = bound(amount, 1, 1_000_000e18);

        deal(address(token), payer, token.balanceOf(payer) + amount);
        vm.startPrank(payer);
        token.approve(address(gw), amount);
        bytes32 ref = keccak256(abi.encode(++_nonce));
        gw.pay(merchant, amount, ref);
        _orders.push(ref);
        vm.stopPrank();
        totalPaid += amount;
    }

    function withdraw(uint256 merchantSeed) external {
        address merchant = merchants[merchantSeed % merchants.length];
        uint256 amount = gw.pending(merchant);
        if (amount == 0) return;
        vm.prank(merchant);
        gw.withdraw();
        totalWithdrawn += amount;
    }

    function withdrawFees() external {
        uint256 amount = gw.accruedFees();
        if (amount == 0) return;
        vm.prank(owner);
        gw.withdrawFees(owner);
        totalWithdrawn += amount;
    }

    /// Extensión: el comercio reembolsa una orden si todavía se puede (dentro del plazo y con saldo).
    function refund(uint256 orderSeed, uint256 elapsed) external {
        if (_orders.length == 0) return;
        bytes32 ref = _orders[orderSeed % _orders.length];
        (, uint64 paidAt, bool refunded, address merchant, uint96 net) = gw.payments(ref);
        vm.warp(block.timestamp + bound(elapsed, 0, 2 days));
        if (refunded || block.timestamp > paidAt + gw.REFUND_WINDOW() || gw.pending(merchant) < net) return;
        vm.prank(merchant);
        gw.refund(ref);
        totalWithdrawn += net;
    }
}
