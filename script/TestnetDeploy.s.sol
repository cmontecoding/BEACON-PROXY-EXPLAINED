// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

import "forge-std/Script.sol";
import "../src/VestingFactory.sol";

/************************** 
TESTNET DEPLOYMENT: Optimism Goerli
**************************/

contract TestnetDeploy is Script {
    // contract(s) being deployed
    VestingFactory factory;

    // constructor arguments
    address constant KWENTA = 0xDA0C33402Fc1e10d18c532F0Ed9c1A6c5C9e386C;
    address constant STAKING_REWARDS = 0x1653A3A3c4cceE0538685F1600a30dF5E3EE830A; 
    address constant REWARD_ESCROW = 0xaFD87d1a62260bD5714C55a1BB4057bDc8dFA413;

    /// @dev TREASURY address on Optimism Goerli
    address constant ADMIN_DAO = 0xC2ecD777d06FFDF8B3179286BEabF52B67E9d991;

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
 * > forge script script/TestnetDeploy.s.sol:TestnetDeploy --rpc-url $OPTIMISM_GOERLI_RPC_URL --broadcast -vvvv
 */
