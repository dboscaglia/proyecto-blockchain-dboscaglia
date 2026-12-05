// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {IERC20Errors} from "@openzeppelin/contracts/interfaces/draft-IERC6093.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {ERC20Permit} from "@openzeppelin/contracts/token/ERC20/extensions/ERC20Permit.sol";
import {PagoToken} from "../src/PagoToken.sol";

contract PagoTokenTest is Test {
    PagoToken token;
    address owner = makeAddr("owner");
    address alice = makeAddr("alice");
    address comercio = makeAddr("comercio");
    uint256 constant INITIAL_SUPPLY = 1_000_000e6; // 1.000.000 PAGO

    bytes32 private constant PERMIT_TYPEHASH =
        keccak256("Permit(address owner,address spender,uint256 value,uint256 nonce,uint256 deadline)");

    event Transfer(address indexed from, address indexed to, uint256 value);
    event Approval(address indexed owner, address indexed spender, uint256 value);

    function setUp() public {
        token = new PagoToken(owner, INITIAL_SUPPLY);
    }

    // ---------- Estado inicial ----------

    function test_Metadata() public view {
        assertEq(token.name(), "Pago Token");
        assertEq(token.symbol(), "PAGO");
        assertEq(token.decimals(), 6);
        assertEq(token.owner(), owner);
    }

    function test_InitialSupplyGoesToOwner() public view {
        assertEq(token.totalSupply(), INITIAL_SUPPLY);
        assertEq(token.balanceOf(owner), INITIAL_SUPPLY);
    }

    // ---------- Transfer ----------

    function test_Transfer() public {
        vm.prank(owner);
        token.transfer(alice, 100e6);

        assertEq(token.balanceOf(alice), 100e6);
        assertEq(token.balanceOf(owner), INITIAL_SUPPLY - 100e6);
    }

    function test_EmitTransferEvent() public {
        vm.expectEmit(true, true, false, true);
        emit Transfer(owner, alice, 250e6);

        vm.prank(owner);
        token.transfer(alice, 250e6);
    }

    function test_RevertWhen_TransferInsufficientBalance() public {
        vm.prank(alice);
        vm.expectRevert(
            abi.encodeWithSelector(IERC20Errors.ERC20InsufficientBalance.selector, alice, 0, 1e6)
        );
        token.transfer(owner, 1e6);
    }

    function test_RevertWhen_TransferToZeroAddress() public {
        vm.prank(owner);
        vm.expectRevert(abi.encodeWithSelector(IERC20Errors.ERC20InvalidReceiver.selector, address(0)));
        token.transfer(address(0), 1e6);
    }

    function testFuzz_Transfer(uint256 amount) public {
        amount = bound(amount, 0, INITIAL_SUPPLY);

        vm.prank(owner);
        token.transfer(alice, amount);

        assertEq(token.balanceOf(alice), amount);
        assertEq(token.balanceOf(owner) + token.balanceOf(alice), INITIAL_SUPPLY);
    }

    // ---------- Approve / transferFrom (flujo de pasarela) ----------

    function test_ApproveEmitsEvent() public {
        vm.expectEmit(true, true, false, true);
        emit Approval(owner, comercio, 50e6);

        vm.prank(owner);
        token.approve(comercio, 50e6);
        assertEq(token.allowance(owner, comercio), 50e6);
    }

    function test_ApproveAndTransferFrom() public {
        vm.prank(owner);
        token.approve(comercio, 50e6);

        vm.prank(comercio);
        token.transferFrom(owner, comercio, 30e6);

        assertEq(token.allowance(owner, comercio), 20e6);
        assertEq(token.balanceOf(comercio), 30e6);
    }

    function test_RevertWhen_TransferFromExceedsAllowance() public {
        vm.prank(owner);
        token.approve(comercio, 10e6);

        vm.prank(comercio);
        vm.expectRevert(
            abi.encodeWithSelector(IERC20Errors.ERC20InsufficientAllowance.selector, comercio, 10e6, 11e6)
        );
        token.transferFrom(owner, comercio, 11e6);
    }

    // ---------- Mint ----------

    function test_OwnerCanMint() public {
        vm.prank(owner);
        token.mint(alice, 500e6);

        assertEq(token.balanceOf(alice), 500e6);
        assertEq(token.totalSupply(), INITIAL_SUPPLY + 500e6);
    }

    function test_RevertWhen_NonOwnerMints() public {
        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, alice));
        token.mint(alice, 1e6);
    }

    // ---------- Permit (EIP-2612) ----------

    function _signPermit(uint256 pk, address signer, address spender, uint256 value, uint256 nonce, uint256 deadline)
        internal
        view
        returns (uint8 v, bytes32 r, bytes32 s)
    {
        bytes32 structHash = keccak256(abi.encode(PERMIT_TYPEHASH, signer, spender, value, nonce, deadline));
        bytes32 digest = keccak256(abi.encodePacked("\x19\x01", token.DOMAIN_SEPARATOR(), structHash));
        (v, r, s) = vm.sign(pk, digest);
    }

    function test_Permit() public {
        (address signer, uint256 pk) = makeAddrAndKey("signer");
        uint256 deadline = block.timestamp + 1 hours;
        (uint8 v, bytes32 r, bytes32 s) = _signPermit(pk, signer, comercio, 120e6, 0, deadline);

        // Cualquiera (p. ej. el comercio) puede enviar la firma y pagar el gas.
        vm.prank(comercio);
        token.permit(signer, comercio, 120e6, deadline, v, r, s);

        assertEq(token.allowance(signer, comercio), 120e6);
        assertEq(token.nonces(signer), 1);
    }

    function test_RevertWhen_PermitReplayed() public {
        (address signer, uint256 pk) = makeAddrAndKey("signer");
        uint256 deadline = block.timestamp + 1 hours;
        (uint8 v, bytes32 r, bytes32 s) = _signPermit(pk, signer, comercio, 120e6, 0, deadline);

        token.permit(signer, comercio, 120e6, deadline, v, r, s);

        // La misma firma no sirve dos veces: el nonce ya avanzó.
        vm.expectRevert();
        token.permit(signer, comercio, 120e6, deadline, v, r, s);
    }

    function test_RevertWhen_PermitExpired() public {
        (address signer, uint256 pk) = makeAddrAndKey("signer");
        uint256 deadline = block.timestamp + 1 hours;
        (uint8 v, bytes32 r, bytes32 s) = _signPermit(pk, signer, comercio, 120e6, 0, deadline);

        vm.warp(deadline + 1);
        vm.expectRevert(abi.encodeWithSelector(ERC20Permit.ERC2612ExpiredSignature.selector, deadline));
        token.permit(signer, comercio, 120e6, deadline, v, r, s);
    }
}
