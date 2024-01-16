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

    VestingBase3[] internal vestingContracts;
    address[] internal vestingContractAddresses;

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
        vestingContracts.push(vestingBase3);
        vestingContractAddresses.push(address(vestingBase3));

        deployVestingProxy({
            vestingAmount: TEST_AMOUNT,
            duration: 52 weeks,
            beneficiary: user1,
            startDate: block.timestamp
        });
        vestingContracts.push(vestingBase3);
        vestingContractAddresses.push(address(vestingBase3));

        deployVestingProxy({
            vestingAmount: TEST_AMOUNT,
            duration: 52 weeks,
            beneficiary: user1,
            startDate: block.timestamp
        });
        vestingContracts.push(vestingBase3);
        vestingContractAddresses.push(address(vestingBase3));

        stakingManager = new StakingManager(
            address(stakingRewardsV2),
            address(user1)
        );

        for (uint256 i = 0; i < vestingContracts.length; i++) {
            vm.prank(user1);
            vestingContracts[i].approveOperator(address(stakingManager), true);
            vm.prank(user1);
            vestingContracts[i].setApprovalForAll(
                address(stakingManager),
                true
            );
        }

        vm.prank(user1);
        stakingRewardsV2.approveOperator(address(stakingManager), true);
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

    function test_set_stakers_only_owner() public {
        vm.expectRevert("Ownable: caller is not the owner");
        stakingManager.setStakers(vestingContractAddresses);
    }

    function test_set_stakers() public {
        vm.prank(user1);
        stakingManager.setStakers(vestingContractAddresses);

        for (uint256 i = 0; i < vestingContractAddresses.length; i++) {
            assertEq(stakingManager.stakers(i), vestingContractAddresses[i]);
        }
    }

    function test_view_stakers() public {
        vm.prank(user1);
        stakingManager.setStakers(vestingContractAddresses);

        address[] memory stakers = stakingManager.viewStakers();

        for (uint256 i = 0; i < vestingContractAddresses.length; i++) {
            assertEq(stakers[i], vestingContractAddresses[i]);
        }
    }

    function test_add_staker_only_owner() public {
        vm.expectRevert("Ownable: caller is not the owner");
        stakingManager.addStaker(vestingContractAddresses[0]);
    }

    function test_add_staker() public {
        assertEq(stakingManager.numStakers(), 0);

        vm.prank(user1);
        stakingManager.addStaker(vestingContractAddresses[0]);

        assertEq(stakingManager.stakers(0), vestingContractAddresses[0]);
        assertEq(stakingManager.numStakers(), 1);
    }

    function test_remove_staker_only_owner() public {
        vm.expectRevert("Ownable: caller is not the owner");
        stakingManager.removeStaker(vestingContractAddresses[0]);
    }

    function test_remove_staker() public {
        vm.prank(user1);
        stakingManager.addStaker(vestingContractAddresses[0]);
        vm.prank(user1);
        stakingManager.removeStaker(vestingContractAddresses[0]);

        assertEq(stakingManager.numStakers(), 0);
    }

    function test_remove_middle_staker() public {
        vm.prank(user1);
        stakingManager.setStakers(vestingContractAddresses);

        vm.prank(user1);
        stakingManager.removeStaker(vestingContractAddresses[1]);

        assertEq(stakingManager.numStakers(), 2);
        assertEq(stakingManager.stakers(0), vestingContractAddresses[0]);
        assertEq(stakingManager.stakers(1), vestingContractAddresses[2]);
    }

    function test_multi_compound_only_operator() public {
        vm.expectRevert(StakingManager.Unauthorized.selector);
        stakingManager.multiCompound();
    }

    function test_multi_compound() public {
        warpAndMint(2 weeks);
        warpAndMint(2 weeks);

        vm.prank(user1);
        stakingManager.setStakers(vestingContractAddresses);

        uint256 before1 = stakingRewardsV2.escrowedBalanceOf(
            vestingContractAddresses[0]
        );
        uint256 before2 = stakingRewardsV2.escrowedBalanceOf(
            vestingContractAddresses[1]
        );
        uint256 before3 = stakingRewardsV2.escrowedBalanceOf(
            vestingContractAddresses[2]
        );

        vm.prank(user1);
        stakingManager.multiCompound();

        uint256 after1 = stakingRewardsV2.escrowedBalanceOf(
            vestingContractAddresses[0]
        );
        uint256 after2 = stakingRewardsV2.escrowedBalanceOf(
            vestingContractAddresses[1]
        );
        uint256 after3 = stakingRewardsV2.escrowedBalanceOf(
            vestingContractAddresses[2]
        );

        assertGt(after1, before1);
        assertGt(after2, before2);
        assertGt(after3, before3);
    }

    function test_multi_compound_with_operator() public {
        vm.prank(user1);
        stakingManager.addOperator(user3);

        warpAndMint(2 weeks);
        warpAndMint(2 weeks);

        vm.prank(user1);
        stakingManager.setStakers(vestingContractAddresses);

        uint256 before1 = stakingRewardsV2.escrowedBalanceOf(
            vestingContractAddresses[0]
        );
        uint256 before2 = stakingRewardsV2.escrowedBalanceOf(
            vestingContractAddresses[1]
        );
        uint256 before3 = stakingRewardsV2.escrowedBalanceOf(
            vestingContractAddresses[2]
        );

        vm.prank(user3);
        stakingManager.multiCompound();

        uint256 after1 = stakingRewardsV2.escrowedBalanceOf(
            vestingContractAddresses[0]
        );
        uint256 after2 = stakingRewardsV2.escrowedBalanceOf(
            vestingContractAddresses[1]
        );
        uint256 after3 = stakingRewardsV2.escrowedBalanceOf(
            vestingContractAddresses[2]
        );

        assertGt(after1, before1);
        assertGt(after2, before2);
        assertGt(after3, before3);
    }

    function test_multi_compound_to_only_operator() public {
        vm.expectRevert(StakingManager.Unauthorized.selector);
        stakingManager.multiCompoundTo(user1);
    }

    function test_multi_compound_to() public {
        warpAndMint(2 weeks);
        warpAndMint(2 weeks);

        vm.prank(user1);
        stakingManager.setStakers(vestingContractAddresses);

        uint256 user1Before = stakingRewardsV2.escrowedBalanceOf(user1);
        uint256 before1 = stakingRewardsV2.escrowedBalanceOf(
            vestingContractAddresses[0]
        );
        uint256 before2 = stakingRewardsV2.escrowedBalanceOf(
            vestingContractAddresses[1]
        );
        uint256 before3 = stakingRewardsV2.escrowedBalanceOf(
            vestingContractAddresses[2]
        );

        vm.prank(user1);
        stakingManager.multiCompoundTo(user1);

        uint256 user1After = stakingRewardsV2.escrowedBalanceOf(user1);
        uint256 after1 = stakingRewardsV2.escrowedBalanceOf(
            vestingContractAddresses[0]
        );
        uint256 after2 = stakingRewardsV2.escrowedBalanceOf(
            vestingContractAddresses[1]
        );
        uint256 after3 = stakingRewardsV2.escrowedBalanceOf(
            vestingContractAddresses[2]
        );

        assertEq(after1, before1);
        assertEq(after2, before2);
        assertEq(after3, before3);

        assertGt(user1After, user1Before);
        assertEq(rewardEscrowV2.balanceOf(user1), 3);
    }

    function test_multi_compound_to_with_operator() public {
        vm.prank(user1);
        stakingManager.addOperator(user3);

        warpAndMint(2 weeks);
        warpAndMint(2 weeks);

        vm.prank(user1);
        stakingManager.setStakers(vestingContractAddresses);

        uint256 user1Before = stakingRewardsV2.escrowedBalanceOf(user1);
        uint256 before1 = stakingRewardsV2.escrowedBalanceOf(
            vestingContractAddresses[0]
        );
        uint256 before2 = stakingRewardsV2.escrowedBalanceOf(
            vestingContractAddresses[1]
        );
        uint256 before3 = stakingRewardsV2.escrowedBalanceOf(
            vestingContractAddresses[2]
        );

        vm.prank(user3);
        stakingManager.multiCompoundTo(user1);

        uint256 user1After = stakingRewardsV2.escrowedBalanceOf(user1);
        uint256 after1 = stakingRewardsV2.escrowedBalanceOf(
            vestingContractAddresses[0]
        );
        uint256 after2 = stakingRewardsV2.escrowedBalanceOf(
            vestingContractAddresses[1]
        );
        uint256 after3 = stakingRewardsV2.escrowedBalanceOf(
            vestingContractAddresses[2]
        );

        assertEq(after1, before1);
        assertEq(after2, before2);
        assertEq(after3, before3);

        assertGt(user1After, user1Before);
        assertEq(rewardEscrowV2.balanceOf(user1), 3);
    }

    function test_multi_compound_to_with_eao() public {
        warpAndMint(2 weeks);
        warpAndMint(2 weeks);

        vm.prank(user1);
        stakingManager.setStakers(vestingContractAddresses);

        uint256 user1Before = stakingRewardsV2.escrowedBalanceOf(user1);
        uint256 before1 = stakingRewardsV2.escrowedBalanceOf(
            vestingContractAddresses[0]
        );
        uint256 before2 = stakingRewardsV2.escrowedBalanceOf(
            vestingContractAddresses[1]
        );
        uint256 before3 = stakingRewardsV2.escrowedBalanceOf(
            vestingContractAddresses[2]
        );

        vm.prank(user1);
        stakingManager.multiCompoundTo(user1);

        uint256 user1After = stakingRewardsV2.escrowedBalanceOf(user1);
        uint256 after1 = stakingRewardsV2.escrowedBalanceOf(
            vestingContractAddresses[0]
        );
        uint256 after2 = stakingRewardsV2.escrowedBalanceOf(
            vestingContractAddresses[1]
        );
        uint256 after3 = stakingRewardsV2.escrowedBalanceOf(
            vestingContractAddresses[2]
        );

        assertEq(after1, before1);
        assertEq(after2, before2);
        assertEq(after3, before3);

        assertGt(user1After, user1Before);
        assertEq(rewardEscrowV2.balanceOf(user1), 3);

        warpAndMint(2 weeks);
        warpAndMint(2 weeks);

        vm.prank(user1);
        stakingManager.addStaker(user1);

        vm.prank(user1);
        stakingManager.multiCompoundTo(user1);

        assertEq(rewardEscrowV2.balanceOf(user1), 7);
    }

    function test_multi_compound_with_eao() public {
        warpAndMint(2 weeks);
        warpAndMint(2 weeks);

        vm.prank(user1);
        stakingManager.setStakers(vestingContractAddresses);

        uint256 user1Before = stakingRewardsV2.escrowedBalanceOf(user1);
        uint256 before1 = stakingRewardsV2.escrowedBalanceOf(
            vestingContractAddresses[0]
        );
        uint256 before2 = stakingRewardsV2.escrowedBalanceOf(
            vestingContractAddresses[1]
        );
        uint256 before3 = stakingRewardsV2.escrowedBalanceOf(
            vestingContractAddresses[2]
        );

        vm.prank(user1);
        stakingManager.multiCompoundTo(user1);

        uint256 user1After = stakingRewardsV2.escrowedBalanceOf(user1);
        uint256 after1 = stakingRewardsV2.escrowedBalanceOf(
            vestingContractAddresses[0]
        );
        uint256 after2 = stakingRewardsV2.escrowedBalanceOf(
            vestingContractAddresses[1]
        );
        uint256 after3 = stakingRewardsV2.escrowedBalanceOf(
            vestingContractAddresses[2]
        );

        assertEq(after1, before1);
        assertEq(after2, before2);
        assertEq(after3, before3);

        assertGt(user1After, user1Before);
        assertEq(rewardEscrowV2.balanceOf(user1), 3);

        warpAndMint(2 weeks);
        warpAndMint(2 weeks);

        vm.prank(user1);
        stakingManager.addStaker(user1);

        vm.prank(user1);
        stakingManager.multiCompound();

        assertEq(rewardEscrowV2.balanceOf(user1), 4);
        assertGt(stakingRewardsV2.escrowedBalanceOf(user1), user1After);
        assertGt(
            stakingRewardsV2.escrowedBalanceOf(vestingContractAddresses[0]),
            after1
        );
        assertGt(
            stakingRewardsV2.escrowedBalanceOf(vestingContractAddresses[1]),
            after2
        );
        assertGt(
            stakingRewardsV2.escrowedBalanceOf(vestingContractAddresses[2]),
            after3
        );
    }
}
