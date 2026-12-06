// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script} from "forge-std/Script.sol";
import {ImplantTraceToken} from "../src/ImplantTraceToken.sol";

contract MintScript is Script {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        address contractAddress = 0x0Bc3bCfC2500d000C354E20CF44a45b199bD7f4B;
        address recipient = 0x3E92219A4CD8FEfa888ef2Cb2cb11a5b57B9675A;
        
        // Usaremos un tokenId diferente por si el 0 ya está ocupado
        uint256 newTokenId = 1; 
        string memory uri = "ipfs://bafkreibeihifjjr34dcim2lcqqymb2r2gywuths4x3tyepojvwt7atcati";

        vm.startBroadcast(deployerPrivateKey);
        
        ImplantTraceToken token = ImplantTraceToken(contractAddress);
        
        // Intentamos mintear
        token.safeMint(recipient, newTokenId, uri);
        
        vm.stopBroadcast();
    }
}
