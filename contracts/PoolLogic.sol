// SPDX-License-Identifier: MIT
pragma solidity 0.8.27;

import {Ownable2Step, Ownable} from "@openzeppelin/contracts/access/Ownable2Step.sol";
import {SafeERC20, IERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

import {IPool} from "@aave/core-v3/contracts/interfaces/IPool.sol";
import {IAToken} from "@aave/core-v3/contracts/interfaces/IAToken.sol";

contract PoolLogic is Ownable2Step {
    using SafeERC20 for IERC20;

    /// @dev The aave pool address
    IPool private constant pool =
        IPool(0x87870Bca3F3fD6335C3F4ce8392D69350B4fA4E2);

    /// @dev The constant value helps in calculating percentages
    uint256 private constant PPM = 1_000_000;

    /// @notice The aave adapter contract address
    address public immutable aaveAdapter;

    /// @dev Constructor
    /// @param adapterAddress The aave adapter contract address
    constructor(address adapterAddress) Ownable(adapterAddress) {
        aaveAdapter = adapterAddress;
    }

    /// @notice Deposits asset of the user to aave pool
    /// @param asset The token user wants to stake
    /// @param depositAmount The token amount user wants to stake
    function deposit(IERC20 asset, uint256 depositAmount) external onlyOwner {
        asset.forceApprove(address(pool), depositAmount);
        pool.deposit(address(asset), depositAmount, address(this), 0);
    }

    /// @notice Withdraws user stakes
    /// @param adminShare The admin share
    /// @param user The address of the user
    /// @param aToken The aToken address
    /// @param asset The token user wants to withdraw
    /// @param amount The amount to withdraw
    function withdraw(
        uint256 adminShare,
        address user,
        IAToken aToken,
        IERC20 asset,
        uint256 amount
    ) external onlyOwner {
        aToken.approve(address(pool), amount + adminShare);
        pool.withdraw(address(asset), amount + adminShare, address(this));
        asset.safeTransfer(user, amount);
        asset.safeTransfer(aaveAdapter, adminShare);
    }
}
