// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface IERC20 {
    function transferFrom(address from, address to, uint256 amount) external returns (bool);
    function transfer(address to, uint256 amount) external returns (bool);
    function balanceOf(address account) external view returns (uint256);
}

contract LendingPool {
    IERC20 public immutable tokenWETH;
    IERC20 public immutable tokenUSDC;

    // Track user accounting
    mapping(address => uint256) public collateralDeposited; // WETH user put up as insurance
    mapping(address => uint256) public debtBorrowed;        // USDC user owes the protocol

    event Deposited(address indexed user, uint256 amount);
    event Borrowed(address indexed user, uint256 amount);
    event Repaid(address indexed user, uint256 amount);

    constructor(address _weth, address _usdc) {
        tokenWETH = IERC20(_weth);
        tokenUSDC = IERC20(_usdc);
    }

    // 1. DEPOSIT COLLATERAL: User locks up WETH
    function depositCollateral(uint256 amount) external {
        require(amount > 0, "Must deposit more than 0");
        tokenWETH.transferFrom(msg.sender, address(this), amount);
        collateralDeposited[msg.sender] += amount;
        emit Deposited(msg.sender, amount);
    }

    // 2. BORROW: User pulls out USDC against their locked WETH
    // For this simple mock version, we'll assume a fixed safe ratio (1 WETH lets you borrow up to 2000 USDC)
    function borrow(uint256 usdcAmount) external {
        require(usdcAmount > 0, "Must borrow more than 0");
        
        uint256 collateral = collateralDeposited[msg.sender];
        uint256 currentDebt = debtBorrowed[msg.sender];
        
        // Simple safe borrowing threshold check:
        uint256 maxBorrowPower = collateral * 2000; 
        require(currentDebt + usdcAmount <= maxBorrowPower, "Inadequate collateralization");

        debtBorrowed[msg.sender] += usdcAmount;
        tokenUSDC.transfer(msg.sender, usdcAmount);
        emit Borrowed(msg.sender, usdcAmount);
    }

    // 3. REPAY: User returns USDC to free up their collateral
    function repay(uint256 usdcAmount) external {
        require(usdcAmount > 0, "Must repay more than 0");
        require(debtBorrowed[msg.sender] >= usdcAmount, "Repaying more than owed");

        tokenUSDC.transferFrom(msg.sender, address(this), usdcAmount);
        debtBorrowed[msg.sender] -= usdcAmount;
        emit Repaid(msg.sender, usdcAmount);
    }
}