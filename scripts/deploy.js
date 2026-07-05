require("dotenv").config();

async function main() {
  const hre = require("hardhat");
  const { ethers } = hre;

  const providerAddress = process.env.POOL_ADDRESSES_PROVIDER;
  if (!providerAddress) {
    throw new Error("POOL_ADDRESSES_PROVIDER is required in .env");
  }

  const [deployer] = await ethers.getSigners();
  const owner = process.env.OWNER_ADDRESS || deployer.address;

  console.log("Deploying with:", deployer.address);
  console.log("Owner:", owner);
  console.log("PoolAddressesProvider:", providerAddress);

  const factory = await ethers.getContractFactory("BscFlashLoanAutomation");
  const contract = await factory.deploy(providerAddress, owner);
  await contract.waitForDeployment();

  console.log("BscFlashLoanAutomation deployed to:", await contract.getAddress());
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
