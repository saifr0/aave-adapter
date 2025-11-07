// SPDX-License-Identifier: MIT
pragma solidity 0.8.27;

import { SafeERC20, IERC20 } from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import { Ownable2Step, Ownable } from "@openzeppelin/contracts/access/Ownable2Step.sol";
import { ReentrancyGuardTransient } from "@openzeppelin/contracts/utils/ReentrancyGuardTransient.sol";

import { IPool } from "@aave/core-v3/contracts/interfaces/IPool.sol";
import { IAToken } from "@aave/core-v3/contracts/interfaces/IAToken.sol";

import { PoolLogic } from "./PoolLogic.sol";

/// @title AaveAdapter contract
/// @notice Implements staking of multiple assets
/// @dev The contract allows users to stake multiple tokens and earn rewards
contract AaveAdapter is Ownable2Step, ReentrancyGuardTransient {
    using SafeERC20 for IERC20;

    /// @member user The address of the user
    /// @member depositContract The address of despositor contract
    /// @member aToken The aToken address
    /// @member depositAmount The amount helps in calculating rewards
    struct Info {
        address user;
        address depositContract;
        IAToken aToken;
        uint256 depositAmount;
    }

    uint256 public constant PPM = 1_000_000;

    /// @notice The aave pool address
    IPool public immutable pool;

    /// @notice The admin share percentage
    uint256 public userSharePercentPPM;

    /// @notice The admin address
    address public admin;

    /// @notice The proposed new admin (waiting for acceptance).
    address public proposedAdmin;

    /// @notice Gives user stake for each asset
    mapping(address user => mapping(IERC20 asset => Info)) public userStakes;

    mapping(address => address) public aTokens;

    /// @dev Emitted when user stakes an asset
    event Deposited(address user, IERC20 asset, uint256 amount);

    /// @dev Emitted when admin stakes an asset
    event AdminDeposited(address admin, IERC20 asset, uint256 amount);

    /// @dev Emitted when user withdraws his stakes
    event Withdraw(address user, IERC20 asset, uint256 withdrawAmount, uint256 adminAmount);

    /// @dev Emitted when admin withdraws his stakes
    event AdminWithdraw(address admin, IERC20 asset, uint256 amount);

    /// @dev Emitted when an admin proposes a new admin.
    event AdminProposed(address indexed oldAdmin, address indexed newAdmin);

    /// @dev Emitted when a new admin is accepted.
    event AdminAccepted(address indexed newAdmin);

    /// @dev Emitted when user share percentage is changed
    event UserSharePercentChanged(uint256 oldSharePercent, uint256 newSharePercent);

    /// @notice Thrown when a value is set to an identical value
    error IdenticalValue();

    /// @notice Thrown when an unauthorized user attempts an admin function
    error Unauthorized();

    /// @notice Thrown when user withdraws amount more than he staked
    error InvalidAmount();

    /// @notice Thrown when updating an address with zero address
    error ZeroAddress();

    /// @notice Thrown when asset of aToken is invalid or asset address is zero while depositing
    error InvalidTokens();

    /// @notice Thrown when value to transfer/update is zero
    error ZeroValue();

    /// @notice Thrown when caller is not admin
    error OnlyAdmin();

    /// @dev Ensures that only admin can call
    modifier onlyAdmin() {
        _checkAdmin();
        _;
    }

    /// @dev Constructor
    /// @param poolAddress The pool contract address
    /// @param adminAddress The admin wallet address
    /// @param owner The owner wallet address
    /// @param userSharePercentPPMInit The user share percentage in ppm
    constructor(
        IPool poolAddress,
        address adminAddress,
        address owner,
        uint256 userSharePercentPPMInit
    ) Ownable(owner) {
        if (address(poolAddress) == address(0) || adminAddress == address(0)) {
            revert ZeroAddress();
        }

        pool = poolAddress;
        admin = adminAddress;
        userSharePercentPPM = userSharePercentPPMInit;
    }

    /// @notice Deposits asset of the user to earn rewards
    /// @param balanceId It can be any 32-byte value
    /// @param asset The token user wants to stake
    /// @param depositAmount The token amount user wants to stake
    /// @param aToken The aToken of the asset
    function deposit(bytes32 balanceId, IERC20 asset, uint256 depositAmount, IAToken aToken) external nonReentrant {
        if (address(asset) == address(0) || aToken.UNDERLYING_ASSET_ADDRESS() != address(asset)) {
            revert InvalidTokens();
        }

        if (depositAmount == 0) {
            revert ZeroValue();
        }

        Info memory stake = userStakes[msg.sender][asset];

        if (stake.depositContract == address(0)) {
            bytes memory logicBytecodeWithArgs = abi.encodePacked(
                type(PoolLogic).creationCode,
                abi.encode(address(this))
            );

            address depositContract;

            assembly {
                depositContract := create2(0, add(logicBytecodeWithArgs, 0x20), mload(logicBytecodeWithArgs), balanceId)
            }

            if (address(depositContract) == address(0)) {
                revert ZeroAddress();
            }

            userStakes[msg.sender][asset].depositContract = depositContract;
            stake.depositContract = depositContract;
        }

        asset.safeTransferFrom(msg.sender, stake.depositContract, depositAmount);
        PoolLogic(stake.depositContract).deposit(asset, depositAmount);
        userStakes[msg.sender][asset] = Info({
            user: msg.sender,
            aToken: aToken,
            depositAmount: stake.depositAmount + depositAmount,
            depositContract: stake.depositContract
        });

        emit Deposited(msg.sender, asset, depositAmount);
    }

    /// @notice Withdraws user stakes
    /// @param asset The token user wants to withdraw
    /// @param withdrawAmount The amount to withdraw
    function withdraw(IERC20 asset, uint256 withdrawAmount) external nonReentrant {
        Info memory stake = userStakes[msg.sender][asset];
        uint256 gains = stake.aToken.balanceOf(stake.depositContract) - stake.depositAmount;
        uint256 userGains = (gains * userSharePercentPPM) / PPM;
        uint256 maxWithdrawl = stake.depositAmount + userGains;

        if (withdrawAmount > maxWithdrawl) {
            revert InvalidAmount();
        }

        userStakes[msg.sender][asset].depositAmount = maxWithdrawl - withdrawAmount;

        uint256 adminShareAmount = gains - userGains;

        PoolLogic(stake.depositContract).withdraw(adminShareAmount, msg.sender, stake.aToken, asset, withdrawAmount);

        emit Withdraw(msg.sender, asset, withdrawAmount, adminShareAmount);

        asset.forceApprove(address(pool), adminShareAmount);

        pool.deposit(address(asset), adminShareAmount, address(this), 0);

        userStakes[admin][asset] = Info({
            user: admin,
            aToken: stake.aToken,
            depositAmount: userStakes[admin][asset].depositAmount + adminShareAmount,
            depositContract: address(this)
        });

        emit AdminDeposited(admin, asset, adminShareAmount);
    }

    function calculateUserRewards(
        address user,
        IERC20 asset
    ) external view returns (uint256 userGains, uint256 maxWithdrawl) {
        Info memory stake = userStakes[user][asset];
        uint256 gains = stake.aToken.balanceOf(stake.depositContract) - stake.depositAmount;
        userGains = (gains * userSharePercentPPM) / PPM;
        maxWithdrawl = stake.depositAmount + userGains;
    }

    function setATokens(address asset, address aToken) external onlyOwner {
        aTokens[asset] = aToken;
    }

    /// @notice Withdraws admin stakes
    /// @param adminAddress The admin address to withdraw stakes for that
    /// @param asset The asset address to withdraw
    /// @param withdrawAmount The amount to withdraw
    function adminWithDraw(
        address adminAddress,
        IERC20 asset,
        uint256 withdrawAmount
    ) external nonReentrant onlyAdmin returns (uint256 withDraw) {
        Info memory stake = userStakes[adminAddress][asset];
        stake.aToken.approve(address(pool), withdrawAmount);
        withDraw = pool.withdraw(address(asset), withdrawAmount, admin);

        emit AdminWithdraw(adminAddress, asset, withDraw);
    }

    /// @notice Changes user share percentage
    /// @param newUserSharePercent The new user share percentage in PPM
    function changeUserSharePercent(uint256 newUserSharePercent) external onlyOwner {
        uint256 oldUserSharePercent = userSharePercentPPM;

        if (newUserSharePercent == oldUserSharePercent) revert();

        emit UserSharePercentChanged(oldUserSharePercent, newUserSharePercent);
        userSharePercentPPM = newUserSharePercent;
    }

    /// @notice Proposes new admin only callable by admin
    /// @param newAdmin The new admin address
    function proposeAdmin(address newAdmin) external onlyAdmin {
        if (newAdmin == address(0)) {
            revert ZeroAddress();
        }

        if (newAdmin == admin) {
            revert IdenticalValue();
        }

        emit AdminProposed(admin, newAdmin);

        proposedAdmin = newAdmin;
    }

    /// @notice Proposed admin can become new admin by calling the function
    function acceptAdmin() external {
        if (msg.sender != proposedAdmin) {
            revert Unauthorized();
        }

        admin = proposedAdmin;
        emit AdminAccepted(admin);
        proposedAdmin = address(0);
    }

    /// @dev Validates that admin and caller are same addresses
    function _checkAdmin() private view {
        if (msg.sender != admin) {
            revert OnlyAdmin();
        }
    }
}
