// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

import "forge-std/Script.sol";
import "../src/VestingFactory.sol";

/************************** 
MAINNET DEPLOYMENT: Optimism
**************************/

contract MainnetDeploy is Script {
    // contract(s) being deployed
    VestingFactory factory;

    // constructor arguments
    address constant KWENTA = 0x920Cf626a271321C151D027030D5d08aF699456b;
    address constant STAKING_REWARDS = 0x6e56A5D49F775BA08041e28030bc7826b13489e0;
    address constant REWARD_ESCROW = 0x1066A8eB3d90Af0Ad3F89839b974658577e75BE2;

    /// @dev TREASURY address on Optimism
    address constant ADMIN_DAO = 0xF510a2Ff7e9DD7e18629137adA4eb56B9c13E885;

    function run() public {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        vm.startBroadcast(deployerPrivateKey);

        // deploy contract(s)

        /// @dev _adminDAO is set as factory owner in constructor
        factory = new VestingFactory({
            _kwenta: KWENTA,
            _adminDAO: ADMIN_DAO,
            _stakingRewards: STAKING_REWARDS,
            _rewardEscrow: REWARD_ESCROW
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
