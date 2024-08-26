// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.19;

import {Script} from "../lib/forge-std/src/Script.sol";
import {VestingBase3} from "../src/VestingBase3.sol";
import {VestingFactoryBeacon} from "../src/VestingFactoryBeacon.sol";

/**
 *
 * MAINNET DEPLOYMENT: Optimism
 *
 */
contract MainnetDeploy is Script {
    // contract(s) being deployed
    VestingBase3 base;
    VestingFactoryBeacon factory;

    // constructor arguments
    address constant KWENTA = 0x920Cf626a271321C151D027030D5d08aF699456b;
    address constant STAKING_REWARDS_V2_PROXY =
        0x61294940CE7cD1BDA10e349adC5B538B722CeB88;
    address constant REWARD_ESCROW_V2_PROXY =
        0xb2a20fCdc506a685122847b21E34536359E94C56;
    address constant USDC = 0x0b2C639c533813f4Aa9D7837CAf62653d097Ff85;

    /// @dev TREASURY address on Optimism
    address constant ADMIN_DAO = 0xF510a2Ff7e9DD7e18629137adA4eb56B9c13E885;

    function run() public {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        vm.startBroadcast(deployerPrivateKey);

        // deploy contract(s)

        base = new VestingBase3({
            _stakingRewards: STAKING_REWARDS_V2_PROXY,
            _rewardEscrow: REWARD_ESCROW_V2_PROXY,
            _kwenta: KWENTA,
            _usdc: USDC
        });

        factory = new VestingFactoryBeacon({
            _kwenta: KWENTA,
            _adminDAO: ADMIN_DAO,
            _stakingRewards: STAKING_REWARDS_V2_PROXY,
            _rewardEscrow: REWARD_ESCROW_V2_PROXY,
            _implementation: address(base)
        });

        vm.stopBroadcast();
    }
}

/**
 * TO DEPLOY:
 *
 * To load the variables in the .env file
 * > source .env
 *
 * To deploy and verify our contract
 * > forge script script/MainnetDeploy.s.sol:MainnetDeploy --rpc-url $OPTIMISM_RPC_URL --broadcast -vvvv
 */
