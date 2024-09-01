// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity ^0.8.18;

import {Script} from "lib/forge-std/src/Script.sol";
import {VestingBase3} from "../../../src/VestingBase3.sol";
import "../../../test/utils/Constants.t.sol";

/// @title Script to upgrade the VestingBase3 implementation v3.0.0 -> v3.0.1
/// @author Tom Harper (tom@zkconsulting.xyz)

/// @dev steps to deploy on Optimism:
/// (1) load the variables in the .env file via `source .env`
/// (2) run `forge script script/upgrades/v3.0.1/Upgrade.s.sol:UpgradeVestingPackagesOptimism --rpc-url $OPTIMISM_RPC_URL --broadcast -vvvv`
/// (3) Vesting Beacon Factory owner (i.e. Kwenta pDAO) will need to call `upgradeTo` on the Factory with the address of the new VestingBase implementation
contract UpgradeVestingPackagesOptimism is Script {
    function run() public {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        vm.startBroadcast(deployerPrivateKey);

        upgrade();

        vm.stopBroadcast();
    }

    function upgrade() public returns (address implementation) {
        implementation = address(
            new VestingBase3({
                _stakingRewards: OPTIMISM_STAKING_REWARDS_V2,
                _rewardEscrow: OPTIMISM_REWARD_ESCROW_V2,
                _kwenta: OPTIMISM_KWENTA,
                _usdc: OPTIMISM_USDC_ADDRESS
            })
        );
    }
}
