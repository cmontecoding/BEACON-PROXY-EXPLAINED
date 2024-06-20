// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

interface IDelegation {
    function setDelegate(bytes32 _id, address _delegate) external;
    function clearDelegate(bytes32 _id) external;
}
