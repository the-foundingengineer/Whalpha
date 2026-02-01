// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "../interfaces/IZKVerify.sol";

contract MockZKVerify is IZKVerify {
    bool public shouldVerify = true;

    function setShouldVerify(bool _shouldVerify) external {
        shouldVerify = _shouldVerify;
    }

    function verifyProof(
        bytes calldata /* _proof */,
        bytes calldata /* _publicInputs */
    ) external view override returns (bool success) {
        return shouldVerify;
    }

    function verifyBatchProof(
        bytes[] calldata /* _proofs */,
        bytes[] calldata /* _publicInputs */
    ) external view override returns (bool success) {
        return shouldVerify;
    }
}
