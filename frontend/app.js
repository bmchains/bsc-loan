const state = {
  provider: null,
  signer: null,
  contract: null
};

const abi = [
  "function setAsset(address asset, bool allowed) external",
  "function setRouter(address router, bool allowed) external",
  "function requestFlashLoan(address asset, uint256 amount, address router, bytes routerCalldata, address profitToken, uint256 minProfit) external",
  "function owner() external view returns (address)"
];

const logNode = document.getElementById("activityLog");
const walletAddressNode = document.getElementById("walletAddress");
const networkNameNode = document.getElementById("networkName");
const activeContractNode = document.getElementById("activeContract");

function log(message) {
  const timestamp = new Date().toLocaleTimeString();
  logNode.textContent = `[${timestamp}] ${message}\n${logNode.textContent}`;
}

async function connectWallet() {
  if (!window.ethereum) {
    throw new Error("MetaMask or another EIP-1193 wallet is required.");
  }

  state.provider = new ethers.BrowserProvider(window.ethereum);
  await state.provider.send("eth_requestAccounts", []);
  state.signer = await state.provider.getSigner();

  const address = await state.signer.getAddress();
  const network = await state.provider.getNetwork();

  walletAddressNode.textContent = address;
  networkNameNode.textContent = `${network.name} (${network.chainId})`;
  log(`Connected wallet ${address}`);
}

async function loadContract() {
  if (!state.signer) {
    throw new Error("Connect wallet first.");
  }

  const contractAddress = document.getElementById("contractAddress").value.trim();
  if (!ethers.isAddress(contractAddress)) {
    throw new Error("Enter a valid contract address.");
  }

  state.contract = new ethers.Contract(contractAddress, abi, state.signer);
  activeContractNode.textContent = contractAddress;

  const owner = await state.contract.owner();
  log(`Loaded contract ${contractAddress}. Owner: ${owner}`);
}

function requireContract() {
  if (!state.contract) {
    throw new Error("Load the contract first.");
  }
}

async function allowAsset() {
  requireContract();
  const asset = document.getElementById("allowedAsset").value.trim();
  if (!ethers.isAddress(asset)) {
    throw new Error("Enter a valid asset address.");
  }

  const tx = await state.contract.setAsset(asset, true);
  log(`Submitted allow-asset tx: ${tx.hash}`);
  await tx.wait();
  log(`Asset allowed: ${asset}`);
}

async function allowRouter() {
  requireContract();
  const router = document.getElementById("allowedRouter").value.trim();
  if (!ethers.isAddress(router)) {
    throw new Error("Enter a valid router address.");
  }

  const tx = await state.contract.setRouter(router, true);
  log(`Submitted allow-router tx: ${tx.hash}`);
  await tx.wait();
  log(`Router allowed: ${router}`);
}

async function requestFlashLoan() {
  requireContract();

  const asset = document.getElementById("asset").value.trim();
  const router = document.getElementById("router").value.trim();
  const profitToken = document.getElementById("profitToken").value.trim();
  const amount = document.getElementById("amount").value.trim();
  const decimals = Number(document.getElementById("decimals").value);
  const minProfit = document.getElementById("minProfit").value.trim() || "0";
  const routerCalldata = document.getElementById("routerCalldata").value.trim();

  if (!ethers.isAddress(asset) || !ethers.isAddress(router) || !ethers.isAddress(profitToken)) {
    throw new Error("Asset, router, and profit token must be valid addresses.");
  }

  if (!routerCalldata.startsWith("0x")) {
    throw new Error("Router calldata must be a hex string starting with 0x.");
  }

  const parsedAmount = ethers.parseUnits(amount, decimals);
  const parsedMinProfit = ethers.parseUnits(minProfit, decimals);

  const tx = await state.contract.requestFlashLoan(
    asset,
    parsedAmount,
    router,
    routerCalldata,
    profitToken,
    parsedMinProfit
  );

  log(`Submitted flash-loan request tx: ${tx.hash}`);
  await tx.wait();
  log("Flash-loan request confirmed.");
}

async function withHandler(fn) {
  try {
    await fn();
  } catch (error) {
    log(error?.shortMessage || error?.message || String(error));
  }
}

document.getElementById("connectButton").addEventListener("click", () => withHandler(connectWallet));
document.getElementById("loadContractButton").addEventListener("click", () => withHandler(loadContract));
document.getElementById("allowAssetButton").addEventListener("click", () => withHandler(allowAsset));
document.getElementById("allowRouterButton").addEventListener("click", () => withHandler(allowRouter));
document
  .getElementById("requestFlashLoanButton")
  .addEventListener("click", () => withHandler(requestFlashLoan));
