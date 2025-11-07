require("dotenv").config();
require("@nomicfoundation/hardhat-toolbox");
// require("@nomicfoundation/hardhat-foundry");

module.exports = {
  solidity: {
    compilers: [
      {
        version: "0.8.27",
        settings: {
          viaIR: true,
          optimizer: {
            enabled: true,
            runs: 1000000,
          },
          evmVersion: "cancun",
        },
      },
    ],
  },
  networks: {
    mainnet: {
      url: process.env.URL_MAIN,
      accounts: [process.env.PRIVATE_KEY_MAIN],
    },
    sepolia: {
      url: process.env.URL_SEPOLIA,
      accounts: [process.env.PRIVATE_KEY_SEPOLIA],
    },
  },
  etherscan: {
    apiKey: process.env.API_KEY,
  },
};
