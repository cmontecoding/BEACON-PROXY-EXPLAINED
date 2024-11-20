// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.18;

import {BeaconProxy} from
    "../../lib/openzeppelin-contracts/contracts/proxy/beacon/BeaconProxy.sol";
import {IRewardEscrowV2} from
    "../../lib/token/contracts/interfaces/IRewardEscrowV2.sol";
import {IStakingRewardsV2} from
    "../../lib/token/contracts/interfaces/IStakingRewardsV2.sol";
import {ISupplySchedule} from
    "../../lib/token/contracts/interfaces/ISupplySchedule.sol";
import {Kwenta} from "../../lib/token/contracts/Kwenta.sol";
import {RewardEscrowV2} from "../../lib/token/contracts/RewardEscrowV2.sol";
import {StakingRewardsV2} from "../../lib/token/contracts/StakingRewardsV2.sol";
import {StakingRewardsNotifier} from
    "../../lib/token/contracts/StakingRewardsNotifier.sol";
import {Test, console} from "../../lib/forge-std/src/Test.sol";
import {VestingBase3, ERC20} from "../../src/VestingBase3.sol";
import {VestingFactoryBeacon} from "../../src/VestingFactoryBeacon.sol";
import {UpgradeVestingPackagesOptimism} from
    "../../script/upgrades/v3.0.1/Upgrade.s.sol";
import {IDelegateRegistry} from "../../src/interfaces/IDelegateRegistry.sol";
import "../utils/Constants.t.sol";

