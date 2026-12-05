// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {ERC20Permit} from "@openzeppelin/contracts/token/ERC20/extensions/ERC20Permit.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

/// @title PagoToken
/// @notice Token ERC-20 de pagos para la pasarela. Usa 6 decimales (como USDC)
///         para que 1 PAGO = 1_000_000 unidades mínimas y los montos se lean como moneda.
/// @dev Incluye EIP-2612 (permit) para aprobar con una firma off-chain.
contract PagoToken is ERC20, ERC20Permit, Ownable {
    constructor(address initialOwner, uint256 initialSupply)
        ERC20("Pago Token", "PAGO")
        ERC20Permit("Pago Token")
        Ownable(initialOwner)
    {
        _mint(initialOwner, initialSupply);
    }

    /// @notice Acuña nuevos tokens. Solo el owner puede hacerlo.
    function mint(address to, uint256 amount) external onlyOwner {
        _mint(to, amount);
    }

    function decimals() public pure override returns (uint8) {
        return 6;
    }
}
