// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface IZKVerify {
    /**
     * @notice Verifies a ZK proof
     * @param _proof The proof bytes (format depends on verifier)
     * @param _publicInputs The public inputs for the proof
     * @return success True if verification succeeds
     */
    function verifyProof(
        bytes calldata _proof,
        bytes calldata _publicInputs
    ) external view returns (bool success);

    /**
     * @notice Verifies a batch of ZK proofs
     * @param _proofs Array of proof bytes
     * @param _publicInputs Array of public inputs
     * @return success True if all verifications succeed
     */
    function verifyBatchProof(
        bytes[] calldata _proofs,
        bytes[] calldata _publicInputs
    ) external view returns (bool success);
}