contract VestingV306UpgradeTest is Test {
    // contracts
    VestingBase3 internal vestingBaseV306Implementation;
    VestingFactoryBeacon internal factory;
    VestingBase3 internal vestingBase3Implementation;
    VestingBase3 internal vestingBase3;
    Kwenta internal kwenta;
    RewardEscrowV2 internal rewardEscrowV2;
    StakingRewardsV2 internal stakingRewardsV2;
    ISupplySchedule internal supplySchedule;
    IDelegateRegistry internal delegateRegistry;
    StakingRewardsNotifier internal notifier;
    ERC20 internal usdc;

    // addresses
    address internal owner;
    address internal beneficiary;

    /*//////////////////////////////////////////////////////////////
                                 SETUP
    //////////////////////////////////////////////////////////////*/

    function setUp() public {
        vm.rollFork(OPTIMISM_V306_BLOCK_NUMBER);
        // define main contracts
        supplySchedule = ISupplySchedule(OPTIMISM_SUPPLY_SCHEDULE);
        kwenta = Kwenta(OPTIMISM_KWENTA);
        rewardEscrowV2 = RewardEscrowV2(OPTIMISM_REWARD_ESCROW_V2);
        stakingRewardsV2 = StakingRewardsV2(OPTIMISM_STAKING_REWARDS_V2);
        factory = VestingFactoryBeacon(OPTIMISM_VESTING_FACTORY_BEACON);
        vestingBase3Implementation = VestingBase3(factory.implementation());
        owner = factory.owner();
        beneficiary = OPTIMISM_V3_BENEFICIARY_ADDRESS;
        delegateRegistry = IDelegateRegistry(OPTIMISM_DELEGATE_REGISTRY);
        notifier = StakingRewardsNotifier(OPTIMISM_STAKING_REWARDS_NOTIFIER);
        usdc = ERC20(OPTIMISM_USDC_ADDRESS);

        address[] memory packages =
            factory.getVestingProxyAddresses(beneficiary);
        assertGt(packages.length, 0);
        vestingBase3 = VestingBase3(packages[0]);

        // deploy new implementation
        UpgradeVestingPackagesOptimism upgradeScript =
            new UpgradeVestingPackagesOptimism();
        vestingBaseV306Implementation = VestingBase3(upgradeScript.upgrade());
    }

    /*//////////////////////////////////////////////////////////////
                                 TESTS
    //////////////////////////////////////////////////////////////*/

    /// @notice make sure the factory upgraded to the new implementation
    function testUpgradedImplementationAddress() public {
        applyUpgrade();

        assertEq(
            factory.implementation(), address(vestingBaseV306Implementation)
        );
        assertTrue(
            address(vestingBaseV306Implementation)
                != address(vestingBase3Implementation)
        );

        vm.expectRevert("Initializable: contract is already initialized");
        vestingBaseV306Implementation.initialize({
            _adminDAO: address(this),
            _beneficiary: address(this),
            _startDate: block.timestamp,
            _vestingAmount: 10 ether,
            _duration: 52 weeks
        });
    }

    /// @notice make sure the state did not change from the upgrade
    function testStateUnchanged() public {
        // record state prior to upgrade
        uint256 vestingAmountBefore = vestingBase3.vestingAmount();
        uint256 startDateBefore = vestingBase3.startDate();
        uint256 durationBefore = vestingBase3.duration();
        address beneficiaryBefore = vestingBase3.beneficiary();
        uint256 amountClaimedBefore = vestingBase3.amountClaimed();
        uint256 amountClawedBackBefore = vestingBase3.amountClawedBack();

        // upgrade
        applyUpgrade();

        // check state did not change
        assertEq(vestingAmountBefore, vestingBase3.vestingAmount());
        assertEq(startDateBefore, vestingBase3.startDate());
        assertEq(durationBefore, vestingBase3.duration());
        assertEq(beneficiaryBefore, vestingBase3.beneficiary());
        assertEq(amountClaimedBefore, vestingBase3.amountClaimed());
        assertEq(amountClawedBackBefore, vestingBase3.amountClawedBack());
    }

    /*//////////////////////////////////////////////////////////////
                         TEST OLD FUNCTIONALITY
    //////////////////////////////////////////////////////////////*/

    function testCanStillApproveOperator() public {
        applyUpgrade();

        vm.prank(beneficiary);
        vestingBase3.approveOperator(address(1), true);
        assertTrue(
            stakingRewardsV2.operatorApprovals(
                address(vestingBase3), address(1)
            )
        );
    }

    function testCanStillHarvestRewards() public {
        applyUpgrade();

        uint256 balanceBefore = rewardEscrowV2.balanceOf(address(vestingBase3));
        vm.prank(beneficiary);
        vestingBase3.harvestRewards();
        assertEq(
            rewardEscrowV2.balanceOf(address(vestingBase3)), balanceBefore + 1
        );
    }

    function testCanStillTransferRewards() public {
        applyUpgrade();

        uint256 id = rewardEscrowV2.nextEntryId();

        vm.prank(beneficiary);
        vestingBase3.harvestRewards();

        uint256[] memory entryIDs = new uint256[](1);
        entryIDs[0] = id;

        vm.prank(beneficiary);
        vestingBase3.transferAccruedRewards(entryIDs, address(1));
        assertEq(rewardEscrowV2.balanceOf(address(1)), 1);
    }

    function testCanStillCompound() public {
        applyUpgrade();

        uint256 balanceBefore = rewardEscrowV2.balanceOf(address(vestingBase3));

        vm.prank(beneficiary);
        vestingBase3.compoundRewards();
        assertEq(
            rewardEscrowV2.balanceOf(address(vestingBase3)), balanceBefore + 1
        );
        assertEq(
            stakingRewardsV2.unstakedEscrowedBalanceOf(address(vestingBase3)), 0
        );
    }

    function testCanStillStakeEscrowed() public {
        applyUpgrade();

        vm.prank(beneficiary);
        vestingBase3.harvestRewards();
        vm.prank(beneficiary);
        vestingBase3.stakeEscrowed();
        assertEq(
            stakingRewardsV2.unstakedEscrowedBalanceOf(address(vestingBase3)), 0
        );
    }

    function testCanStillVestEscrowed() public {
        applyUpgrade();

        uint256[] memory entryIDs = rewardEscrowV2.getAccountVestingEntryIDs(
            address(vestingBase3), 0, 1000
        );
        assertGt(entryIDs.length, 0);

        uint256 kwentaBefore = kwenta.balanceOf(beneficiary);

        vm.prank(beneficiary);
        vestingBase3.vestEscrowed(entryIDs, beneficiary);

        assertGt(kwenta.balanceOf(beneficiary), kwentaBefore);
    }

    function testCanStillVest() public {
        applyUpgrade();

        vm.warp(block.timestamp + 2 weeks);
        uint256 balanceBefore = kwenta.balanceOf(beneficiary);
        vm.prank(beneficiary);
        vestingBase3.vest(beneficiary);
        assertGt(kwenta.balanceOf(beneficiary), balanceBefore);
    }

    function testCanStillTransferBeneficiaryOwnership() public {
        applyUpgrade();

        vm.prank(beneficiary);
        vestingBase3.transferBeneficiaryOwnershipTo(address(1));
        assertEq(vestingBase3.beneficiary(), address(1));
    }

    function testCanStillClawback() public {
        applyUpgrade();

        uint256 balanceBefore = kwenta.balanceOf(owner);
        vm.prank(owner);
        vestingBase3.initiateClawback();

        vm.warp(block.timestamp + 2 weeks);
        vm.prank(owner);
        vestingBase3.withdrawClawedbackFunds();

        assertGt(kwenta.balanceOf(owner), balanceBefore);
    }

    function testStillCannotVoidPackage() public {
        applyUpgrade();

        vm.prank(owner);
        vm.expectRevert(VestingBase3.PackageUnlocked.selector);
        vestingBase3.voidPackage();
    }

    function testCanStillUpgrade() public {
        applyUpgrade();

        // deploy new implementation
        UpgradeVestingPackagesOptimism upgradeScript =
            new UpgradeVestingPackagesOptimism();
        VestingBase3 newImpl = VestingBase3(upgradeScript.upgrade());

        vm.prank(owner);
        factory.upgradeTo(address(newImpl));
    }

    function testCanSetApprovalForAll() public {
        applyUpgrade();

        uint256 entryID = rewardEscrowV2.nextEntryId();

        vm.prank(beneficiary);
        vestingBase3.harvestRewards();

        vm.prank(beneficiary);
        vestingBase3.setApprovalForAll(address(this), true);

        assertEq(rewardEscrowV2.balanceOf(address(this)), 0);
        rewardEscrowV2.transferFrom(
            address(vestingBase3), address(this), entryID
        );
        assertEq(rewardEscrowV2.balanceOf(address(this)), 1);
    }

    function testCanSetDelegate() public {
        applyUpgrade();

        /// @dev get the domain locally and sanity check its correct
        bytes32 domain = vestingBase3.DELEGATE_ID();
        assertEq(domain, "kwenta.eth");

        /// @dev sanity check that the mapping is empty beforehand
        assertEq(
            delegateRegistry.delegation(address(vestingBase3), domain),
            address(0)
        );

        vm.prank(beneficiary);
        vestingBase3.setDelegate(address(1));
        /// @dev the address of the proxy is stored as msg.sender instead of the beneficiary
        assertEq(
            delegateRegistry.delegation(address(vestingBase3), domain),
            address(1)
        );
    }

    function testCanClearDelegate() public {
        applyUpgrade();

        /// @dev get the domain locally and sanity check its correct
        bytes32 domain = vestingBase3.DELEGATE_ID();
        assertEq(domain, "kwenta.eth");

        /// @dev sanity check that the mapping is empty beforehand
        assertEq(
            delegateRegistry.delegation(address(vestingBase3), domain),
            address(0)
        );

        /// @dev set delegate
        vm.prank(beneficiary);
        vestingBase3.setDelegate(address(1));
        assertEq(
            delegateRegistry.delegation(address(vestingBase3), domain),
            address(1)
        );

        /// @dev clear delegate
        vm.prank(beneficiary);
        vestingBase3.clearDelegate();
        assertEq(
            delegateRegistry.delegation(address(vestingBase3), domain),
            address(0)
        );
    }

    function testHarvestRewardsCanReceiveUSDC() public {
        // harvest rewards (including usdc) to control variables
        vm.prank(beneficiary);
        vestingBase3.harvestRewards();

        // get usdc before
        uint256 usdcBalanceBefore = usdc.balanceOf(beneficiary);
        applyUpgrade();

        // inject usdc directly to the vesting contract
        /// @dev im using the treasury cause its something with USDC
        vm.prank(OPTIMISM_TREASURY_DAO);
        usdc.transfer(address(vestingBase3), 10);

        // harvest rewards (including usdc)
        vm.prank(beneficiary);
        vestingBase3.harvestRewards();

        // get usdc after
        uint256 usdcBalanceAfter = usdc.balanceOf(beneficiary);
        assertEq(usdcBalanceAfter, usdcBalanceBefore + 10);
    }

    function testHarvestRewardsCanReceiveUSDCFuzz(uint256 amount) public {
        // harvest rewards (including usdc) to control variables
        vm.prank(beneficiary);
        vestingBase3.harvestRewards();

        /// @dev just using the treasury balance as a reference
        vm.assume(amount < usdc.balanceOf(OPTIMISM_TREASURY_DAO));

        // get usdc before
        uint256 usdcBalanceBefore = usdc.balanceOf(beneficiary);
        applyUpgrade();

        // inject usdc directly to the vesting contract
        /// @dev im using the treasury cause its something with USDC
        vm.prank(OPTIMISM_TREASURY_DAO);
        usdc.transfer(address(vestingBase3), amount);

        // harvest rewards (including usdc)
        vm.prank(beneficiary);
        vestingBase3.harvestRewards();

        // get usdc after
        uint256 usdcBalanceAfter = usdc.balanceOf(beneficiary);
        assertEq(usdcBalanceAfter, usdcBalanceBefore + amount);
    }

    function testHarvestRewardsCanReceiveUSDCFromStakingV2() public {
        // get usdc before
        uint256 usdcBalanceBefore = usdc.balanceOf(beneficiary);

        // inject usdc and then apply upgrade
        /// @dev im using the treasury cause its something with USDC
        vm.prank(OPTIMISM_TREASURY_DAO);
        usdc.transfer(address(stakingRewardsV2), 10_000);
        vm.prank(OPTIMISM_STAKING_REWARDS_NOTIFIER);
        stakingRewardsV2.notifyRewardAmount(0, 10_000);

        applyUpgrade();
        vm.warp(block.timestamp + 1 days);

        // harvest rewards (including usdc)
        vm.prank(beneficiary);
        vestingBase3.harvestRewards();

        // get usdc after
        uint256 usdcBalanceAfter = usdc.balanceOf(beneficiary);
        assertGt(usdcBalanceAfter, usdcBalanceBefore);
    }

    function testHarvestRewardsToCanReceiveUSDCFromStakingV2() public {
        // get usdc before
        uint256 usdcBalanceBefore = usdc.balanceOf(address(0x2));

        // inject usdc and then apply upgrade
        /// @dev im using the treasury cause its something with USDC
        vm.prank(OPTIMISM_TREASURY_DAO);
        usdc.transfer(address(stakingRewardsV2), 10_000);
        vm.prank(OPTIMISM_STAKING_REWARDS_NOTIFIER);
        stakingRewardsV2.notifyRewardAmount(0, 10_000);

        applyUpgrade();
        vm.warp(block.timestamp + 1 days);

        // harvest rewards (including usdc)
        vm.prank(beneficiary);
        vestingBase3.harvestRewardsTo(address(0x2));

        // get usdc after
        uint256 usdcBalanceAfter = usdc.balanceOf(address(0x2));
        assertGt(usdcBalanceAfter, usdcBalanceBefore);
    }

    function testHarvestRewardsToCanReceiveUSDC() public {
        // harvest rewards (including usdc) to control variables
        vm.prank(beneficiary);
        vestingBase3.harvestRewards();

        // get usdc before
        uint256 usdcBalanceBefore = usdc.balanceOf(address(0x1));
        applyUpgrade();

        // inject usdc directly to the vesting contract
        /// @dev im using the treasury cause its something with USDC
        vm.prank(OPTIMISM_TREASURY_DAO);
        usdc.transfer(address(vestingBase3), 10);

        // harvest rewards (including usdc)
        vm.prank(beneficiary);
        vestingBase3.harvestRewardsTo(address(0x1));

        // get usdc after
        uint256 usdcBalanceAfter = usdc.balanceOf(address(0x1));
        assertEq(usdcBalanceAfter, usdcBalanceBefore + 10);
    }

    function testHarvestRewardsToCanReceiveUSDCFuzz(uint256 amount) public {
        // harvest rewards (including usdc) to control variables
        vm.prank(beneficiary);
        vestingBase3.harvestRewards();

        /// @dev just using the treasury balance as a reference
        vm.assume(amount < usdc.balanceOf(OPTIMISM_TREASURY_DAO));

        // get usdc before
        uint256 usdcBalanceBefore = usdc.balanceOf(address(0x1));
        applyUpgrade();

        // inject usdc directly to the vesting contract
        /// @dev im using the treasury cause its something with USDC
        vm.prank(OPTIMISM_TREASURY_DAO);
        usdc.transfer(address(vestingBase3), amount);

        // harvest rewards (including usdc)
        vm.prank(beneficiary);
        vestingBase3.harvestRewardsTo(address(0x1));

        // get usdc after
        uint256 usdcBalanceAfter = usdc.balanceOf(address(0x1));
        assertEq(usdcBalanceAfter, usdcBalanceBefore + amount);
    }

    function testCompoundRewardsCanReceiveUSDC() public {
        // harvest rewards (including usdc) to control variables
        vm.prank(beneficiary);
        vestingBase3.harvestRewards();

        // get usdc before
        uint256 usdcBalanceBefore = usdc.balanceOf(beneficiary);
        applyUpgrade();

        // inject usdc directly to the vesting contract
        /// @dev im using the treasury cause its something with USDC
        vm.prank(OPTIMISM_TREASURY_DAO);
        usdc.transfer(address(vestingBase3), 10);

        // harvest rewards (including usdc)
        vm.prank(beneficiary);
        vestingBase3.compoundRewards();

        // get usdc after
        uint256 usdcBalanceAfter = usdc.balanceOf(beneficiary);
        assertEq(usdcBalanceAfter, usdcBalanceBefore + 10);
    }

    function testCompoundRewardsCanReceiveUSDCFuzz(uint256 amount) public {
        // harvest rewards (including usdc) to control variables
        vm.prank(beneficiary);
        vestingBase3.harvestRewards();

        /// @dev just using the treasury balance as a reference
        vm.assume(amount < usdc.balanceOf(OPTIMISM_TREASURY_DAO));

        // get usdc before
        uint256 usdcBalanceBefore = usdc.balanceOf(beneficiary);
        applyUpgrade();

        // inject usdc directly to the vesting contract
        /// @dev im using the treasury cause its something with USDC
        vm.prank(OPTIMISM_TREASURY_DAO);
        usdc.transfer(address(vestingBase3), amount);

        // harvest rewards (including usdc)
        vm.prank(beneficiary);
        vestingBase3.compoundRewards();

        // get usdc after
        uint256 usdcBalanceAfter = usdc.balanceOf(beneficiary);
        assertEq(usdcBalanceAfter, usdcBalanceBefore + amount);
    }

    function testCompoundRewardsCanReceiveUSDCFromStakingV2() public {
        // get usdc before
        uint256 usdcBalanceBefore = usdc.balanceOf(beneficiary);

        // inject usdc and then apply upgrade
        /// @dev im using the treasury cause its something with USDC
        vm.prank(OPTIMISM_TREASURY_DAO);
        usdc.transfer(address(stakingRewardsV2), 10_000);
        vm.prank(OPTIMISM_STAKING_REWARDS_NOTIFIER);
        stakingRewardsV2.notifyRewardAmount(0, 10_000);

        applyUpgrade();
        vm.warp(block.timestamp + 1 days);

        // harvest rewards (including usdc)
        vm.prank(beneficiary);
        vestingBase3.compoundRewards();

        // get usdc after
        uint256 usdcBalanceAfter = usdc.balanceOf(beneficiary);
        assertGt(usdcBalanceAfter, usdcBalanceBefore);
    }

    function testCompoundRewardsToCanReceiveUSDCFromStakingV2() public {
        // get usdc before
        uint256 usdcBalanceBefore = usdc.balanceOf(address(0x2));

        // inject usdc and then apply upgrade
        /// @dev im using the treasury cause its something with USDC
        vm.prank(OPTIMISM_TREASURY_DAO);
        usdc.transfer(address(stakingRewardsV2), 10_000);
        vm.prank(OPTIMISM_STAKING_REWARDS_NOTIFIER);
        stakingRewardsV2.notifyRewardAmount(0, 10_000);

        applyUpgrade();
        vm.warp(block.timestamp + 1 days);

        // harvest rewards (including usdc)
        vm.prank(beneficiary);
        vestingBase3.compoundRewardsTo(address(0x2));

        // get usdc after
        uint256 usdcBalanceAfter = usdc.balanceOf(address(0x2));
        assertGt(usdcBalanceAfter, usdcBalanceBefore);
    }

    function testCompoundRewardsToCanReceiveUSDC() public {
        // harvest rewards (including usdc) to control variables
        vm.prank(beneficiary);
        vestingBase3.harvestRewards();

        // get usdc before
        uint256 usdcBalanceBefore = usdc.balanceOf(address(0x1));
        applyUpgrade();

        // inject usdc directly to the vesting contract
        /// @dev im using the treasury cause its something with USDC
        vm.prank(OPTIMISM_TREASURY_DAO);
        usdc.transfer(address(vestingBase3), 10);

        // harvest rewards (including usdc)
        vm.prank(beneficiary);
        vestingBase3.compoundRewardsTo(address(0x1));

        // get usdc after
        uint256 usdcBalanceAfter = usdc.balanceOf(address(0x1));
        assertEq(usdcBalanceAfter, usdcBalanceBefore + 10);
    }

    function testCompoundRewardsToCanReceiveUSDCFuzz(uint256 amount) public {
        // harvest rewards (including usdc) to control variables
        vm.prank(beneficiary);
        vestingBase3.harvestRewards();

        /// @dev just using the treasury balance as a reference
        vm.assume(amount < usdc.balanceOf(OPTIMISM_TREASURY_DAO));

        // get usdc before
        uint256 usdcBalanceBefore = usdc.balanceOf(address(0x1));
        applyUpgrade();

        // inject usdc directly to the vesting contract
        /// @dev im using the treasury cause its something with USDC
        vm.prank(OPTIMISM_TREASURY_DAO);
        usdc.transfer(address(vestingBase3), amount);

        // harvest rewards (including usdc)
        vm.prank(beneficiary);
        vestingBase3.harvestRewardsTo(address(0x1));

        // get usdc after
        uint256 usdcBalanceAfter = usdc.balanceOf(address(0x1));
        assertEq(usdcBalanceAfter, usdcBalanceBefore + amount);
    }

    /*//////////////////////////////////////////////////////////////
                         TEST NEW FUNCTIONALITY
    //////////////////////////////////////////////////////////////*/

    function testVestAll() public {
        uint256 balanceBefore = kwenta.balanceOf(beneficiary);
        assertEq(0, balanceBefore);

        applyUpgrade();

        vm.prank(beneficiary);
        vestingBase3.vestAll(beneficiary);
        assertGt(kwenta.balanceOf(beneficiary), balanceBefore);
        uint256 balanceVestingContract = kwenta.balanceOf(address(vestingBase3));
        assertEq(0, balanceVestingContract);
    }

    function testCannotVestAfterVestAll() public {
        applyUpgrade();
        vm.prank(beneficiary);
        vestingBase3.vestAll(beneficiary);
        vm.expectRevert();
        vm.prank(beneficiary);
        vestingBase3.vest(beneficiary);
    }

    function testCanStillHarvestRewardsAfterVestAll() public {
        applyUpgrade();
        vm.prank(beneficiary);
        vestingBase3.vestAll(beneficiary);
        testCanStillHarvestRewards();
    }

    function testCanStillTransferRewardsAfterVestAll() public {
        applyUpgrade();
        vm.prank(beneficiary);
        vestingBase3.vestAll(beneficiary);
        testCanStillTransferRewards();
    }

    function testCanStillCompoundAfterVestAll() public {
        applyUpgrade();
        vm.prank(beneficiary);
        vestingBase3.vestAll(beneficiary);
        testCanStillCompound();
    }

    function testCanStillStakeEscrowedAfterVestAll() public {
        applyUpgrade();
        vm.prank(beneficiary);
        vestingBase3.vestAll(beneficiary);
        testCanStillStakeEscrowed();
    }

    function testCanStillVestEscrowedAfterVestAll() public {
        applyUpgrade();
        vm.prank(beneficiary);
        vestingBase3.vestAll(beneficiary);
        testCanStillVestEscrowed();
    }

    function testCannotClawBackAfterVestAll() public {
        applyUpgrade();
        vm.prank(beneficiary);
        vestingBase3.vestAll(beneficiary);
        vm.prank(owner);
        vestingBase3.initiateClawback();
        vm.prank(owner);
        vm.expectRevert();
        vestingBase3.withdrawClawedbackFunds();
    }

    function testHarvestRewardsCanReceiveUSDCAfterVestAll() public {
        applyUpgrade();
        vm.prank(beneficiary);
        vestingBase3.vestAll(beneficiary);
        testHarvestRewardsCanReceiveUSDC();
    }

    function testRescueBeneficiary() public {
        applyUpgrade();
        assertEq(vestingBase3.beneficiary(), beneficiary);
        assertEq(vestingBase3.owner(), OPTIMISM_ADMIN_DAO);
        vm.prank(OPTIMISM_ADMIN_DAO);
        vestingBase3.rescueBeneficiary(address(0x2));
        assertEq(vestingBase3.beneficiary(), address(0x2));

        vm.prank(beneficiary);
        vm.expectRevert(
            abi.encodeWithSelector(VestingBase3.NotBeneficiary.selector)
        );
        vestingBase3.vest(beneficiary);
        vm.prank(address(0x2));
        vestingBase3.vest(address(0x2));
    }

    function testRescueBeneficiaryUnauthorized() public {
        applyUpgrade();
        vm.expectRevert("UNAUTHORIZED");
        vm.prank(address(0x2));
        vestingBase3.rescueBeneficiary(address(0x2));
    }

    /*//////////////////////////////////////////////////////////////
                                HELPERS
    //////////////////////////////////////////////////////////////*/

    function applyUpgrade() internal {
        // upgrade
        vm.prank(owner);
        factory.upgradeTo(address(vestingBaseV306Implementation));
    }
}
