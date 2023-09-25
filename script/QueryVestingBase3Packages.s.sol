// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.19;

import {Script, console} from "../lib/forge-std/src/Script.sol";
import {VestingBase3} from "../src/VestingBase3.sol";

/**
 * TO RUN:
 *
 * To load the variables in the .env file
 * > source .env
 *
 * To query vesting packages, update the packages array and run:
 * > forge script script/QueryVestingBase3Packages.s.sol:QueryVestingBase3Packages --rpc-url $OPTIMISM_RPC_URL -vv
 */
contract QueryVestingBase3Packages is Script {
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

            VestingBase3 package = VestingBase3(packages[i]);
            console.log(
                "package address:                   ",
                address(package)
            );

            address beneficiary = package.beneficiary();
            uint256 vestingAmount = package.vestingAmount();
            uint256 vestableAmount = package.getAmountReleased();
            uint256 amountClawbackable = package.getAmountUnreleased();
            uint256 startDate = package.startDate();
            uint256 duration = package.duration();
            // uint256 durationDays = duration / 60 / 60 / 24;
            // uint256 durationYears = durationDays / 365;

            console.log("beneficiary:                       ", beneficiary);
            console.log("start date:                        ", startDate);
            console.log("duration (seconds):                ", duration);
            // console.log("duration (days):                   ", durationDays);
            // console.log("duration (years):                  ", durationYears);
            // console.log("full vesting amount (18 decimals): ", vestingAmount);
            console.log(
                "full vesting amount (no decimals): ",
                vestingAmount / 1 ether
            );
            // console.log("vested             (18 decimals):  ", vestableAmount);
            console.log(
                "vested             (no decimals):  ",
                vestableAmount / 1 ether
            );
            // console.log(
            //     "can be clawed back (18 decimals):  ",
            //     amountClawbackable
            // );
            console.log(
                "can be clawed back (no decimals):  ",
                amountClawbackable / 1 ether
            );
        }

        console.log("\n");
        console.log(
            unicode"**************************** ✅ QUERIES COMPLETE ✅ ****************************"
        );
    }
}
