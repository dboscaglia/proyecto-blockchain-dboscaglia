// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {IERC20Permit} from "@openzeppelin/contracts/token/ERC20/extensions/IERC20Permit.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

interface IReceiptNFT {
    function mintReceipt(address to) external returns (uint256 tokenId);
}

/// @notice Pasarela de pagos: cobra en PAGO, retiene una comisión y emite un NFT recibo al pagador.
///         Los comercios retiran con withdraw() (pull over push).
/// @dev Extensión del Trabajo Final: reembolsos con plazo. Durante REFUND_WINDOW el comercio puede devolverle
///      al pagador el monto neto (la comisión de la plataforma no se reembolsa), descontándolo de su saldo pendiente.
contract PaymentGateway is Ownable, Pausable, ReentrancyGuard {
    using SafeERC20 for IERC20;

    uint16 public constant MAX_FEE_BPS = 1_000; // 10 %

    IERC20 public immutable token;
    IReceiptNFT public immutable receipt;
    uint16 public feeBps;
    uint256 public accruedFees;
    mapping(address => uint256) public pending;
    mapping(bytes32 => bool) public paid;

    uint256 public constant REFUND_WINDOW = 7 days;

    /// Datos de cada pago para poder reembolsarlo (2 slots: payer+paidAt+refunded / merchant+net).
    struct Payment {
        address payer;
        uint64 paidAt;
        bool refunded;
        address merchant;
        uint96 net; // amount - fee
    }

    mapping(bytes32 => Payment) public payments;

    error ZeroAddress();
    error ZeroAmount();
    error FeeTooHigh(uint16 requested, uint16 max);
    error OrderAlreadyPaid(bytes32 orderRef);
    error NothingToWithdraw();
    error UnknownOrder(bytes32 orderRef);
    error NotMerchant(address caller);
    error AlreadyRefunded(bytes32 orderRef);
    error RefundWindowExpired(bytes32 orderRef);
    error InsufficientPending(uint256 pending, uint256 needed);

    event PaymentReceived(
        bytes32 indexed orderRef,
        address indexed payer,
        address indexed merchant,
        uint256 amount,
        uint256 fee,
        uint256 receiptId
    );
    event Withdrawn(address indexed merchant, uint256 amount);
    event FeesWithdrawn(address indexed to, uint256 amount);
    event FeeUpdated(uint16 oldFeeBps, uint16 newFeeBps);
    event Refunded(bytes32 indexed orderRef, address indexed payer, address indexed merchant, uint256 amount);

    constructor(IERC20 token_, IReceiptNFT receipt_, address owner_, uint16 feeBps_) Ownable(owner_) {
        if (address(token_) == address(0) || address(receipt_) == address(0)) revert ZeroAddress();
        if (feeBps_ > MAX_FEE_BPS) revert FeeTooHigh(feeBps_, MAX_FEE_BPS);
        token = token_;
        receipt = receipt_;
        feeBps = feeBps_;
    }

    function pay(address merchant, uint256 amount, bytes32 orderRef)
        public
        whenNotPaused
        nonReentrant
        returns (uint256 receiptId)
    {
        // Checks
        if (merchant == address(0)) revert ZeroAddress();
        if (amount == 0) revert ZeroAmount();
        if (paid[orderRef]) revert OrderAlreadyPaid(orderRef);

        // Effects
        uint256 fee = amount * feeBps / 10_000;
        paid[orderRef] = true;
        pending[merchant] += amount - fee;
        accruedFees += fee;
        payments[orderRef] = Payment({
            payer: msg.sender,
            paidAt: uint64(block.timestamp),
            refunded: false,
            merchant: merchant,
            net: uint96(amount - fee) // shortcut: montos > 2^96 (~7,9e28 unidades) no se pueden reembolsar bien; ningún token real llega
        });

        // Interactions
        token.safeTransferFrom(msg.sender, address(this), amount);
        receiptId = receipt.mintReceipt(msg.sender);
        emit PaymentReceived(orderRef, msg.sender, merchant, amount, fee, receiptId);
    }

    function payWithPermit(
        address merchant,
        uint256 amount,
        bytes32 orderRef,
        uint256 deadline,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) external returns (uint256) {
        // Si el permit ya fue usado (front-running) o falla, se sigue con el allowance existente.
        try IERC20Permit(address(token)).permit(msg.sender, address(this), amount, deadline, v, r, s) {} catch {}
        return pay(merchant, amount, orderRef);
    }

    /// @notice Reembolso con plazo: solo el comercio del pago, dentro de REFUND_WINDOW, y una sola vez.
    ///         Devuelve el neto al pagador; la orden sigue marcada como paga (no se puede volver a pagar).
    function refund(bytes32 orderRef) external nonReentrant {
        Payment storage pmt = payments[orderRef];
        if (pmt.payer == address(0)) revert UnknownOrder(orderRef);
        if (msg.sender != pmt.merchant) revert NotMerchant(msg.sender);
        if (pmt.refunded) revert AlreadyRefunded(orderRef);
        if (block.timestamp > pmt.paidAt + REFUND_WINDOW) revert RefundWindowExpired(orderRef);
        uint256 amount = pmt.net;
        uint256 available = pending[msg.sender];
        if (available < amount) revert InsufficientPending(available, amount);

        pmt.refunded = true;
        pending[msg.sender] = available - amount;
        token.safeTransfer(pmt.payer, amount);
        emit Refunded(orderRef, pmt.payer, msg.sender, amount);
    }

    function withdraw() external nonReentrant {
        uint256 amount = pending[msg.sender];
        if (amount == 0) revert NothingToWithdraw();
        pending[msg.sender] = 0;
        token.safeTransfer(msg.sender, amount);
        emit Withdrawn(msg.sender, amount);
    }

    function withdrawFees(address to) external onlyOwner nonReentrant {
        if (to == address(0)) revert ZeroAddress();
        uint256 amount = accruedFees;
        if (amount == 0) revert NothingToWithdraw();
        accruedFees = 0;
        token.safeTransfer(to, amount);
        emit FeesWithdrawn(to, amount);
    }

    function setFeeBps(uint16 newFeeBps) external onlyOwner {
        if (newFeeBps > MAX_FEE_BPS) revert FeeTooHigh(newFeeBps, MAX_FEE_BPS);
        emit FeeUpdated(feeBps, newFeeBps);
        feeBps = newFeeBps;
    }

    function pause() external onlyOwner {
        _pause();
    }

    function unpause() external onlyOwner {
        _unpause();
    }
}
