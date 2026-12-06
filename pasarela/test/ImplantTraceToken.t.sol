// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Test.sol";
import "../src/ImplantTraceToken.sol";

contract ImplantTraceTokenTest is Test {
    ImplantTraceToken internal nft;
    address internal owner = address(this);
    address internal user = address(0x1234);

    function setUp() public {
        nft = new ImplantTraceToken();
    }

    function test_MintAndTokenURI() public {
        string memory uri = "ipfs://CID_DEL_JSON";
        nft.safeMint(user, 0, uri);

        assertEq(nft.ownerOf(0), user);
        assertEq(nft.balanceOf(user), 1);
        assertEq(nft.tokenURI(0), uri);
    }

    function test_RevertWhen_MintNotOwner() public {
        vm.prank(user);
        vm.expectRevert();
        nft.safeMint(user, 1, "ipfs://CID_DEL_JSON");
    }
}