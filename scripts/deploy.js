const hre = require("hardhat");
const { run } = require("hardhat");
async function verify(address, constructorArguments) {
  console.log(
    `verify  ${address} with arguments ${constructorArguments.join(",")}`
  );
  await run("verify:verify", {
    address,
    constructorArguments,
  });
}

async function main() {
  const pool = "0x87870Bca3F3fD6335C3F4ce8392D69350B4fA4E2";
  const admin = "0x5d63cE81FAbaCf586A8fd4039Db08B59BE909D5b";
  const owner = "0x5d63cE81FAbaCf586A8fd4039Db08B59BE909D5b";
  const adminPercentPPM = "40000";

  const AaveAdapter = await hre.ethers.deployContract("AaveAdapter", [
    pool,
    admin,
    owner,
    adminPercentPPM,
  ]);

  console.log("Deploying AaveAdapter...");
  await AaveAdapter.waitForDeployment();
  console.log("AaveAdapter deployed to:", AaveAdapter.target);

  await new Promise((resolve) => setTimeout(resolve, 20000));
  verify(AaveAdapter.target, [pool, admin, owner, adminPercentPPM]);
}
main();

// usdt 0xFd086bC7CD5C481DCC9C85ebE478A1C0b69FCbb9
// arbUsdt 0x6ab707Aca953eDAeFBc4fD23bA73294241490620

// wbtc 0x2f2a2543B76A4166549F7aaB2e75Bef0aefC5B0f
// arbWbtc 0x078f358208685046a11C85e8ad32895DED33A249

// usdc  0xaf88d065e77c8cC2239327C5EDb3A432268e5831
// arbUSDC 0x724dc807b04555b71ed48a6896b6F41593b8C637
