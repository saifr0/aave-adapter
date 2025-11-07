// // SPDX-License-Identifier:  MIT
// pragma solidity 0.8.27;

// import { ERC20Upgradeable } from "@openzeppelin/contracts-upgradeable/token/ERC20/ERC20Upgradeable.sol";
// import { Initializable } from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
// import { OwnableUpgradeable } from "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";

// contract Voltera is Initializable, ERC20Upgradeable, OwnableUpgradeable {
//     /// @notice The address of the adapter contract
//     address public adapter;

//     /// @notice The latest price of the voltera
//     uint256 public latestPrice;

//     /// @dev Thrown when adapter address is updated
//     event AdapterAddressUpdated(address newAdapterAdress);

//     /// @dev Thrown when price of voltera is updated
//     event LatestPriceUpdated(uint256 newPrice);

//     /// @notice Thrown when caller is not adapter
//     error OnlyAdapter();

//     /// @notice Thrown when value to transfer is zero
//     error ZeroValue();

//     /// @notice Thrown when updating an address with zero address
//     error ZeroAddress();

//     /// @custom:oz-upgrades-unsafe-allow constructor
//     constructor() {
//         _disableInitializers();
//     }

//     function initialize(address initialOwner, uint256 initPrice) public initializer {
//         __ERC20_init("Voltera", "Voltera");
//         __Ownable_init(initialOwner);

//         if (initPrice == 0) {
//             revert ZeroValue();
//         }

//         latestPrice = initPrice;
//     }

//     /// @notice Mints  `amount` amount of tokens to `to` only callable by adapter contract
//     /// @param to The tokens will be minted to `to`
//     /// @param amount The amount of tokens that will be minted
//     function mint(address to, uint256 amount) external {
//         if (msg.sender != address(adapter)) {
//             revert OnlyAdapter();
//         }

//         _mint(to, amount);
//     }

//     /// @notice Updates price of the voltera token
//     /// @param newPrice The new price of the voltera token
//     function updateLatestPrice(uint256 newPrice) external onlyOwner {
//         if (newPrice == 0) {
//             revert ZeroValue();
//         }

//         emit LatestPriceUpdated({ newPrice: newPrice });
//         latestPrice = newPrice;
//     }

//     /// @notice Mints  `amount` amount of tokens to `to` only callable by adapter contract
//     /// @param newAdapterAdress The tokens will be minted to `to`
//     function updateAdapter(address newAdapterAdress) external onlyOwner {
//         if (newAdapterAdress == address(0)) {
//             revert ZeroAddress();
//         }

//         emit AdapterAddressUpdated({ newAdapterAdress: newAdapterAdress });
//         adapter = newAdapterAdress;
//     }
// }
