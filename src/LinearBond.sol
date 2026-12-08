// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title LinearBond
/// @notice Fixed-maturity bond series with linear redemption value and event logging.
/// @dev Self-contained implementation for solc 0.8.20 or newer. No external imports.
contract LinearBond {
    /// @notice Bond series parameters.
    struct Series {
        uint256 price;
        uint256 redemptionValue;
        uint64 issueClose;
        uint64 maturity;
        uint256 cap;
        uint256 sold;
        uint256 redeemed;
        uint256 proceeds;
        bool exists;
    }

    /// @notice Address allowed to create series and withdraw proceeds.
    address public owner;

    /// @notice Reentrancy lock for redemption and withdrawal paths.
    bool private _locked;

    /// @notice Series data by identifier.
    mapping(uint256 => Series) private _series;

    /// @notice Bond balances by series and holder.
    mapping(uint256 => mapping(address => uint256)) private _balances;

    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);
    event SeriesCreated(uint256 indexed seriesId, uint256 price, uint256 redemptionValue, uint64 issueClose, uint64 maturity, uint256 cap);
    event BondPurchased(uint256 indexed seriesId, address indexed buyer, uint256 quantity, uint256 cost);
    event BondRedeemed(uint256 indexed seriesId, address indexed holder, uint256 quantity, uint256 payout);
    event ProceedsWithdrawn(uint256 indexed seriesId, address indexed to, uint256 amount);

    error Unauthorized();
    error InvalidSeries();
    error SeriesAlreadyExists();
    error InvalidWindow();
    error InvalidAmount();
    error IssueClosed();
    error MaturityNotReached();
    error CapExceeded();
    error InsufficientBonds();
    error TransferFailed();
    error ReentrantCall();

    modifier onlyOwner() {
        if (msg.sender != owner) revert Unauthorized();
        _;
    }

    modifier nonReentrant() {
        if (_locked) revert ReentrantCall();
        _locked = true;
        _;
        _locked = false;
    }

    constructor() {
        owner = msg.sender;
        emit OwnershipTransferred(address(0), msg.sender);
    }

    /// @notice Transfer administrative control.
    function transferOwnership(address newOwner) external onlyOwner {
        if (newOwner == address(0)) revert InvalidAmount();
        emit OwnershipTransferred(owner, newOwner);
        owner = newOwner;
    }

    /// @notice Create a bond series with a fixed price, redemption value, issue close, and maturity.
    function createSeries(
        uint256 seriesId,
        uint256 price,
        uint256 redemptionValue,
        uint64 issueClose,
        uint64 maturity,
        uint256 cap
    ) external onlyOwner {
        if (_series[seriesId].exists) revert SeriesAlreadyExists();
        if (price == 0 || redemptionValue == 0 || cap == 0) revert InvalidAmount();
        if (issueClose <= block.timestamp || maturity <= issueClose) revert InvalidWindow();

        _series[seriesId] = Series({
            price: price,
            redemptionValue: redemptionValue,
            issueClose: issueClose,
            maturity: maturity,
            cap: cap,
            sold: 0,
            redeemed: 0,
            proceeds: 0,
            exists: true
        });

        emit SeriesCreated(seriesId, price, redemptionValue, issueClose, maturity, cap);
    }

    /// @notice Buy a quantity of bonds from an open series.
    /// @dev The caller must send exactly price * quantity in wei.
    function buy(uint256 seriesId, uint256 quantity) external payable nonReentrant {
        Series storage s = _series[seriesId];
        if (!s.exists) revert InvalidSeries();
        if (quantity == 0) revert InvalidAmount();
        if (block.timestamp > s.issueClose) revert IssueClosed();
        if (s.sold + quantity > s.cap) revert CapExceeded();

        uint256 cost = s.price * quantity;
        if (msg.value != cost) revert InvalidAmount();

        s.sold += quantity;
        s.proceeds += cost;
        _balances[seriesId][msg.sender] += quantity;

        emit BondPurchased(seriesId, msg.sender, quantity, cost);
    }

    /// @notice Redeem matured bonds for the fixed redemption value.
    function redeem(uint256 seriesId, uint256 quantity) external nonReentrant {
        Series storage s = _series[seriesId];
        if (!s.exists) revert InvalidSeries();
        if (block.timestamp < s.maturity) revert MaturityNotReached();
        if (quantity == 0) revert InvalidAmount();
        if (_balances[seriesId][msg.sender] < quantity) revert InsufficientBonds();

        uint256 payout = s.redemptionValue * quantity;
        _balances[seriesId][msg.sender] -= quantity;
        s.redeemed += quantity;

        (bool ok, ) = msg.sender.call{value: payout}("");
        if (!ok) revert TransferFailed();

        emit BondRedeemed(seriesId, msg.sender, quantity, payout);
    }

    /// @notice Withdraw sale proceeds for a series.
    function withdrawProceeds(uint256 seriesId, address payable to) external onlyOwner nonReentrant {
        Series storage s = _series[seriesId];
        if (!s.exists) revert InvalidSeries();
        if (to == address(0)) revert InvalidAmount();
        uint256 amount = s.proceeds;
        if (amount == 0) revert InvalidAmount();

        s.proceeds = 0;
        (bool ok, ) = to.call{value: amount}("");
        if (!ok) revert TransferFailed();

        emit ProceedsWithdrawn(seriesId, to, amount);
    }

    /// @notice Read the full parameter and accounting record for a series.
    function getSeries(uint256 seriesId) external view returns (Series memory) {
        if (!_series[seriesId].exists) revert InvalidSeries();
        return _series[seriesId];
    }

    /// @notice Quote the exact cost of buying a quantity from a series.
    function quoteCost(uint256 seriesId, uint256 quantity) external view returns (uint256) {
        Series storage s = _series[seriesId];
        if (!s.exists) revert InvalidSeries();
        return s.price * quantity;
    }

    /// @notice Quote the payout for redeeming a quantity from a series.
    function quoteRedemption(uint256 seriesId, uint256 quantity) external view returns (uint256) {
        Series storage s = _series[seriesId];
        if (!s.exists) revert InvalidSeries();
        return s.redemptionValue * quantity;
    }

    /// @notice Return the bond balance for a holder in a series.
    function balanceOf(uint256 seriesId, address holder) external view returns (uint256) {
        return _balances[seriesId][holder];
    }

    /// @notice Quote costs for several series and quantities in one call.
    function quoteBatch(uint256[] calldata seriesIds, uint256[] calldata quantities)
        external
        view
        returns (uint256[] memory costs)
    {
        if (seriesIds.length != quantities.length) revert InvalidAmount();
        costs = new uint256[](seriesIds.length);
        for (uint256 i = 0; i < seriesIds.length; i++) {
            Series storage s = _series[seriesIds[i]];
            if (!s.exists) revert InvalidSeries();
            costs[i] = s.price * quantities[i];
        }
    }

    /// @notice Return whether a series can currently be bought.
    function isOpen(uint256 seriesId) external view returns (bool) {
        Series storage s = _series[seriesId];
        return s.exists && block.timestamp <= s.issueClose && s.sold < s.cap;
    }
}
