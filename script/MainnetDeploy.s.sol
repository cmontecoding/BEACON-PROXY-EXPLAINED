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
    address constant STAKING_REWARDS_V2_PROXY = address(0);
    address constant REWARD_ESCROW_V2_PROXY = address(0);

    /// @dev TREASURY address on Optimism
    address constant ADMIN_DAO = 0xF510a2Ff7e9DD7e18629137adA4eb56B9c13E885;

    function run() public {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        vm.startBroadcast(deployerPrivateKey);

        // deploy contract(s)

        base = new VestingBase3({
            _stakingRewards: STAKING_REWARDS_V2_PROXY,
            _rewardEscrow: REWARD_ESCROW_V2_PROXY,
            _kwenta: KWENTA
        });

        /// @dev factory owner is set by msg.sender
        factory = new VestingFactoryBeacon({
            _kwenta: KWENTA,
            _stakingRewards: STAKING_REWARDS_V2_PROXY,
            _rewardEscrow: REWARD_ESCROW_V2_PROXY,
            _implementation: address(base)
        });

        //todo: transfer ownership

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
