// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {IERC20Errors} from "@openzeppelin/contracts/interfaces/draft-IERC6093.sol";
import {ImplantTraceToken} from "../src/ImplantTraceToken.sol";

contract ImplantTraceTokenTest is Test {
    ImplantTraceToken token;
    address owner = makeAddr("owner");
    address alice = makeAddr("alice");
    uint256 constant INITIAL_SUPPLY = 1_000_000e18;

    bytes32 private constant PERMIT_TYPEHASH =
        keccak256("Permit(address owner,address spender,uint256 value,uint256 nonce,uint256 deadline)");

    event Transfer(address indexed from, address indexed to, uint256 value);

    function setUp() public {
        token = new ImplantTraceToken(owner, INITIAL_SUPPLY);
    }

    function test_InitialSupplyGoesToOwner() public view {
        assertEq(token.balanceOf(owner), INITIAL_SUPPLY);
        assertEq(token.totalSupply(), INITIAL_SUPPLY);
        assertEq(token.decimals(), 18);
        assertEq(token.name(), "Implant Traceability Token");
        assertEq(token.symbol(), "ITRC");
    }

    function test_ApproveAndTransferFrom() public {
        vm.prank(owner);
        token.approve(alice, 50e18);

        vm.prank(alice);
        token.transferFrom(owner, alice, 30e18);

        assertEq(token.allowance(owner, alice), 20e18);
        assertEq(token.balanceOf(alice), 30e18);
    }

    function testFuzz_Transfer(uint256 amount) public {
        amount = bound(amount, 0, token.balanceOf(owner));

        vm.prank(owner);
        token.transfer(alice, amount);

        assertEq(token.balanceOf(alice), amount);
    }

    function test_EmitTransferEvent() public {
        uint256 amount = 250e18;

        vm.prank(owner);
        vm.expectEmit(true, true, false, true);
        emit Transfer(owner, alice, amount);
        token.transfer(alice, amount);
    }

    function test_TransferRevertsIfInsufficientBalance() public {
        uint256 aliceBalance = token.balanceOf(alice);
        uint256 amountToSend = aliceBalance + 1e18;

        vm.prank(alice);
        vm.expectRevert(
            abi.encodeWithSelector(
                IERC20Errors.ERC20InsufficientBalance.selector,
                alice,
                aliceBalance,
                amountToSend
            )
        );
        token.transfer(owner, amountToSend);
    }

    function test_PermitEIP2612() public {
        (address signer, uint256 signerPrivateKey) = makeAddrAndKey("signer");
        address spender = alice;
        uint256 value = 120e18;
        uint256 deadline = block.timestamp + 1 hours;
        uint256 nonce = token.nonces(signer);

        bytes32 structHash = keccak256(
            abi.encode(PERMIT_TYPEHASH, signer, spender, value, nonce, deadline)
        );
        bytes32 digest = keccak256(
            abi.encodePacked("\x19\x01", token.DOMAIN_SEPARATOR(), structHash)
        );

        (uint8 v, bytes32 r, bytes32 s) = vm.sign(signerPrivateKey, digest);

        token.permit(signer, spender, value, deadline, v, r, s);

        assertEq(token.allowance(signer, spender), value);
        assertEq(token.nonces(signer), nonce + 1);
    }
}