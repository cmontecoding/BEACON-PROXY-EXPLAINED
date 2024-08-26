
/// @dev commented out for now because Optimism Goerli is deprecated

// // SPDX-License-Identifier: UNLICENSED
// pragma solidity ^0.8.19;

// import {Script} from "../lib/forge-std/src/Script.sol";
// import {VestingBase3} from "../src/VestingBase3.sol";
// import {VestingFactoryBeacon} from "../src/VestingFactoryBeacon.sol";

// /**
//  *
//  * TESTNET DEPLOYMENT: Optimism Goerli
//  *
//  */
// contract TestnetDeploy is Script {
//     // contract(s) being deployed
//     VestingBase3 base;
//     VestingFactoryBeacon factory;

//     // constructor arguments
//     address constant KWENTA = 0xDA0C33402Fc1e10d18c532F0Ed9c1A6c5C9e386C;
//     address constant STAKING_REWARDS_V2_PROXY =
//         0x3e5371D909Bf1996c95e9D179b0Bc91C26fb1279;
//     address constant REWARD_ESCROW_V2_PROXY =
//         0xf211F298C6985fF4cF6f9488e065292B818163F8;

//     /// @dev TREASURY address on Optimism Goerli
//     address constant ADMIN_DAO = 0xC2ecD777d06FFDF8B3179286BEabF52B67E9d991;

//     function run() public {
//         uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
//         vm.startBroadcast(deployerPrivateKey);

//         // deploy contract(s)

//         base = new VestingBase3({
//             _stakingRewards: STAKING_REWARDS_V2_PROXY,
//             _rewardEscrow: REWARD_ESCROW_V2_PROXY,
//             _kwenta: KWENTA,
//             _usdc: USDC
//         });

//         factory = new VestingFactoryBeacon({
//             _kwenta: KWENTA,
//             _adminDAO: ADMIN_DAO,
//             _stakingRewards: STAKING_REWARDS_V2_PROXY,
//             _rewardEscrow: REWARD_ESCROW_V2_PROXY,
//             _implementation: address(base)
//         });

//         vm.stopBroadcast();
//     }
// }

// /**
//  * TO DEPLOY:
//  *
//  * To load the variables in the .env file
//  * > source .env
//  *
//  * To deploy and verify our contract
//  * > forge script script/TestnetDeploy.s.sol:TestnetDeploy --rpc-url $OPTIMISM_GOERLI_RPC_URL --broadcast -vvvv
//  */
