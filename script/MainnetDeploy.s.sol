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
    address constant KWENTA = address(0); // @TODO
    address constant STAKING_REWARDS = address(0); // @TODO
    address constant REWARD_ESCROW = address(0); // @TODO

    /// @dev TREASURY address on Optimism Goerli
    address constant ADMIN_DAO = address(0); // @TODO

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
