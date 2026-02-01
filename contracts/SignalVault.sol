// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/utils/cryptography/MerkleProof.sol";
import "@openzeppelin/contracts/access/AccessControl.sol";
import "./interfaces/IZKVerify.sol";

contract SignalVault is AccessControl {
    struct Commitment {
        bytes32 commitmentHash;
        address provider;
        uint256 timestamp;
        uint256 settlementTime;
        bool revealed;
        bool verified;
    }

    IZKVerify public zkVerify;
    mapping(bytes32 => Commitment) public commitments;
    mapping(address => bytes32[]) public providerCommitments;

    uint256 public constant MIN_LOCK_PERIOD = 1 hours;
    uint256 public constant MAX_LOCK_PERIOD = 30 days;

    event CommitmentCreated(
        bytes32 indexed commitmentId,
        address indexed provider,
        uint256 timestamp,
        uint256 settlementTime
    );

    event CommitmentRevealed(
        bytes32 indexed commitmentId,
        bytes32 signalHash,
        uint256 outcome
    );

    constructor(address _zkVerify) {
        zkVerify = IZKVerify(_zkVerify);
    }

    function createCommitment(
        bytes32 _commitmentHash,
        uint256 _settlementTime,
        bytes calldata _zkProof,
        bytes calldata _publicInputs
    ) external returns (bytes32 commitmentId) {
        require(_settlementTime > block.timestamp + MIN_LOCK_PERIOD, "Settlement too soon");
        require(_settlementTime < block.timestamp + MAX_LOCK_PERIOD, "Settlement too far");

        // Verify ZK proof that provider knows the signal
        bool proofValid = zkVerify.verifyProof(_zkProof, _publicInputs);
        require(proofValid, "Invalid ZK proof");

        commitmentId = keccak256(
            abi.encodePacked(_commitmentHash, msg.sender, block.timestamp)
        );

        commitments[commitmentId] = Commitment({
            commitmentHash: _commitmentHash,
            provider: msg.sender,
            timestamp: block.timestamp,
            settlementTime: _settlementTime,
            revealed: false,
            verified: false
        });

        providerCommitments[msg.sender].push(commitmentId);

        emit CommitmentCreated(
            commitmentId,
            msg.sender,
            block.timestamp,
            _settlementTime
        );
    }

    function revealCommitment(
        bytes32 _commitmentId,
        bytes32 _signal,
        bytes32 _salt
    ) external {
        Commitment storage commitment = commitments[_commitmentId];

        require(msg.sender == commitment.provider, "Not provider");
        require(block.timestamp >= commitment.settlementTime, "Too early");
        require(!commitment.revealed, "Already revealed");

        // Verify commitment matches
        bytes32 recomputedHash = keccak256(
            abi.encodePacked(_signal, _salt)
        );
        require(recomputedHash == commitment.commitmentHash, "Invalid reveal");

        commitment.revealed = true;
        commitment.verified = true;

        emit CommitmentRevealed(_commitmentId, _signal, uint256(_signal));
    }

    function batchCreateCommitments(
        bytes32[] calldata _commitmentHashes,
        uint256[] calldata _settlementTimes,
        bytes calldata _batchProof,
        bytes calldata _publicInputs
    ) external returns (bytes32[] memory commitmentIds) {
        require(_commitmentHashes.length == _settlementTimes.length, "Length mismatch");

        // Verify batch proof
        bool proofValid = zkVerify.verifyProof(_batchProof, _publicInputs);
        require(proofValid, "Invalid batch proof");

        commitmentIds = new bytes32[](_commitmentHashes.length);

        for (uint256 i = 0; i < _commitmentHashes.length; i++) {
            require(_settlementTimes[i] > block.timestamp + MIN_LOCK_PERIOD, "Settlement too soon");
            require(_settlementTimes[i] < block.timestamp + MAX_LOCK_PERIOD, "Settlement too far");

            commitmentIds[i] = keccak256(
                abi.encodePacked(_commitmentHashes[i], msg.sender, block.timestamp)
            );

            commitments[commitmentIds[i]] = Commitment({
                commitmentHash: _commitmentHashes[i],
                provider: msg.sender,
                timestamp: block.timestamp,
                settlementTime: _settlementTimes[i],
                revealed: false,
                verified: false
            });

            providerCommitments[msg.sender].push(commitmentIds[i]);

            emit CommitmentCreated(
                commitmentIds[i],
                msg.sender,
                block.timestamp,
                _settlementTimes[i]
            );
        }
    }
}
