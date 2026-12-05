// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script, console} from "forge-std/Script.sol";
import {ImplantTraceToken} from "../src/ImplantTraceToken.sol";

contract DeployImplantTraceToken is Script {
    function run() external returns (ImplantTraceToken token) {
        vm.startBroadcast();
        (, address deployer,) = vm.readCallers();
        token = new ImplantTraceToken(deployer, 1_000_000e18);
        vm.stopBroadcast();
        console.log("ImplantTraceToken desplegado en:", address(token));
        console.log("Owner:", token.owner());
    }
}