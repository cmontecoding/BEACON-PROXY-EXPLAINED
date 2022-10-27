// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

contract VestingBase {
    address private immutable KWENTA;

    struct TokenPackage {
        address beneficiary;
        uint256 startDate;
        uint256 vestingAmount;
    }

    constructor(address _kwenta) {
        KWENTA = _kwenta;
    }
}
