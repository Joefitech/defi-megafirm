// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface IERC20 {
    function transferFrom(address from, address to, uint256 amount) external returns (bool);
    function transfer(address to, uint256 amount) external returns (bool);
    function balanceOf(address account) external view returns (uint256);
}

contract DEX {
    IERC20 public immutable tokenWETH;
    IERC20 public immutable tokenUSDC;

    uint256 public reserveWETH;
    uint256 public reserveUSDC;

    uint256 public totalLiquidityShares;
    mapping(address => uint256) public liquiditySharesOf;

    event LiquidityAdded(address indexed provider, uint256 amountWETH, uint256 amountUSDC, uint256 shares);
    event LiquidityRemoved(address indexed provider, uint256 amountWETH, uint256 amountUSDC, uint256 shares);
    event Swap(address indexed trader, address tokenIn, uint256 amountIn, uint256 amountOut);

    constructor(address _weth, address _usdc) {
        tokenWETH = IERC20(_weth);
        tokenUSDC = IERC20(_usdc);
    }

    // 1. ADD LIQUIDITY: Providers deposit both tokens to earn pool shares
    function addLiquidity(uint256 amountWETH, uint256 amountUSDC) external returns (uint256 shares) {
        tokenWETH.transferFrom(msg.sender, address(this), amountWETH);
        tokenUSDC.transferFrom(msg.sender, address(this), amountUSDC);

        if (totalLiquidityShares == 0) {
            // Initial pool ratio setter (geometric mean fallback)
            shares = amountWETH; 
        } else {
            // Enforce that additions maintain the strict pool ratio
            uint256 shareWETH = (amountWETH * totalLiquidityShares) / reserveWETH;
            uint256 shareUSDC = (amountUSDC * totalLiquidityShares) / reserveUSDC;
            require(shareWETH == shareUSDC, "Must deposit assets in equal ratio");
            shares = shareWETH;
        }

        require(shares > 0, "Shares minted must be greater than 0");
        
        reserveWETH += amountWETH;
        reserveUSDC += amountUSDC;
        
        totalLiquidityShares += shares;
        liquiditySharesOf[msg.sender] += shares;

        emit LiquidityAdded(msg.sender, amountWETH, amountUSDC, shares);
    }

    // 2. SWAP ENGINE: Pure x * y = k math logic
    function getSwapAmountOut(uint256 amountIn, uint256 reserveIn, uint256 reserveOut) public pure returns (uint256) {
        require(amountIn > 0, "Invalid input amount");
        require(reserveIn > 0 && reserveOut > 0, "Empty liquidity pool");

        // x * y = k formula rearranged to solve for tokenOut:
        // amountOut = (reserveOut * amountIn) / (reserveIn + amountIn)
        uint256 numerator = reserveOut * amountIn;
        uint256 denominator = reserveIn + amountIn;
        return numerator / denominator;
    }

    function swap(address tokenIn, uint256 amountIn) external returns (uint256 amountOut) {
        require(tokenIn == address(tokenWETH) || tokenIn == address(tokenUSDC), "Invalid token input");

        bool isWETH = tokenIn == address(tokenWETH);
        (IERC20 tIn, IERC20 tOut, uint256 resIn, uint256 resOut) = isWETH 
            ? (tokenWETH, tokenUSDC, reserveWETH, reserveUSDC) 
            : (tokenUSDC, tokenWETH, reserveUSDC, reserveWETH);

        tIn.transferFrom(msg.sender, address(this), amountIn);

        amountOut = getSwapAmountOut(amountIn, resIn, resOut);

        if (isWETH) {
            reserveWETH += amountIn;
            reserveUSDC -= amountOut;
        } else {
            reserveUSDC += amountIn;
            reserveWETH -= amountOut;
        }

        tOut.transfer(msg.sender, amountOut);
        emit Swap(msg.sender, tokenIn, amountIn, amountOut);
    }
}