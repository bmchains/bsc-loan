require("dotenv").config();

async function main() {
  const hre = require("hardhat");
  const { ethers } = hre;

  const contractAddress = process.env.FLASH_LOAN_CONTRACT;
  const router = process.env.DEFAULT_ROUTER;
  const asset = process.env.DEFAULT_ASSET;
  const operator = process.env.DEFAULT_OPERATOR;

  if (!contractAddress) {
    throw new Error("FLASH_LOAN_CONTRACT is required in .env");
  }

  const abi = [
    "function setRouter(address router, bool allowed) external",
    "function setAsset(address asset, bool allowed) external",
    "function setOperator(address operator, bool allowed) external"
  ];

  const [signer] = await ethers.getSigners();
  const contract = new ethers.Contract(contractAddress, abi, signer);

  if (router) {
    const tx = await contract.setRouter(router, true);
    await tx.wait();
    console.log("Allowed router:", router);
  }

  if (asset) {
    const tx = await contract.setAsset(asset, true);
    await tx.wait();
    console.log("Allowed asset:", asset);
  }

  if (operator) {
    const tx = await contract.setOperator(operator, true);
    await tx.wait();
    console.log("Allowed operator:", operator);
  }
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
