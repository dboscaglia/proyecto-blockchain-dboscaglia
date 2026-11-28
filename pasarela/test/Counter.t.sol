// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {Counter} from "../src/Counter.sol";

contract CounterTest is Test {
    Counter public counter;
    address public alice = address(0xA11CE);

    event NumberSet(address indexed by, uint256 oldValue, uint256 newValue);

    function setUp() public {
        counter = new Counter();
    }

    function test_SetNumber_And_Increment() public {
        counter.setNumber(7);
        assertEq(counter.number(), 7);

        counter.increment();
        assertEq(counter.number(), 8);
    }

    function test_Emits_NumberSet() public {
        vm.expectEmit(true, false, false, true);
        emit Counter.NumberSet(address(this), 0, 7);
        counter.setNumber(7);
    }

    function test_RevertWhen_NotOwner() public {
        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(Counter.NotOwner.selector, alice));
        counter.setNumber(10);
    }

    function test_RevertWhen_MaxReached() public {
        counter.setNumber(100);
        vm.expectRevert(abi.encodeWithSelector(Counter.MaxReached.selector, 100));
        counter.increment();
    }

    function testFuzz_SetNumber(uint256 x) public {
        counter.setNumber(x);
        assertEq(counter.number(), x);
    }
}
