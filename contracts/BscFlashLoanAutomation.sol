// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

interface IERC20 {
    function approve(address spender, uint256 amount) external returns (bool);
    function balanceOf(address account) external view returns (uint256);
    function transfer(address to, uint256 amount) external returns (bool);
}

interface IPoolAddressesProvider {
    function getPool() external view returns (address);
}

interface IPool {
    function flashLoanSimple(
        address receiverAddress,
        address asset,
        uint256 amount,
        bytes calldata params,
        uint16 referralCode
    ) external;
}

contract OwnableLite {
    address public owner;

    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);

    modifier onlyOwner() {
        require(msg.sender == owner, "ONLY_OWNER");
        _;
    }

    constructor(address initialOwner) {
        require(initialOwner != address(0), "ZERO_OWNER");
        owner = initialOwner;
        emit OwnershipTransferred(address(0), initialOwner);
    }

    function transferOwnership(address newOwner) external onlyOwner {
        require(newOwner != address(0), "ZERO_OWNER");
        emit OwnershipTransferred(owner, newOwner);
        owner = newOwner;
    }
}

contract BscFlashLoanAutomation is OwnableLite {
    struct FlashParams {
        address router;
        bytes routerCalldata;
        address profitToken;
        uint256 minProfit;
        address requestedBy;
    }

    IPoolAddressesProvider public immutable poolAddressesProvider;
    bool public paused;

    mapping(address => bool) public allowedRouters;
    mapping(address => bool) public allowedAssets;
    mapping(address => bool) public operators;

    event PauseUpdated(bool paused);
    event RouterUpdated(address indexed router, bool allowed);
    event AssetUpdated(address indexed asset, bool allowed);
    event OperatorUpdated(address indexed operator, bool allowed);
    event FlashLoanRequested(
        address indexed requestedBy,
        address indexed asset,
        uint256 amount,
        address indexed router,
        address profitToken,
        uint256 minProfit
    );
    event FlashLoanExecuted(
        address indexed asset,
        uint256 amount,
        uint256 premium,
        address indexed router,
        address indexed profitToken,
        uint256 realizedProfit
    );
    event TokenSwept(address indexed token, address indexed to, uint256 amount);

    modifier onlyOperatorOrOwner() {
        require(msg.sender == owner || operators[msg.sender], "ONLY_OPERATOR_OR_OWNER");
        _;
    }

    modifier whenNotPaused() {
        require(!paused, "PAUSED");
        _;
    }

    constructor(address providerAddress, address initialOwner) OwnableLite(initialOwner) {
        require(providerAddress != address(0), "ZERO_PROVIDER");
        poolAddressesProvider = IPoolAddressesProvider(providerAddress);
    }

    receive() external payable {}

    function pool() public view returns (address) {
        return poolAddressesProvider.getPool();
    }

    function setPaused(bool newValue) external onlyOwner {
        paused = newValue;
        emit PauseUpdated(newValue);
    }

    function setRouter(address router, bool allowed) external onlyOwner {
        require(router != address(0), "ZERO_ROUTER");
        allowedRouters[router] = allowed;
        emit RouterUpdated(router, allowed);
    }

    function setAsset(address asset, bool allowed) external onlyOwner {
        require(asset != address(0), "ZERO_ASSET");
        allowedAssets[asset] = allowed;
        emit AssetUpdated(asset, allowed);
    }

    function setOperator(address operator, bool allowed) external onlyOwner {
        require(operator != address(0), "ZERO_OPERATOR");
        operators[operator] = allowed;
        emit OperatorUpdated(operator, allowed);
    }

    function requestFlashLoan(
        address asset,
        uint256 amount,
        address router,
        bytes calldata routerCalldata,
        address profitToken,
        uint256 minProfit
    ) external onlyOperatorOrOwner whenNotPaused {
        require(allowedAssets[asset], "ASSET_NOT_ALLOWED");
        require(allowedRouters[router], "ROUTER_NOT_ALLOWED");
        require(amount > 0, "ZERO_AMOUNT");
        require(profitToken != address(0), "ZERO_PROFIT_TOKEN");

        emit FlashLoanRequested(msg.sender, asset, amount, router, profitToken, minProfit);

        bytes memory params = abi.encode(
            FlashParams({
                router: router,
                routerCalldata: routerCalldata,
                profitToken: profitToken,
                minProfit: minProfit,
                requestedBy: msg.sender
            })
        );

        IPool(pool()).flashLoanSimple(address(this), asset, amount, params, 0);
    }

    function executeOperation(
        address asset,
        uint256 amount,
        uint256 premium,
        address initiator,
        bytes calldata params
    ) external returns (bool) {
        require(msg.sender == pool(), "UNAUTHORIZED_POOL");
        require(initiator == address(this), "BAD_INITIATOR");

        FlashParams memory flashParams = abi.decode(params, (FlashParams));
        require(allowedRouters[flashParams.router], "ROUTER_NOT_ALLOWED");
        require(allowedAssets[asset], "ASSET_NOT_ALLOWED");

        uint256 profitBalanceBefore = IERC20(flashParams.profitToken).balanceOf(address(this));

        _forceApprove(asset, flashParams.router, amount);
        (bool success,) = flashParams.router.call(flashParams.routerCalldata);
        require(success, "ROUTER_CALL_FAILED");
        _forceApprove(asset, flashParams.router, 0);

        uint256 amountOwed = amount + premium;
        uint256 assetBalance = IERC20(asset).balanceOf(address(this));
        require(assetBalance >= amountOwed, "INSUFFICIENT_REPAY_BALANCE");

        uint256 profitBalanceAfter = IERC20(flashParams.profitToken).balanceOf(address(this));
        uint256 realizedProfit;

        if (flashParams.profitToken == asset) {
            require(
                profitBalanceAfter >= profitBalanceBefore + premium + flashParams.minProfit,
                "MIN_PROFIT_NOT_MET"
            );
            realizedProfit = profitBalanceAfter - profitBalanceBefore - premium;
        } else {
            require(
                profitBalanceAfter >= profitBalanceBefore + flashParams.minProfit,
                "MIN_PROFIT_NOT_MET"
            );
            realizedProfit = profitBalanceAfter - profitBalanceBefore;
        }

        _forceApprove(asset, pool(), amountOwed);

        emit FlashLoanExecuted(
            asset,
            amount,
            premium,
            flashParams.router,
            flashParams.profitToken,
            realizedProfit
        );

        return true;
    }

    function sweepToken(address token, address to, uint256 amount) external onlyOwner {
        require(token != address(0), "ZERO_TOKEN");
        require(to != address(0), "ZERO_TO");
        _safeTransfer(token, to, amount);
        emit TokenSwept(token, to, amount);
    }

    function _forceApprove(address token, address spender, uint256 amount) internal {
        _safeApprove(token, spender, 0);
        _safeApprove(token, spender, amount);
    }

    function _safeApprove(address token, address spender, uint256 amount) internal {
        (bool success, bytes memory data) =
            token.call(abi.encodeWithSelector(IERC20.approve.selector, spender, amount));
        require(success && (data.length == 0 || abi.decode(data, (bool))), "APPROVE_FAILED");
    }

    function _safeTransfer(address token, address to, uint256 amount) internal {
        (bool success, bytes memory data) =
            token.call(abi.encodeWithSelector(IERC20.transfer.selector, to, amount));
        require(success && (data.length == 0 || abi.decode(data, (bool))), "TRANSFER_FAILED");
    }
}
