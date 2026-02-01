import { expect } from "chai";
import { ethers } from "hardhat";
import { SignalVault, MockZKVerify } from "../typechain-types";
import { time } from "@nomicfoundation/hardhat-toolbox/network-helpers";

describe("SignalVault", function () {
  let signalVault: SignalVault;
  let mockZKVerify: MockZKVerify;
  let owner: any;
  let provider: any;
  let subscriber: any;

  // Constants
  const MIN_LOCK_PERIOD = 3600; // 1 hour
  const MOCK_PROOF = ethers.toUtf8Bytes("mock_proof");
  const MOCK_INPUTS = ethers.toUtf8Bytes("mock_inputs");
  const SIGNAL = ethers.id("BUY BTC");
  const SALT = ethers.id("random_salt");

  beforeEach(async function () {
    [owner, provider, subscriber] = await ethers.getSigners();

    const MockZKVerify = await ethers.getContractFactory("MockZKVerify");
    mockZKVerify = await MockZKVerify.deploy();

    const SignalVault = await ethers.getContractFactory("SignalVault");
    signalVault = await SignalVault.deploy(await mockZKVerify.getAddress());
  });

  describe("Commitment Creation", function () {
    it("Should create a commitment", async function () {
      const timestamp = await time.latest();
      const settlementTime = timestamp + MIN_LOCK_PERIOD + 60;
      
      const commitmentHash = ethers.solidityPackedKeccak256(
        ["bytes32", "bytes32"],
        [SIGNAL, SALT]
      );

      await expect(signalVault.connect(provider).createCommitment(
        commitmentHash,
        settlementTime,
        MOCK_PROOF,
        MOCK_INPUTS
      )).to.emit(signalVault, "CommitmentCreated");
    });

    it("Should reject invalid ZK proof", async function () {
      await mockZKVerify.setShouldVerify(false);
      
      const timestamp = await time.latest();
      const settlementTime = timestamp + MIN_LOCK_PERIOD + 60;
      const commitmentHash = ethers.id("hash");

      await expect(signalVault.connect(provider).createCommitment(
        commitmentHash,
        settlementTime,
        MOCK_PROOF,
        MOCK_INPUTS
      )).to.be.revertedWith("Invalid ZK proof");
    });
  });

  describe("Commitment Reveal", function () {
    let commitmentId: string;
    let settlementTime: number;

    beforeEach(async function () {
      const timestamp = await time.latest();
      settlementTime = timestamp + MIN_LOCK_PERIOD + 60; 
      
      const commitmentHash = ethers.solidityPackedKeccak256(
        ["bytes32", "bytes32"],
        [SIGNAL, SALT]
      );

      const tx = await signalVault.connect(provider).createCommitment(
        commitmentHash,
        settlementTime,
        MOCK_PROOF,
        MOCK_INPUTS
      );
      
      const receipt = await tx.wait();
      // Parse event to get ID
      const event = (receipt?.logs[0] as any);
      // The event is the first log (index 0). 
      // ethers v6 parsing might differ slightly, but let's try assuming standard log structure if we knew the interface better.
      // Easiest is to manually compute the expected ID or use `getCommitmentId` helper if we had one.
      // Recomputing ID manually:
      const block = await ethers.provider.getBlock(receipt!.blockNumber);
      commitmentId = ethers.solidityPackedKeccak256(
        ["bytes32", "address", "uint256"],
        [commitmentHash, provider.address, block!.timestamp]
      );
    });

    it("Should not allow early reveal", async function () {
        await expect(signalVault.connect(provider).revealCommitment(
            commitmentId, 
            SIGNAL, 
            SALT
        )).to.be.revertedWith("Too early");
    });

    it("Should reveal after valid time", async function () {
        await time.increaseTo(settlementTime + 1);

        await expect(signalVault.connect(provider).revealCommitment(
            commitmentId,
            SIGNAL,
            SALT
        )).to.emit(signalVault, "CommitmentRevealed");
    });

    it("Should fail with wrong salt", async function () {
        await time.increaseTo(settlementTime + 1);
        const WRONG_SALT = ethers.id("wrong");

        await expect(signalVault.connect(provider).revealCommitment(
            commitmentId,
            SIGNAL,
            WRONG_SALT
        )).to.be.revertedWith("Invalid reveal");
    });
  });
});
