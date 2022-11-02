// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

import "forge-std/Test.sol";
import "../src/VestingBase.sol";
import "@solmate/tokens/ERC20.sol";
import "@solmate/auth/Owned.sol";

contract VestingBaseTest is Test {
    VestingBase public base;

    function setUp() public {
        // base = new VestingBase(
        //     address(0),
        //     address(0),
        //     address(0),
        //     address(0),
        //     address(0),
        //     0,
        //     0
        // );
    }

    function testOwnerSet() public {
        // assertEq(base.owner(), address(0));
    }
}
