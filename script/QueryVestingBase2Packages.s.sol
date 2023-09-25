// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.19;

import {Script, console} from "../lib/forge-std/src/Script.sol";
import {VestingBase2} from "../src/VestingBase2.sol";
import {VestingBase3} from "../src/VestingBase3.sol";
import {VestingFactoryBeacon} from "../src/VestingFactoryBeacon.sol";

/**
 * TO RUN:
 *
 * To load the variables in the .env file
 * > source .env
 *
 * To query vesting packages, update the packages array and run:
 * > forge script script/QueryVestingBase2Packages.s.sol:QueryVestingBase2Packages --rpc-url $OPTIMISM_RPC_URL -vv
 */
contract QueryVestingBase2Packages is Script {
    address[] public packages;

    function run() public {
        /// @dev input actual packages addresses to query here
        packages = [0x0000000000000000000000000000000000000000];

        console.log(
            unicode"************************** 🕵️‍♂️  STARTING QUERIES... 🕵️‍♂️ **************************"
        );

        for (uint256 i; i < packages.length; i++) {
            console.log("\n");
            console.log(
                unicode"💰 ---------------------------- 🔎 PACKAGE %s 🔍 ---------------------------- 💰",
                i
            );

            VestingBase2 package = VestingBase2(packages[i]);
            console.log(
                "package address:                   ",
                address(package)
            );

            address beneficiary = package.beneficiary();
            uint256 vestingAmount = package.vestingAmount();
            uint256 cliffsPassed = package.getNumberOfCliffDatesPassed();
            uint256 amountPerCliff = package.cliffAmount();
            uint256 vestableAmount = cliffsPassed * amountPerCliff;
            uint256 amountClawbackable = vestingAmount - vestableAmount;
            uint256 startDate = package.startDate();

            console.log("beneficiary:                       ", beneficiary);
            console.log("start date:                        ", startDate);
            console.log(
                "last vesting cliff date:           ",
                package.getLastVestingCliffDate()
            );
            console.log("full vesting amount (18 decimals): ", vestingAmount);
            console.log(
                "full vesting amount (no decimals): ",
                vestingAmount / 1 ether
            );
            console.log("cliffs passed:                     ", cliffsPassed);
            console.log("vested             (18 decimals):  ", vestableAmount);
            console.log(
                "vested             (no decimals):  ",
                vestableAmount / 1 ether
            );
            console.log(
                "can be clawed back (18 decimals):  ",
                amountClawbackable
            );
            console.log(
                "can be clawed back (no decimals):  ",
                amountClawbackable / 1 ether
            );

            uint256 newStartDate = startDate + (cliffsPassed * 180 days);
            uint256 newDuration = (8 - cliffsPassed) * 180 days;

            console.log(
                unicode"-------------------------- 🔍 NEW PACKAGE %s ARGS 🔎 --------------------------",
                i
            );
            console.log("beneficiary:                       ", beneficiary);
            console.log("startDate:                         ", newStartDate);
            console.log(
                "vestingAmount:                     ",
                amountClawbackable
            );
            console.log("duration:                          ", newDuration);
        }

        console.log("\n");
        console.log(
            unicode"**************************** ✅ QUERIES COMPLETE ✅ ****************************"
        );
    }
}
