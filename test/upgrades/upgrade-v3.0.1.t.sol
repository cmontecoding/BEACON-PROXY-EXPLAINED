// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.18;

import {BeaconProxy} from "../../lib/openzeppelin-contracts/contracts/proxy/beacon/BeaconProxy.sol";
import {IRewardEscrowV2} from "../../lib/token/contracts/interfaces/IRewardEscrowV2.sol";
import {IStakingRewardsV2} from "../../lib/token/contracts/interfaces/IStakingRewardsV2.sol";
import {ISupplySchedule} from "../../lib/token/contracts/interfaces/ISupplySchedule.sol";
import {Kwenta} from "../../lib/token/contracts/Kwenta.sol";
import {RewardEscrowV2} from "../../lib/token/contracts/RewardEscrowV2.sol";
import {StakingRewardsV2} from "../../lib/token/contracts/StakingRewardsV2.sol";
import {Test, console} from "../../lib/forge-std/src/Test.sol";
import {VestingBase3} from "../../src/VestingBase3.sol";
import {VestingFactoryBeacon} from "../../src/VestingFactoryBeacon.sol";
import {UpgradeVestingPackagesOptimism} from "../../script/upgrades/v3.0.1/Upgrade.s.sol";
import "../utils/Constants.t.sol";

contract VestingV301UpgradeTest is Test {
    // contracts
    VestingFactoryBeacon internal factory;
    VestingBase3 internal vestingBase3Implementation;
    VestingBase3 internal vestingBaseV301Implementation;
    VestingBase3 internal vestingBase3;
    Kwenta internal kwenta;
    RewardEscrowV2 internal rewardEscrowV2;
    StakingRewardsV2 internal stakingRewardsV2;
    ISupplySchedule internal supplySchedule;
    address internal owner;

    // events we test for
    event PackageCreated(
        address indexed vestingBaseAddress,
        address indexed beneficiary
    );

    /*//////////////////////////////////////////////////////////////
                                 SETUP
    //////////////////////////////////////////////////////////////*/

    function setUp() public {
        vm.rollFork(OPTIMISM_BLOCK_NUMBER);
        // define main contracts
        supplySchedule = ISupplySchedule(OPTIMISM_SUPPLY_SCHEDULE);
        kwenta = Kwenta(OPTIMISM_KWENTA);
        rewardEscrowV2 = RewardEscrowV2(OPTIMISM_REWARD_ESCROW_V2);
        stakingRewardsV2 = StakingRewardsV2(OPTIMISM_STAKING_REWARDS_V2);
        factory = VestingFactoryBeacon(OPTIMISM_VESTING_FACTORY_BEACON);
        vestingBase3Implementation = VestingBase3(factory.implementation());
        owner = factory.owner();

        address[] memory packages = factory.getVestingProxyAddresses(OPTIMISM_V3_BENEFICIARY_ADDRESS);
        assertEq(packages.length, 1);
        vestingBase3 = VestingBase3(packages[0]);

        // deploy new implementation
        UpgradeVestingPackagesOptimism upgradeScript = new UpgradeVestingPackagesOptimism();
        vestingBaseV301Implementation = VestingBase3(upgradeScript.upgrade());
    }

    /*//////////////////////////////////////////////////////////////
                                 TESTS
    //////////////////////////////////////////////////////////////*/

    /// @notice make sure the factory upgraded to the new implementation
    function testUpgradedImplementationAddress() public {
        // upgrade
        vm.prank(owner);
        factory.upgradeTo(address(vestingBaseV301Implementation));

        assertEq(
            factory.implementation(),
            address(vestingBaseV301Implementation)
        );
        assertTrue(
            address(vestingBaseV301Implementation) !=
                address(vestingBase3Implementation)
        );

        vm.expectRevert("Initializable: contract is already initialized");
        vestingBaseV301Implementation.initialize({
            _adminDAO: address(this),
            _beneficiary: address(this),
            _startDate: block.timestamp,
            _vestingAmount: 10 ether,
            _duration: 52 weeks
        });
    }

    /// @notice make sure the state did not change from the upgrade
    function testUpgrade() public {
        // record state prior to upgrade
        uint vestingAmount = vestingBase3.vestingAmount();
        uint startDate = vestingBase3.startDate();
        uint duration = vestingBase3.duration();
        address beneficiary = vestingBase3.beneficiary();
        uint amountClaimed = vestingBase3.amountClaimed();
        uint amountClawedBack = vestingBase3.amountClawedBack();

        // upgrade
        vm.prank(owner);
        factory.upgradeTo(address(vestingBaseV301Implementation));

        // check state did not change
        assertEq(vestingAmount, vestingBase3.vestingAmount());
        assertEq(startDate, vestingBase3.startDate());
        assertEq(duration, vestingBase3.duration());
        assertEq(beneficiary, vestingBase3.beneficiary());
        assertEq(amountClaimed, vestingBase3.amountClaimed());
        assertEq(amountClawedBack, vestingBase3.amountClawedBack());
    }
}
