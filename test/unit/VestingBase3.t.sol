// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.19;

import {BeaconProxy} from "../../lib/openzeppelin-contracts/contracts/proxy/beacon/BeaconProxy.sol";
import {IStakingRewardsV2} from "../../lib/token/contracts/interfaces/IStakingRewardsV2.sol";
import {DefaultStakingV2Setup} from "lib/token/test/foundry/utils/setup/DefaultStakingV2Setup.t.sol";
import {Test} from "../../lib/forge-std/src/Test.sol";
import {VestingBase3} from "../../src/VestingBase3.sol";
import {VestingFactoryBeacon} from "../../src/VestingFactoryBeacon.sol";
import {Initializable} from "../../lib/openzeppelin-contracts/contracts/proxy/utils/Initializable.sol";
import {console} from "../../lib/forge-std/src/console.sol";

contract VestingBase3Test is DefaultStakingV2Setup {
    uint256 constant TEST_AMOUNT = 10_000 ether;

    VestingFactoryBeacon public factory;
    VestingBase3 public vestingBase3Implementation;
    VestingBase3 public vestingBase3;
    address public adminDAO;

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
    }

    /*//////////////////////////////////////////////////////////////
                            BASE
    //////////////////////////////////////////////////////////////*/

    /// @notice make sure VestingBase was initialized correctly
    function testSetUp() public {
        assertEq(vestingBase3.owner(), adminDAO);
        assertEq(vestingBase3.beneficiary(), user1);
        assertEq(vestingBase3.vestingAmount(), TEST_AMOUNT);
        assertEq(vestingBase3.startDate(), block.timestamp);
        assertEq(vestingBase3.duration(), 52 weeks);
        assertEq(vestingBase3.amountClaimed(), 0);
    }

    /// @notice make sure intialize can't be called on VestingBase
    function testInitializer() public {
        assertEq(vestingBase3Implementation.owner(), address(0));

        mintKwentaTo(user2, 1);
        vm.startPrank(user2);
        kwenta.transfer(address(vestingBase3Implementation), 1);
        vm.expectRevert("Initializable: contract is already initialized");
        vestingBase3Implementation.initialize(
            user2,
            user2,
            block.timestamp,
            1,
            0
        );
        vm.stopPrank();

        assertEq(vestingBase3Implementation.owner(), address(0));
        assertEq(vestingBase3.owner(), adminDAO);
    }

    // getPackageStatus

    /// @notice package status after 1 day and no claims or claw backs
    function testGetPackageStatusAfter1Day() public {
        goForward(1 days);
        (
            uint released,
            uint claimed,
            uint available,
            uint unreleased,
            uint clawed,
            uint remainingTime
        ) = vestingBase3.getPackageStatus();
        assertEq(released, (TEST_AMOUNT * 1 days) / 52 weeks);
        assertEq(claimed, 0);
        assertEq(available, (TEST_AMOUNT * 1 days) / 52 weeks);
        assertEq(unreleased, TEST_AMOUNT - ((TEST_AMOUNT * 1 days) / 52 weeks));
        assertEq(clawed, 0);
        assertEq(remainingTime, 52 weeks - 1 days);
    }

    /// @notice package status after 5 weeks and some claims
    function testGetPackageStatusAfter5weeks() public {
        goForward(2 weeks);
        vm.prank(user1);
        vestingBase3.vest(user1);
        goForward(3 weeks);
        (
            uint released,
            uint claimed,
            uint available,
            uint unreleased,
            uint clawed,
            uint remainingTime
        ) = vestingBase3.getPackageStatus();
        assertEq(released, (TEST_AMOUNT * 5 weeks) / 52 weeks);
        assertEq(claimed, (TEST_AMOUNT * 2 weeks) / 52 weeks);
        assertEq(
            available,
            TEST_AMOUNT - ((TEST_AMOUNT * 49 weeks) / 52 weeks)
        );
        assertEq(
            unreleased,
            TEST_AMOUNT - ((TEST_AMOUNT * 5 weeks) / 52 weeks)
        );
        assertEq(clawed, 0);
        assertEq(remainingTime, 52 weeks - 5 weeks);
    }

    /// @notice package status after 5 weeks and claw back
    function testGetPackageStatusAfterClawBack() public {
        goForward(2 weeks);
        vm.prank(user1);
        vestingBase3.vest(user1);
        goForward(3 weeks);
        vm.prank(adminDAO);
        vestingBase3.initiateClawback();
        (
            uint released,
            uint claimed,
            uint available,
            uint unreleased,
            uint clawed,
            uint remainingTime
        ) = vestingBase3.getPackageStatus();
        assertEq(released, (TEST_AMOUNT * 5 weeks) / 52 weeks);
        assertEq(claimed, (TEST_AMOUNT * 2 weeks) / 52 weeks);
        assertEq(
            available,
            TEST_AMOUNT - ((TEST_AMOUNT * 49 weeks) / 52 weeks)
        );
        assertEq(unreleased, 0);
        assertEq(clawed, vestingBase3.amountClawedBack());
        assertEq(remainingTime, 0);
    }

    /// @notice package status after package has ended with no claw back
    function testGetPackageStatusAfterPackageEnded() public {
        goForward(52 weeks);
        (
            uint released,
            uint claimed,
            uint available,
            uint unreleased,
            uint clawed,
            uint remainingTime
        ) = vestingBase3.getPackageStatus();
        assertEq(released, TEST_AMOUNT);
        assertEq(claimed, 0);
        assertEq(available, TEST_AMOUNT);
        assertEq(unreleased, 0);
        assertEq(clawed, 0);
        assertEq(remainingTime, 0);
    }

    // getRemainingTime

    /// @notice time remaining after 1 day passed
    function testGetRemainingTime1DayPassed() public {
        goForward(1 days);
        uint result = vestingBase3.getRemainingTime();
        assertEq(result, 52 weeks - 1 days);
    }

    /// @notice time remaining after 1 day passed and claw back
    /// @dev should be 0
    function testGetRemainingTime1DayPassedClawBack() public {
        goForward(2 weeks);
        vm.prank(adminDAO);
        vestingBase3.initiateClawback();
        uint result = vestingBase3.getRemainingTime();
        assertEq(result, 0);
    }

    /// @notice time remaining after 52 weeks passed
    /// @dev should be 0
    function testGetRemainingTime52WeeksPassed() public {
        goForward(52 weeks);
        uint result = vestingBase3.getRemainingTime();
        assertEq(result, 0);
    }

    /// @notice time remaining after package duration has ended
    /// @dev should be 0
    function testGetRemainingTimePackageEnded() public {
        goForward(53 weeks);
        uint result = vestingBase3.getRemainingTime();
        assertEq(result, 0);
    }

    /// @notice time remaining after package duration has ended and claw back
    /// @dev should be 0
    function testGetRemainingTimePackageEndedClawBack() public {
        goForward(50 weeks);
        vm.prank(adminDAO);
        vestingBase3.initiateClawback();
        goForward(10 weeks);
        uint result = vestingBase3.getRemainingTime();
        assertEq(result, 0);
    }

    /// @notice  fuzz time remaining up to 52 weeks
    function testGetRemainingTimeFuzz(uint time) public {
        vm.assume(time < 52 weeks);
        goForward(time);
        uint result = vestingBase3.getRemainingTime();
        assertEq(result, 52 weeks - time);
    }

    // getAmountReleased

    /// @notice amount released after 1 day
    function testGetAmountReleased1Day() public {
        goForward(1 days);
        uint result = vestingBase3.getAmountReleased();
        assertEq(result, (TEST_AMOUNT * 1 days) / 52 weeks);
    }

    /// @notice amount released initially
    function testGetAmountReleasedInitially() public {
        uint result = vestingBase3.getAmountReleased();
        assertEq(result, 0);
    }

    /// @notice amount released after complete duration
    /// @dev should be the vestingAmount
    function testGetAmountReleasedVestingComplete() public {
        goForward(1 days + 52 weeks);
        uint result = vestingBase3.getAmountReleased();
        assertEq(result, TEST_AMOUNT);
    }

    /// @notice fuzz amount released
    function testFuzzGetAmountReleased(uint time) public {
        vm.assume(time <= 52 weeks);
        goForward(time);
        uint result = vestingBase3.getAmountReleased();
        assertEq(result, (TEST_AMOUNT * time) / 52 weeks);
    }

    // getAmountUnreleased

    /// @notice amount unreleased after 1 day
    function testGetAmountUnreleased1Day() public {
        goForward(1 days);
        uint result = vestingBase3.getAmountUnreleased();
        assertEq(result, TEST_AMOUNT - ((TEST_AMOUNT * 1 days) / 52 weeks));
    }

    /// @notice amount unreleased initially
    /// @dev should be the whole package
    function testGetAmountUnreleasedInitially() public {
        uint result = vestingBase3.getAmountUnreleased();
        assertEq(result, TEST_AMOUNT);
    }

    /// @notice amount unreleased after complete duration
    /// @dev should be 0
    function testGetAmountUnreleasedVestingComplete() public {
        goForward(1 days + 52 weeks);
        uint result = vestingBase3.getAmountUnreleased();
        assertEq(result, 0);
    }

    /// @notice amount unreleased with claw back
    /// @dev should be 0
    function testGetAmountUnreleasedClawBack() public {
        goForward(2 weeks);
        vm.prank(adminDAO);
        vestingBase3.initiateClawback();
        uint result = vestingBase3.getAmountUnreleased();
        assertEq(result, 0);
    }

    /// @notice fuzz amount unreleased
    function testFuzzGetAmountUnreleased(uint time) public {
        vm.assume(time <= 52 weeks);
        goForward(time);
        uint result = vestingBase3.getAmountUnreleased();
        assertEq(result, TEST_AMOUNT - ((TEST_AMOUNT * time) / 52 weeks));
    }

    // getAmountAvailable

    /// @notice amount available after 1 day and then vested
    /// @dev should be 0
    function testGetAmountAvailable1Day() public {
        goForward(2 weeks);
        vm.prank(user1);
        vestingBase3.vest(user1);
        uint result = vestingBase3.getAmountAvailable();
        assertEq(result, 0);
    }

    /// @notice amount available after 2 weeks and vested after 1st week
    /// @dev should be 1 weeks worth available
    function testGetAmountAvailable2Weeks() public {
        goForward(2 weeks);
        vm.prank(user1);
        vestingBase3.vest(user1);
        goForward(1 weeks);

        uint result = vestingBase3.getAmountAvailable();
        assertEq(result, (TEST_AMOUNT * 1 weeks) / 52 weeks);
        uint balanceResult = (TEST_AMOUNT * 2 weeks) / 52 weeks;
        uint balance = kwenta.balanceOf(user1);
        assertEq(balanceResult, balance);
    }

    /// @notice amount available after 1 week and then clawed back
    /// @dev should be 1 week available
    function testGetAmountAvailableClawBack() public {
        goForward(2 weeks);
        vm.prank(adminDAO);
        vestingBase3.initiateClawback();
        goForward(2 weeks);
        uint result = vestingBase3.getAmountAvailable();
        assertEq(result, (TEST_AMOUNT * 2 weeks) / 52 weeks);
    }

    /// @notice amount available when clawed back immediately
    /// @dev should be 0
    function testGetAmountAvailableClawBackImmediately() public {
        vm.prank(adminDAO);
        vestingBase3.initiateClawback();
        uint result = vestingBase3.getAmountAvailable();
        assertEq(result, 0);
    }

    /// @notice fuzz amount available without claw back:
    /// random time before vest, random time after
    function testFuzzGetAmountAvailable(
        uint32 _timeBeforeVest,
        uint32 _timeAfterVest
    ) public {
        uint256 timeBeforeVest = _timeBeforeVest;
        uint256 timeAfterVest = _timeAfterVest;

        /// @dev Must be eligible tokens
        vm.assume(timeBeforeVest > 2 weeks);
        /// @dev must be less than package duration
        vm.assume(timeAfterVest < 26 weeks);
        vm.assume(timeBeforeVest < 26 weeks);

        goForward(timeBeforeVest);
        vm.prank(user1);
        vestingBase3.vest(user1);
        goForward(timeAfterVest);

        uint available = vestingBase3.getAmountAvailable();
        uint claimed = (TEST_AMOUNT * (timeBeforeVest)) / 52 weeks;
        uint released = vestingBase3.getAmountReleased();
        assertEq(available, released - claimed);

        uint balance = kwenta.balanceOf(user1);
        assertEq(balance, claimed);
    }

    /// @notice fuzz with claw back: random time for
    /// initial vest, claw back, and then check after
    function testFuzzGetAmountAvailableClawBack(
        uint32 _timeBeforeVest,
        uint32 _timeBeforeClaw
    ) public {
        uint256 timeBeforeVest = _timeBeforeVest;
        uint256 timeBeforeClaw = _timeBeforeClaw;

        /// @dev Must be eligible tokens
        vm.assume(timeBeforeVest > 2 weeks);
        /// @dev must be less than package duration
        vm.assume(timeBeforeClaw < 26 weeks);
        vm.assume(timeBeforeVest < 26 weeks);

        goForward(timeBeforeVest);
        vm.prank(user1);
        vestingBase3.vest(user1);
        goForward(timeBeforeClaw);
        vm.prank(adminDAO);
        vestingBase3.initiateClawback();

        uint available = vestingBase3.getAmountAvailable();
        uint claimed = (TEST_AMOUNT * (timeBeforeVest)) / 52 weeks;
        uint clawed = TEST_AMOUNT - vestingBase3.getAmountReleased();
        assertEq(available, TEST_AMOUNT - clawed - claimed);

        uint balance = kwenta.balanceOf(user1);
        assertEq(balance, claimed);
    }

    // packageIsVoid

    /// @notice package was NOT clawed back
    function testPackageIsVoidFalse() public {
        assertFalse(vestingBase3.packageIsVoid());
    }

    /// @notice package was clawed back
    function testPackageIsVoidTrue() public {
        goForward(2 weeks);
        vm.prank(adminDAO);
        vestingBase3.initiateClawback();
        assertTrue(vestingBase3.packageIsVoid());
    }

    // vest

    /// @notice vest after 2 weeks
    function testVest2Weeks() public {
        goForward(2 weeks);
        vm.prank(user1);
        vestingBase3.vest(user1);
        uint result = (TEST_AMOUNT * 2 weeks) / 52 weeks;
        uint balance = kwenta.balanceOf(user1);
        assertEq(result, balance);
    }

    /// @notice vest immediately - should fail
    function testCannotVestZero() public {
        goForward(2 weeks);

        vm.prank(user1);
        vestingBase3.vest(user1);

        vm.prank(user1);
        vm.expectRevert(
            abi.encodeWithSelector(VestingBase3.NoEligibleTokens.selector)
        );
        vestingBase3.vest(user1);
    }

    /// @notice vest after package is over
    /// @dev should be vestingAmount
    function testVestWhenPackageOver() public {
        goForward(1 days + 52 weeks);
        vm.prank(user1);
        vestingBase3.vest(user1);
        uint result = TEST_AMOUNT;
        uint balance = kwenta.balanceOf(user1);
        assertEq(result, balance);
    }

    /// @notice vest multiple times during a package
    function testVestMultipleTimes() public {
        goForward(10 weeks);
        vm.prank(user1);
        vestingBase3.vest(user1);
        uint result = (TEST_AMOUNT * 10 weeks) / 52 weeks;
        uint balance = kwenta.balanceOf(user1);
        assertEq(result, balance);

        goForward(10 weeks);
        vm.prank(user1);
        vestingBase3.vest(user1);
        uint result2 = (TEST_AMOUNT * 20 weeks) / 52 weeks;
        uint balance2 = kwenta.balanceOf(user1);
        assertEq(result2, balance2);

        goForward(10 weeks);
        vm.prank(user1);
        vestingBase3.vest(user1);
        uint result3 = (TEST_AMOUNT * 30 weeks) / 52 weeks;
        uint balance3 = kwenta.balanceOf(user1);
        assertEq(result3, balance3);
    }

    /// @notice fuzz vesting
    function testFuzzVesting(uint time) public {
        vm.assume(time <= 52 weeks);
        vm.assume(time >= 2 weeks);
        goForward(time);
        vm.prank(user1);
        vestingBase3.vest(user1);
        uint result = (TEST_AMOUNT * time) / 52 weeks;
        uint balance = kwenta.balanceOf(user1);
        assertEq(result, balance);
    }

    /// @notice vest after 1 day but the start date was 4 weeks ago
    /// @dev should be 4 weeks + 1 days worth
    function testVestWithEarlyStartDate() public {
        // go forward an arbitrary amount
        goForward(4 weeks);

        deployVestingProxy({
            vestingAmount: TEST_AMOUNT,
            duration: 52 weeks,
            beneficiary: user1,
            startDate: block.timestamp - 2 weeks
        });

        goForward(2 weeks + 1 days);
        vm.prank(user1);
        vestingBase3.vest(user1);
        uint result = (TEST_AMOUNT * (4 weeks + 1 days)) / 52 weeks;
        uint balance = kwenta.balanceOf(user1);
        assertEq(result, balance);
    }

    /// @notice vest but the start date was 52 weeks ago
    /// @dev whole pacakge should be ready for vest
    function testVestWholePackageWithEarlyStartDate() public {
        // go forward an arbitrary amount
        goForward(53 weeks);

        deployVestingProxy({
            vestingAmount: TEST_AMOUNT,
            duration: 52 weeks,
            beneficiary: user1,
            startDate: block.timestamp - 50 weeks
        });

        goForward(2 weeks);
        assertEq(vestingBase3.getRemainingTime(), 0);

        vm.prank(user1);
        vestingBase3.vest(user1);
        uint result = TEST_AMOUNT;
        uint balance = kwenta.balanceOf(user1);
        assertEq(result, balance);
    }

    /// @notice vest immediately but the start date was in the past (fuzzed)
    /// @dev should be fuzzed amount of tokens
    function testFuzzVestWithEarlyStartDate(uint32 _startedEarlyBy) public {
        uint startedEarlyBy = _startedEarlyBy;

        vm.assume(startedEarlyBy < 52 weeks);
        vm.assume(startedEarlyBy > 0);

        // go forward an arbitrary amount (enough to reverse)
        goForward(startedEarlyBy + 1 weeks);

        deployVestingProxy({
            vestingAmount: TEST_AMOUNT,
            duration: 52 weeks,
            beneficiary: user1,
            startDate: block.timestamp - startedEarlyBy
        });

        goForward(2 weeks);

        vm.prank(user1);
        vestingBase3.vest(user1);
        uint result = (TEST_AMOUNT * (startedEarlyBy + 2 weeks)) / 52 weeks;
        uint balance = kwenta.balanceOf(user1);
        if (startedEarlyBy + 2 weeks > 52 weeks) {
            assertEq(TEST_AMOUNT, balance);
        } else {
            assertEq(result, balance);
        }
    }

    /// @notice vest after accidentally leaving kwenta in the contract
    /// (happens when vesting to the contract)
    /// @dev user should get all the tokens
    function testVestAnyDust() public {
        goForward(2 weeks);
        vm.prank(user1);
        vestingBase3.vest(address(vestingBase3));
        /// @dev proxy should have the 2 weeks worth of vest
        uint result = (TEST_AMOUNT * 2 weeks) / 52 weeks;
        uint balance = kwenta.balanceOf(address(vestingBase3));
        assertEq(result, balance);

        /// @dev user should get all the tokens after
        /// vesting again (2 weeks worth)
        goForward(2 weeks);
        vm.prank(user1);
        vestingBase3.vest(user1);
        uint result2 = (TEST_AMOUNT * 4 weeks) / 52 weeks;
        uint balance2 = kwenta.balanceOf(user1);
        assertEq(result2, balance2);
    }

    // auth

    /// @notice test beneficiary transfer
    function testTransferBeneficiaryOwnership() public {
        goForward(2 weeks);
        vm.prank(user1);
        vestingBase3.transferBeneficiaryOwnershipTo(user2);
        vm.prank(user2);
        vestingBase3.vest(user2);

        vm.prank(user1);
        vm.expectRevert(
            abi.encodeWithSelector(VestingBase3.NotBeneficiary.selector)
        );
        vestingBase3.vest(user1);
    }

    // claw back

    /// @notice claw back twice - fail
    function testClawBackTwice() public {
        goForward(2 weeks);
        vm.prank(adminDAO);
        vestingBase3.initiateClawback();
        vm.expectRevert(
            abi.encodeWithSelector(VestingBase3.CanOnlyClawBackOnce.selector)
        );
        vm.prank(adminDAO);
        vestingBase3.initiateClawback();
    }

    /// @notice claw back when everything has been released - fail
    function testClawBackAllTokensReleased() public {
        goForward(52 weeks);
        vm.expectRevert(
            abi.encodeWithSelector(VestingBase3.AllTokensEligible.selector)
        );
        vm.prank(adminDAO);
        vestingBase3.initiateClawback();
    }

    /// @notice test claw back
    function testClawBack() public {
        goForward(26 weeks);
        vm.prank(adminDAO);
        vestingBase3.initiateClawback();
        uint result = TEST_AMOUNT / 2;
        assertEq(0, kwenta.balanceOf(adminDAO));

        vm.prank(adminDAO);
        vestingBase3.withdrawClawedbackFunds();
        assertEq(result, kwenta.balanceOf(adminDAO));
    }

    /// @notice fuzz claw back
    function testFuzzClawBack(uint time) public {
        vm.assume(time < 52 weeks);
        goForward(time);
        vm.prank(adminDAO);
        vestingBase3.initiateClawback();
        uint result = TEST_AMOUNT - vestingBase3.getAmountReleased();
        assertEq(0, kwenta.balanceOf(adminDAO));

        if (time < 2 weeks) {
            goForward(2 weeks - time);
        }

        vm.prank(adminDAO);
        vestingBase3.withdrawClawedbackFunds();
        assertEq(result, kwenta.balanceOf(adminDAO));
    }

    /// @notice test claw back when user accidentally leaves
    /// kwenta in the contract (by vesting to the contract)
    /// @dev this should not claw back the users vested amount
    function testCantClawBackIdleTokens() public {
        goForward(2 weeks);
        vm.prank(user1);
        vestingBase3.vest(address(vestingBase3));
        vm.prank(adminDAO);
        vestingBase3.initiateClawback();
        uint result = TEST_AMOUNT - vestingBase3.getAmountReleased();
        assertEq(0, kwenta.balanceOf(adminDAO));

        vm.prank(adminDAO);
        vestingBase3.withdrawClawedbackFunds();
        assertEq(result, kwenta.balanceOf(adminDAO));
    }

    function testCannotWithdrawClawedBackFundsBeforeInitiating() public {
        vm.expectRevert(VestingBase3.ClawbackNotInitiated.selector);
        vm.prank(adminDAO);
        vestingBase3.withdrawClawedbackFunds();
    }

    function testCannotWithdrawClawedBackFundsTwice() public {
        goForward(26 weeks);
        vm.prank(adminDAO);
        vestingBase3.initiateClawback();
        uint result = TEST_AMOUNT - vestingBase3.getAmountReleased();
        assertEq(0, kwenta.balanceOf(adminDAO));

        vm.prank(adminDAO);
        vestingBase3.withdrawClawedbackFunds();
        assertEq(result, kwenta.balanceOf(adminDAO));

        vm.expectRevert(VestingBase3.CanOnlyClawBackOnce.selector);
        vm.prank(adminDAO);
        vestingBase3.initiateClawback();
    }

    function testCannotCompleteClawbackInCooldown() public {
        addNewRewardsToStakingRewardsV2(10 ether);
        goForward(26 weeks);

        vm.prank(user1);
        vestingBase3.harvestRewards();
        vm.prank(user1);
        vestingBase3.stakeEscrowed();

        vm.prank(adminDAO);
        vestingBase3.initiateClawback();
        assertEq(0, kwenta.balanceOf(adminDAO));

        vm.expectRevert(
            abi.encodeWithSelector(
                IStakingRewardsV2.MustWaitForUnlock.selector,
                block.timestamp + 2 weeks
            )
        );
        vm.prank(adminDAO);
        vestingBase3.withdrawClawedbackFunds();
    }

    function testUnstakeEscrow() public {
        addNewRewardsToStakingRewardsV2(10 ether);
        goForward(26 weeks);

        vm.prank(user1);
        vestingBase3.harvestRewards();
        vm.prank(user1);
        vestingBase3.stakeEscrowed();
        goForward(2 weeks);

        uint256 stakedEscrow = stakingRewardsV2.escrowedBalanceOf(address(vestingBase3));
        assertGt(stakedEscrow, 0);
        vm.prank(user1);
        vestingBase3.unstakeEscrow(stakedEscrow);
        stakedEscrow = stakingRewardsV2.escrowedBalanceOf(user1);
        assertEq(stakedEscrow, 0);
    }

    function testUnstakeEscrowOnlyBeneficiary() public {
        addNewRewardsToStakingRewardsV2(10 ether);
        goForward(26 weeks);

        vm.prank(user1);
        vestingBase3.harvestRewards();
        vm.prank(user1);
        vestingBase3.stakeEscrowed();
        goForward(2 weeks);

        uint256 stakedEscrow = stakingRewardsV2.escrowedBalanceOf(address(vestingBase3));
        vm.expectRevert(VestingBase3.NotBeneficiary.selector);
        vestingBase3.unstakeEscrow(stakedEscrow);
    }

    function testInitiateClawbackOnlyOwner() public {
        goForward(26 weeks);

        vm.expectRevert("UNAUTHORIZED");
        vestingBase3.initiateClawback();
    }

    function testWithdrawClawedBackFundsOnlyOwner() public {
        goForward(26 weeks);

        vm.prank(adminDAO);
        vestingBase3.initiateClawback();

        goForward(2 weeks);

        vm.expectRevert("UNAUTHORIZED");
        vestingBase3.withdrawClawedbackFunds();
    }

    function testCanVoidPackage() public {
        goForward(6 days);

        vm.prank(adminDAO);
        vestingBase3.voidPackage();

        assertEq(vestingBase3.vestingAmount(), vestingBase3.amountClawedBack());

        goForward(2 weeks);

        uint256 balanceBefore = kwenta.balanceOf(adminDAO);
        vm.prank(adminDAO);
        vestingBase3.withdrawClawedbackFunds();
        uint256 balanceAfter = kwenta.balanceOf(adminDAO);
        assertEq(balanceAfter, balanceBefore + vestingBase3.vestingAmount());
    }

    function testCannotVoidPackageTooLate() public {
        goForward(1 weeks + 1);

        vm.prank(adminDAO);
        vm.expectRevert(VestingBase3.PackageUnlocked.selector);
        vestingBase3.voidPackage();
    }

    function testCannotVoidPackageTwice() public {
        goForward(1 days);

        vm.prank(adminDAO);
        vestingBase3.voidPackage();
        vm.prank(adminDAO);
        vm.expectRevert(VestingBase3.CanOnlyClawBackOnce.selector);
        vestingBase3.voidPackage();
    }

    function testCannotVestWithinLockPeriod() public {
        goForward(6 days);

        vm.expectRevert(
            abi.encodeWithSelector(VestingBase3.PackageLocked.selector)
        );
        vm.prank(user1);
        vestingBase3.vest(user1);
    }

    function testRevokeIsOnlyOwner() public {
        goForward(2 days);

        vm.expectRevert("UNAUTHORIZED");
        vm.prank(address(1234));
        vestingBase3.voidPackage();
    }

    function testCannotDeployFullyMaturePackage() public {
        goForward(53 weeks);

        // generate proxy data (beneficiary, startDate, vesting amount)
        address[] memory a = new address[](1);
        a[0] = user1;
        uint256[] memory b = new uint256[](1);
        b[0] = block.timestamp - 53 weeks;
        uint256[] memory c = new uint256[](1);
        c[0] = TEST_AMOUNT;
        uint256[] memory d = new uint256[](1);
        d[0] = 52 weeks;

        mintKwentaTo(adminDAO, TEST_AMOUNT);
        increaseKwentaAllowanceFor(adminDAO, address(factory), TEST_AMOUNT);

        // deploy proxy
        vm.prank(adminDAO);
        vm.expectRevert(VestingBase3.PackageAlreadyMature.selector);
        factory.createVestingPackage({
            _beneficiary: a,
            _startDate: b,
            _vestingAmount: c,
            _duration: d
        });
    }

    /*//////////////////////////////////////////////////////////////
                        AFTER CLAWBACK MODIFIER
    //////////////////////////////////////////////////////////////*/

    function testCannotStakeEscrowAfterClawback() public {
        addNewRewardsToStakingRewardsV2(10 ether);
        goForward(26 weeks);

        // owner cannot stake before clawback
        vm.expectRevert(VestingBase3.NotBeneficiary.selector);
        vm.prank(adminDAO);
        vestingBase3.stakeEscrowed();

        // initiate clawback
        vm.prank(adminDAO);
        vestingBase3.initiateClawback();

        vm.prank(user1);
        vestingBase3.harvestRewards();

        // user can no longer stake
        vm.expectRevert("UNAUTHORIZED");
        vm.prank(user1);
        vestingBase3.stakeEscrowed();

        // admin dao can
        vm.prank(adminDAO);
        vestingBase3.stakeEscrowed();
    }

    function testCannotCompoundAfterClawback() public {
        addNewRewardsToStakingRewardsV2(10 ether);
        goForward(26 weeks);

        // owner cannot stake before clawback
        vm.expectRevert(VestingBase3.NotBeneficiary.selector);
        vm.prank(adminDAO);
        vestingBase3.compoundRewards();

        // initiate clawback
        vm.prank(adminDAO);
        vestingBase3.initiateClawback();

        // user can no longer stake
        vm.expectRevert("UNAUTHORIZED");
        vm.prank(user1);
        vestingBase3.compoundRewards();

        // admin dao can
        vm.prank(adminDAO);
        vestingBase3.compoundRewards();
    }

    function testCannotApproveOperatorAfterClawback() public {
        addNewRewardsToStakingRewardsV2(10 ether);
        goForward(26 weeks);

        // owner cannot stake before clawback
        vm.expectRevert(VestingBase3.NotBeneficiary.selector);
        vm.prank(adminDAO);
        vestingBase3.approveOperator(user2, true);

        // initiate clawback
        vm.prank(adminDAO);
        vestingBase3.initiateClawback();

        // user can no longer stake
        vm.expectRevert("UNAUTHORIZED");
        vm.prank(user1);
        vestingBase3.approveOperator(user2, true);

        // admin dao can
        vm.prank(adminDAO);
        vestingBase3.approveOperator(user2, true);
    }

    /*//////////////////////////////////////////////////////////////
                            UTILS
    //////////////////////////////////////////////////////////////*/

    function mintKwentaTo(address dest, uint256 amount) public {
        vm.prank(treasury);
        kwenta.transfer(dest, amount);
    }

    function predictAddressForProxy(
        uint256 salt,
        address beneficiary,
        uint256 startDate,
        uint256 vestingAmount,
        uint256 duration
    ) public view returns (address) {
        // bytecode of proxy to be deployed
        bytes memory baseBytes = abi.encodePacked(
            type(BeaconProxy).creationCode,
            abi.encode(
                address(this),
                abi.encodeWithSelector(
                    VestingBase3(address(0)).initialize.selector,
                    adminDAO,
                    beneficiary,
                    startDate,
                    vestingAmount,
                    duration
                )
            )
        );

        // get a hash concatenating args passed to encodePacked
        bytes32 hash = keccak256(
            abi.encodePacked(
                bytes1(0xff), // 0
                address(this), // address of factory contract
                salt + 1, // salt
                keccak256(baseBytes) // bytecode of contract to be deployed
            )
        );

        // Cast last 20 bytes of hash to address
        return address(uint160(uint256(hash)));
    }

    function increaseKwentaAllowanceFor(
        address owner,
        address dest,
        uint256 amount
    ) public {
        vm.prank(owner);
        kwenta.approve(dest, amount);
    }

    function deployVestingProxy(
        uint256 vestingAmount,
        uint256 duration,
        address beneficiary,
        uint256 startDate
    ) internal {
        // mint kwenta to adminDAO
        mintKwentaTo(adminDAO, vestingAmount);

        // deploy proxy implementation
        vestingBase3Implementation = new VestingBase3({
            _stakingRewards: address(stakingRewardsV2),
            _rewardEscrow: address(rewardEscrowV2),
            _kwenta: address(kwenta)
        });

        // deploy factory
        vm.prank(adminDAO);
        factory = new VestingFactoryBeacon({
            _kwenta: address(kwenta),
            _adminDAO: adminDAO,
            _stakingRewards: address(stakingRewardsV2),
            _rewardEscrow: address(rewardEscrowV2),
            _implementation: address(vestingBase3Implementation)
        });

        // approve factory to spend kwenta
        increaseKwentaAllowanceFor(adminDAO, address(factory), vestingAmount);

        // generate proxy data (beneficiary, startDate, vesting amount)
        address[] memory a = new address[](1);
        a[0] = beneficiary;
        uint256[] memory b = new uint256[](1);
        b[0] = startDate;
        uint256[] memory c = new uint256[](1);
        c[0] = vestingAmount;
        uint256[] memory d = new uint256[](1);
        d[0] = duration;

        // deploy proxy
        vm.prank(adminDAO);
        factory.createVestingPackage({
            _beneficiary: a,
            _startDate: b,
            _vestingAmount: c,
            _duration: d
        });

        // set proxy internally
        vestingBase3 = VestingBase3(factory.getVestingProxyAddresses(user1)[0]);
    }
}
