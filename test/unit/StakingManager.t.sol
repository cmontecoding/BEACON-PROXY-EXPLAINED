// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.19;

import {BeaconProxy} from "../../lib/openzeppelin-contracts/contracts/proxy/beacon/BeaconProxy.sol";
import {IStakingRewardsV2} from "../../lib/token/contracts/interfaces/IStakingRewardsV2.sol";
import {Test} from "../../lib/forge-std/src/Test.sol";
import {VestingBase3} from "../../src/VestingBase3.sol";
import {VestingFactoryBeacon} from "../../src/VestingFactoryBeacon.sol";
import {Initializable} from "../../lib/openzeppelin-contracts/contracts/proxy/utils/Initializable.sol";
import {UnitTestUtils} from "test/utils/UnitTestUtils.sol";
import {StakingManager} from "src/StakingManager.sol";
import {console} from "../../lib/forge-std/src/console.sol";

contract StakingManagerTest is UnitTestUtils {
    StakingManager internal stakingManager;

    /*//////////////////////////////////////////////////////////////
                            SETUP
    //////////////////////////////////////////////////////////////*/

    function setUp() public override {
        goForward(4 weeks);

        super.setUp();
        adminDAO = createUser();

        deployVestingProxy({
            vestingAmount: TEST_AMOUNT,
            duration: 52 weeks,
            beneficiary: user1,
            startDate: block.timestamp
        });

        deployVestingProxy({
            vestingAmount: TEST_AMOUNT,
            duration: 52 weeks,
            beneficiary: user1,
            startDate: block.timestamp
        });

        deployVestingProxy({
            vestingAmount: TEST_AMOUNT,
            duration: 52 weeks,
            beneficiary: user1,
            startDate: block.timestamp
        });

        stakingManager = new StakingManager(
            address(stakingRewardsV2),
            address(user1)
        );
    }

    /*//////////////////////////////////////////////////////////////
                                 TESTS
    //////////////////////////////////////////////////////////////*/

    function test_stakingRewardsV2_set() public {
        assertEq(
            address(stakingRewardsV2),
            address(stakingManager.stakingRewardsV2())
        );
    }

    function test_rewardEscrowV2_set() public {
        assertEq(
            address(stakingRewardsV2.rewardEscrow()),
            address(stakingManager.rewardEscrowV2())
        );
    }

    function test_owner_set() public {
        assertEq(user1, stakingManager.owner());
    }

    function test_add_operator_only_owner() public {
        vm.expectRevert("Ownable: caller is not the owner");
        stakingManager.addOperator(user2);
    }

    function test_add_operator() public {
        vm.prank(user1);
        stakingManager.addOperator(user2);

        assertTrue(stakingManager.operators(user2));
    }

    function test_remove_operator_only_owner() public {
        vm.expectRevert("Ownable: caller is not the owner");
        stakingManager.removeOperator(user2);
    }

    function test_remove_operator() public {
        vm.prank(user1);
        stakingManager.addOperator(user2);
        vm.prank(user1);
        stakingManager.removeOperator(user2);

        assertFalse(stakingManager.operators(user2));
    }
}
