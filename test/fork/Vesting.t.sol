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
import "../utils/Constants.t.sol";

contract VestingTest is Test {
    // contracts
    VestingFactoryBeacon public factory;
    VestingBase3 public vestingBaseImplementation;
    VestingBase3 public vestingBase3;
    Kwenta public kwenta;
    RewardEscrowV2 public rewardEscrowV2;
    StakingRewardsV2 public stakingRewardsV2;
    ISupplySchedule public supplySchedule;

    // events we test for
    event PackageCreated(
        address indexed vestingBaseAddress,
        address indexed beneficiary
    );
    event OperatorApproved(address owner, address operator, bool approved);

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
        
        deployVestingProxy({
            vestingAmount: TEST_AMOUNT,
            duration: ONE_YEAR,
            beneficiary: OPTIMISM_EOA,
            startDate: block.timestamp
        });
    }

    /*//////////////////////////////////////////////////////////////
                            FACTORY
    //////////////////////////////////////////////////////////////*/

    function testFactoryOwnerSet() public {
        assertEq(factory.owner(), OPTIMISM_PDAO);
    }

    function testPackageCreatedEvent() public {
        // setup for this test
        mintKwentaTo(OPTIMISM_PDAO, 1);
        increaseKwentaAllowanceFor(OPTIMISM_PDAO, address(factory), TEST_AMOUNT);

        // generate vestingBase data (beneficiary, startDate, vesting amount)
        address[] memory a = new address[](1);
        a[0] = OPTIMISM_PDAO;
        uint256[] memory b = new uint256[](1);
        b[0] = block.timestamp;
        uint256[] memory c = new uint256[](1);
        c[0] = 1; // small non-zero value
        uint256[] memory d = new uint256[](1);
        d[0] = ONE_YEAR;

        // Check topic 1 and topic 2, but do not check data
        vm.expectEmit(true, true, false, false);
        // The event we expect
        emit PackageCreated(
            predictAddressForProxy(factory.nonce(), a[0], b[0], c[0], d[0]),
            a[0]
        );

        // deploy vestingBase
        vm.prank(OPTIMISM_PDAO);
        factory.createVestingPackage({
            _beneficiary: a,
            _startDate: b,
            _vestingAmount: c,
            _duration: d
        });
    }

    function testCanCreateTwoPackagesForSameAddress() public {
        // setup for this test
        mintKwentaTo(OPTIMISM_PDAO, 2);
        increaseKwentaAllowanceFor(OPTIMISM_PDAO, address(factory), TEST_AMOUNT);

        // generate vestingBase data (beneficiary, startDate, vesting amount)
        address[] memory a = new address[](1);
        a[0] = address(
            uint160(uint256(keccak256(abi.encodePacked(TEST_AMOUNT / 1)))) // random data
        );
        uint256[] memory b = new uint256[](1);
        b[0] = block.timestamp;
        uint256[] memory c = new uint256[](1);
        c[0] = 1; // small non-zero value
        uint256[] memory d = new uint256[](1);
        d[0] = ONE_YEAR;

        // deploy vestingBase
        vm.prank(OPTIMISM_PDAO);
        factory.createVestingPackage({
            _beneficiary: a,
            _startDate: b,
            _vestingAmount: c,
            _duration: d
        });

        // deploy another vestingBase w/ same params
        vm.prank(OPTIMISM_PDAO);
        factory.createVestingPackage({
            _beneficiary: a,
            _startDate: b,
            _vestingAmount: c,
            _duration: d
        });

        address[] memory proxies = factory.getVestingProxyAddresses(a[0]);
        assert(proxies.length == 2);
        assert(proxies[0] != proxies[1]);
        assertEq(
            predictAddressForProxy(factory.nonce() - 2, a[0], b[0], c[0], d[0]),
            proxies[0]
        );
        assertEq(
            predictAddressForProxy(factory.nonce() - 1, a[0], b[0], c[0], d[0]),
            proxies[1]
        );
    }

    function testCannotPassEmptyParams() public {
        // setup for this test
        mintKwentaTo(OPTIMISM_PDAO, 1);
        increaseKwentaAllowanceFor(OPTIMISM_PDAO, address(factory), TEST_AMOUNT);

        // generate vestingBase data (beneficiary, startDate, vesting amount, duration)
        address[] memory a;
        uint256[] memory b;
        uint256[] memory c;
        uint256[] memory d;

        // expect next call to revert
        vm.expectRevert(
            abi.encodeWithSelector(
                VestingFactoryBeacon.NoPackagesSpecified.selector
            )
        );

        // attempt to deploy vestingBase w/ empty params
        vm.prank(OPTIMISM_PDAO);
        factory.createVestingPackage({
            _beneficiary: a,
            _startDate: b,
            _vestingAmount: c,
            _duration: d
        });
    }

    function testParamLengthsMustMatch() public {
        // setup for this test
        mintKwentaTo(OPTIMISM_PDAO, 1);
        increaseKwentaAllowanceFor(OPTIMISM_PDAO, address(factory), TEST_AMOUNT);

        // generate vestingBase data (beneficiary, startDate, vesting amount)
        address[] memory a = new address[](2);
        uint256[] memory b = new uint256[](3);
        uint256[] memory c = new uint256[](4);
        uint256[] memory d = new uint256[](5);

        // expect next call to revert
        vm.expectRevert(
            abi.encodeWithSelector(
                VestingFactoryBeacon.InvalidPackageParams.selector
            )
        );

        // attempt to deploy vestingBase w/ params of differing lengths
        vm.prank(OPTIMISM_PDAO);
        factory.createVestingPackage({
            _beneficiary: a,
            _startDate: b,
            _vestingAmount: c,
            _duration: d
        });
    }

    function testParamLengthsMustMatchFuzz(
        uint8 beneficiaryLength,
        uint8 startDateLength,
        uint8 vestingAmountLength,
        uint8 durationLength
    ) public {
        // All lengths must be > 0 or NoPackagesSpecified error is thrown
        vm.assume(beneficiaryLength > 0);
        vm.assume(startDateLength > 0);
        vm.assume(vestingAmountLength > 0);
        vm.assume(durationLength > 0);

        // Ensure that all the lengths are not the same
        bool allSameLength = beneficiaryLength == startDateLength &&
            startDateLength == vestingAmountLength &&
            vestingAmountLength == durationLength;
        vm.assume(!allSameLength);

        // setup for this test
        mintKwentaTo(OPTIMISM_PDAO, 1);
        increaseKwentaAllowanceFor(OPTIMISM_PDAO, address(factory), TEST_AMOUNT);

        // generate vestingBase data (beneficiary, startDate, vesting amount)
        address[] memory a = new address[](beneficiaryLength);
        uint256[] memory b = new uint256[](startDateLength);
        uint256[] memory c = new uint256[](vestingAmountLength);
        uint256[] memory d = new uint256[](durationLength);

        // expect next call to revert
        vm.expectRevert(
            abi.encodeWithSelector(
                VestingFactoryBeacon.InvalidPackageParams.selector
            )
        );

        // attempt to deploy vestingBase w/ params of differing lengths
        vm.prank(OPTIMISM_PDAO);
        factory.createVestingPackage({
            _beneficiary: a,
            _startDate: b,
            _vestingAmount: c,
            _duration: d
        });
    }

    function testCliffCountParamLengthsMustMatch() public {
        // setup for this test
        mintKwentaTo(OPTIMISM_PDAO, 1);
        increaseKwentaAllowanceFor(OPTIMISM_PDAO, address(factory), TEST_AMOUNT);

        // generate vestingBase data (beneficiary, startDate, vesting amount)
        address[] memory a = new address[](2);
        uint256[] memory b = new uint256[](2);
        uint256[] memory c = new uint256[](2);
        uint256[] memory d = new uint256[](3);

        // expect next call to revert
        vm.expectRevert(
            abi.encodeWithSelector(
                VestingFactoryBeacon.InvalidPackageParams.selector
            )
        );

        // attempt to deploy vestingBase w/ params of differing lengths
        vm.prank(OPTIMISM_PDAO);
        factory.createVestingPackage({
            _beneficiary: a,
            _startDate: b,
            _vestingAmount: c,
            _duration: d
        });
    }

    function testCreateMultiplePackages() public {
        // setup for this test
        mintKwentaTo(OPTIMISM_PDAO, TEST_AMOUNT);
        increaseKwentaAllowanceFor(OPTIMISM_PDAO, address(factory), TEST_AMOUNT);

        // generate vestingBase data (beneficiary, startDate, vesting amount)
        address[] memory a = new address[](4);
        a[0] = address(
            uint160(uint256(keccak256(abi.encodePacked(TEST_AMOUNT + 1))))
        );
        a[1] = address(
            uint160(uint256(keccak256(abi.encodePacked(TEST_AMOUNT + 2))))
        );
        a[2] = address(
            uint160(uint256(keccak256(abi.encodePacked(TEST_AMOUNT + 3))))
        );
        a[3] = address(
            uint160(uint256(keccak256(abi.encodePacked(TEST_AMOUNT + 4))))
        );
        uint256[] memory b = new uint256[](4);
        b[0] = block.timestamp + 1;
        b[1] = block.timestamp + 2;
        b[2] = block.timestamp + 3;
        b[3] = block.timestamp + 4;
        uint256[] memory c = new uint256[](4);
        c[0] = 1;
        c[1] = 2;
        c[2] = 3;
        c[3] = 4;
        uint256[] memory d = new uint256[](4);
        d[0] = 1;
        d[1] = 2;
        d[2] = 3;
        d[3] = 4;

        // deploy vestingBase(s)
        vm.prank(OPTIMISM_PDAO);
        factory.createVestingPackage({
            _beneficiary: a,
            _startDate: b,
            _vestingAmount: c,
            _duration: d
        });

        // ensure addresses are correct
        address predictedAddr;
        address actualAddr;
        for (uint256 i = 0; i < 4; i++) {
            predictedAddr = predictAddressForProxy(
                factory.nonce() - (1 + i),
                a[i],
                b[i],
                c[i],
                d[i]
            );
            actualAddr = factory.getVestingProxyAddresses(a[i])[0];
            assertEq(predictedAddr, actualAddr);
        }
    }

    /**
     * Ensure address prediction method works.
     * Below, calculate address the same way it is done
     * in VestingFactoryBeacon.sol and test the vestingBase it deploys matches
     * the address this test predicts
     */
    function testCreateVestingPackages(uint64 random) public {
        // setup for this test
        mintKwentaTo(OPTIMISM_PDAO, 1);
        increaseKwentaAllowanceFor(OPTIMISM_PDAO, address(factory), TEST_AMOUNT);

        // generate vestingBase data (beneficiary, startDate, vesting amount)
        address[] memory a = new address[](1);
        a[0] = address(
            uint160(uint256(keccak256(abi.encodePacked(uint256(random)))))
        );
        uint256[] memory b = new uint256[](1);
        b[0] = block.timestamp;
        uint256[] memory c = new uint256[](1);
        c[0] = 1; // small non-zero value
        uint256[] memory d = new uint256[](1);
        d[0] = ONE_YEAR;

        // predict address it will be deployed to internally
        address predictedAddr = predictAddressForProxy(
            factory.nonce(),
            a[0],
            b[0],
            c[0],
            d[0]
        );
        // deploy vestingBase with same params
        vm.prank(OPTIMISM_PDAO);
        factory.createVestingPackage({
            _beneficiary: a,
            _startDate: b,
            _vestingAmount: c,
            _duration: d
        });
        // fetch actual deployed address
        address actualAddr = factory.getVestingProxyAddresses(a[0])[0];
        // compare to what we expect
        assertEq(actualAddr, predictedAddr);
    }

    /*//////////////////////////////////////////////////////////////
                            BASE
    //////////////////////////////////////////////////////////////*/

    /**
     * INTERNALS
     */

    function testBaseOwnerSet() public {
        assertEq(vestingBase3.owner(), OPTIMISM_PDAO);
    }

    function testDuration() public {
        assertEq(ONE_YEAR, vestingBase3.duration());
    }

    function testBeneficiarySet() public {
        assertEq(OPTIMISM_EOA, vestingBase3.beneficiary());
    }

    /**
     * OPERATOR
     */

    function testApproveOperator() public {
        vm.expectEmit(true, true, true, true);
        emit OperatorApproved(address(vestingBase3), OPTIMISM_EOA, true);
        vm.prank(OPTIMISM_EOA);
        vestingBase3.approveOperator(OPTIMISM_EOA, true);
    }

    function testApproveOperatorFalse() public {
        vm.expectEmit(true, true, true, true);
        emit OperatorApproved(address(vestingBase3), OPTIMISM_EOA, false);
        vm.prank(OPTIMISM_EOA);
        vestingBase3.approveOperator(OPTIMISM_EOA, false);
    }

    function testApproveOperatorNotBeneficiary() public {
        vm.expectRevert(
            abi.encodeWithSelector(VestingBase3.NotBeneficiary.selector)
        );
        vm.prank(OPTIMISM_PDAO);
        vestingBase3.approveOperator(OPTIMISM_EOA, true);
    }

    /**
     * AUTH
     */

    function testOnlyBeneficiary_HarvestRewards() public {
        // expect next call to revert
        vm.expectRevert(
            abi.encodeWithSelector(VestingBase3.NotBeneficiary.selector)
        );

        // attempt to deploy vestingBase w/ params of differing lengths
        vestingBase3.harvestRewards();
    }

    function testOnlyBeneficiary_StakeEscrowed() public {
        // expect next call to revert
        vm.expectRevert(
            abi.encodeWithSelector(VestingBase3.NotBeneficiary.selector)
        );

        // attempt to deploy vestingBase3 w/ params of differing lengths
        vestingBase3.stakeEscrowed();
    }

    function testOnlyBeneficiary_VestEscrowed() public {
        // expect next call to revert
        vm.expectRevert(
            abi.encodeWithSelector(VestingBase3.NotBeneficiary.selector)
        );

        // attempt to deploy vestingBase3 w/ params of differing lengths
        vestingBase3.vestEscrowed(new uint256[](1), address(0));
    }

    function testOnlyBeneficiary_Vest() public {
        // expect next call to revert
        vm.expectRevert(
            abi.encodeWithSelector(VestingBase3.NotBeneficiary.selector)
        );

        // attempt to deploy vestingBase3 w/ params of differing lengths
        vestingBase3.vest(address(0));
    }

    function testOnlyOwner_ClawBackUnvestedKwenta() public {
        // expect next call to revert
        vm.expectRevert(bytes("UNAUTHORIZED"));

        // attempt to deploy vestingBase3 w/ params of differing lengths
        vm.prank(OPTIMISM_EOA);
        vestingBase3.initiateClawback();
    }

    /**
     * VIEWS
     */

    function testGetNonStakedEscrowAmount() public {
        assertEq(vestingBase3.getNonStakedEscrowAmount(), 0);
    }

    function testGetNonStakedEscrowAmountNonZero() public {
        // skip 5 weeks
        vm.warp(block.timestamp + 5 weeks);

        // claim staking rewards and move them to escrow
        vm.prank(OPTIMISM_EOA);
        vestingBase3.harvestRewards();

        assertGt(vestingBase3.getNonStakedEscrowAmount(), 0);
    }

    function testGetStakedAmounts() public {

        // skip 5 weeks
        vm.warp(block.timestamp + 5 weeks);

        // claim staking rewards and move them to escrow
        vm.prank(OPTIMISM_EOA);
        vestingBase3.harvestRewards();

        // vest
        vm.prank(OPTIMISM_EOA);
        vestingBase3.vest(OPTIMISM_EOA);

        uint unstakedEscrow = vestingBase3.getNonStakedEscrowAmount();
        uint stakedEscrow = vestingBase3.getStakedEscrowAmount();
        uint stakedNonEscrow = vestingBase3.getStakedNonEscrowAmount();
        uint totalStaked = vestingBase3.getTotalStaked();
        assertGt(unstakedEscrow, 0);
        assertEq(stakedEscrow, 0);
        assertEq(
            stakedNonEscrow,
            TEST_AMOUNT - ((TEST_AMOUNT * 5 weeks) / 52 weeks)
        );
        assertEq(
            totalStaked,
            TEST_AMOUNT - ((TEST_AMOUNT * 5 weeks) / 52 weeks)
        );
    }

    function testGetStakedAmounts2() public {
        // skip 5 weeks
        vm.warp(block.timestamp + 5 weeks);

        // claim staking rewards and move them to escrow
        vm.prank(OPTIMISM_EOA);
        vestingBase3.harvestRewards();

        // vest
        vm.prank(OPTIMISM_EOA);
        vestingBase3.vest(OPTIMISM_EOA);

        // skip 2 weeks
        vm.warp(block.timestamp + 2 weeks);

        // stake escrowed
        vm.prank(OPTIMISM_EOA);
        vestingBase3.stakeEscrowed();

        uint unstakedEscrow = vestingBase3.getNonStakedEscrowAmount();
        uint stakedEscrow = vestingBase3.getStakedEscrowAmount();
        uint stakedNonEscrow = vestingBase3.getStakedNonEscrowAmount();
        uint totalStaked = vestingBase3.getTotalStaked();
        assertEq(unstakedEscrow, 0);
        assertGt(stakedEscrow, 0);
        assertEq(
            stakedNonEscrow,
            TEST_AMOUNT - ((TEST_AMOUNT * 5 weeks) / 52 weeks)
        );
        assertGt(
            totalStaked,
            TEST_AMOUNT - ((TEST_AMOUNT * 5 weeks) / 52 weeks)
        );
    }

    /**
     * VEST/CLAWBACK LOGIC
     */

    function testVest() public {
        vm.warp(block.timestamp + 10 weeks);
        vm.prank(OPTIMISM_EOA);
        vestingBase3.vest(OPTIMISM_EOA);
        assertEq(kwenta.balanceOf(OPTIMISM_EOA), vestingBase3.amountClaimed());
    }

    function testVestFuzz(uint256 time) public {
        vm.assume(time > 0);
        vm.assume(time < ONE_YEAR);
        vm.warp(block.timestamp + time);
        /// @dev can vest but can't unstake less than 2 weeks
        /// because of stakingV2 requirement
        if (time < 2 weeks) {
            vm.expectRevert();
            vm.prank(OPTIMISM_EOA);
            vestingBase3.vest(OPTIMISM_EOA);
        } else {
            vm.prank(OPTIMISM_EOA);
            vestingBase3.vest(OPTIMISM_EOA);
            assertEq(kwenta.balanceOf(OPTIMISM_EOA), vestingBase3.amountClaimed());
        }
    }

    /// @notice vest multiple times during a package
    function testVestMultipleTimes() public {
        vm.warp(block.timestamp + 10 weeks);
        vm.prank(OPTIMISM_EOA);
        vestingBase3.vest(OPTIMISM_EOA);
        uint result = (TEST_AMOUNT * 10 weeks) / 52 weeks;
        uint balance = kwenta.balanceOf(OPTIMISM_EOA);
        assertEq(result, balance);

        vm.warp(block.timestamp + 10 weeks);
        vm.prank(OPTIMISM_EOA);
        vestingBase3.vest(OPTIMISM_EOA);
        uint result2 = (TEST_AMOUNT * 20 weeks) / 52 weeks;
        uint balance2 = kwenta.balanceOf(OPTIMISM_EOA);
        assertEq(result2, balance2);

        vm.warp(block.timestamp + 10 weeks);
        vm.prank(OPTIMISM_EOA);
        vestingBase3.vest(OPTIMISM_EOA);
        uint result3 = (TEST_AMOUNT * 30 weeks) / 52 weeks;
        uint balance3 = kwenta.balanceOf(OPTIMISM_EOA);
        assertEq(result3, balance3);
    }

    /// @notice vest after 2 weeks but the start date was 2 weeks before start
    /// @dev should be 4 weeks worth
    function testVestWithEarlyStartDate() public {
        // go forward an arbitrary amount
        vm.warp(block.timestamp + 6 weeks);

        deployVestingProxy({
            vestingAmount: TEST_AMOUNT,
            duration: 52 weeks,
            beneficiary: OPTIMISM_EOA,
            startDate: block.timestamp - 2 weeks
        });

        // warp past the staking unlock time
        vm.warp(block.timestamp + 2 weeks);
        vm.prank(OPTIMISM_EOA);
        vestingBase3.vest(OPTIMISM_EOA);
        uint result = (TEST_AMOUNT * 4 weeks) / 52 weeks;
        uint balance = kwenta.balanceOf(OPTIMISM_EOA);
        assertEq(result, balance);
    }

    /// @notice vest (almost) immediately but the start date was 52 weeks ago
    /// @dev whole pacakge should be ready for vest
    function testVestWholePackageWithEarlyStartDate() public {
        // go forward an arbitrary amount
        vm.warp(block.timestamp + 53 weeks);

        deployVestingProxy({
            vestingAmount: TEST_AMOUNT,
            duration: 52 weeks,
            beneficiary: OPTIMISM_EOA,
            startDate: block.timestamp - 52 weeks
        });

        // warp past the staking unlock time
        vm.warp(block.timestamp + 2 weeks);
        vm.prank(OPTIMISM_EOA);
        vestingBase3.vest(OPTIMISM_EOA);
        uint result = TEST_AMOUNT;
        uint balance = kwenta.balanceOf(OPTIMISM_EOA);
        assertEq(result, balance);
    }

    /// @notice vest immediately but the start date was in the past (fuzzed)
    /// @dev should be fuzzed amount of tokens + 2 week unstaking cooldown
    function testFuzzVestWithEarlyStartDate(uint startedEarlyBy) public {
        /// @dev cant be more than 52 weeks total
        vm.assume(startedEarlyBy < 50 weeks);

        // go forward an arbitrary amount (enough to reverse)
        vm.warp(block.timestamp + startedEarlyBy + 1 weeks);

        deployVestingProxy({
            vestingAmount: TEST_AMOUNT,
            duration: 52 weeks,
            beneficiary: OPTIMISM_EOA,
            startDate: block.timestamp - startedEarlyBy
        });

        // warp past the staking unlock time
        vm.warp(block.timestamp + 2 weeks);
        vm.prank(OPTIMISM_EOA);
        vestingBase3.vest(OPTIMISM_EOA);
        uint result = (TEST_AMOUNT * (startedEarlyBy + 2 weeks)) / 52 weeks;
        uint balance = kwenta.balanceOf(OPTIMISM_EOA);
        assertEq(result, balance);
    }

    function testTransferBeneficiaryOwnershipTo() public {
        assertEq(OPTIMISM_EOA, vestingBase3.beneficiary());
        vm.prank(OPTIMISM_EOA);
        vestingBase3.transferBeneficiaryOwnershipTo(OPTIMISM_PDAO);
        assertEq(OPTIMISM_PDAO, vestingBase3.beneficiary());
    }

    function testClawBackUnvestedKwenta() public {
        vm.prank(OPTIMISM_PDAO);
        vm.warp(block.timestamp + 2 weeks);
        vestingBase3.initiateClawback();
        assertEq(
            vestingBase3.amountClawedBack(),
            TEST_AMOUNT - ((TEST_AMOUNT * 2 weeks) / ONE_YEAR)
        );
    }

    function testClawBackUnvestedKwentaFuzz(uint time) public {
        vm.prank(OPTIMISM_PDAO);
        /// @dev can vest but can't unstake less than 2 weeks
        /// because of stakingV2 requirement
        vm.assume(time > 2 weeks);
        vm.assume(time < 52 weeks);
        vm.warp(block.timestamp + time);
        vestingBase3.initiateClawback();
        assertEq(
            vestingBase3.amountClawedBack(),
            TEST_AMOUNT - ((TEST_AMOUNT * time) / ONE_YEAR)
        );
    }

    function testTryToVestAfterClawBackFuzz(uint time) public {
        vm.prank(OPTIMISM_PDAO);
        /// @dev can vest but can't unstake less than 2 weeks
        /// because of stakingV2 requirement
        vm.assume(time > 2 weeks);
        vm.assume(time < 52 weeks);
        vm.warp(block.timestamp + time);
        vestingBase3.initiateClawback();
        assertEq(
            vestingBase3.amountClawedBack(),
            TEST_AMOUNT - ((TEST_AMOUNT * time) / ONE_YEAR)
        );

        // cc vests whats left
        vm.prank(OPTIMISM_EOA);
        vestingBase3.vest(OPTIMISM_EOA);
        assertEq(kwenta.balanceOf(OPTIMISM_EOA), vestingBase3.amountClaimed());
    }

    /// @notice claw back when everything has been released - fail
    function testClawBackAllTokensReleased() public {
        vm.warp(block.timestamp + 52 weeks);
        vm.expectRevert(
            abi.encodeWithSelector(VestingBase3.AllTokensEligible.selector)
        );
        vm.prank(OPTIMISM_PDAO);
        vestingBase3.initiateClawback();
    }

    /// @notice vest immediately after another vest - should fail
    function testCannotVestTwiceInSameSecond() public {
        vm.warp(block.timestamp + 20 weeks);
        vm.prank(OPTIMISM_EOA);
        vestingBase3.vest(OPTIMISM_EOA);
        vm.expectRevert(
            abi.encodeWithSelector(VestingBase3.NoEligibleTokens.selector)
        );
        vm.prank(OPTIMISM_EOA);
        vestingBase3.vest(OPTIMISM_EOA);
    }

    /// @notice claw back twice - fail
    function testCannotClawBackTwice() public {
        vm.warp(block.timestamp + 20 weeks);
        vm.prank(OPTIMISM_PDAO);
        vestingBase3.initiateClawback();
        vm.expectRevert(
            abi.encodeWithSelector(VestingBase3.CanOnlyClawBackOnce.selector)
        );
        vm.prank(OPTIMISM_PDAO);
        vestingBase3.initiateClawback();
    }

    /**
     * SCENARIOS
     * @dev following show scenarios where
     * (1) cc has vested cliffs
     * (2) more time passes
     * (3) owner claws back all un-passed cliffs
     * (4) more time passes
     * (4) cc vests cliffs which became eligible on step (2) but not clawed back in step (3)
     */

    function testVestClawBackScenario_1() public {
        deployVestingProxy({
            vestingAmount: TEST_AMOUNT,
            duration: 8 weeks,
            beneficiary: OPTIMISM_EOA,
            startDate: block.timestamp
        });

        // skip 2 weeks
        vm.warp(block.timestamp + 2 weeks);

        // cc vests 2 weeks
        vm.prank(OPTIMISM_EOA);
        vestingBase3.vest(OPTIMISM_EOA);

        // skip 2 weeks (4 passed in total)
        vm.warp(block.timestamp + 2 weeks);

        // owner claws back remaining week(s)
        vm.prank(OPTIMISM_PDAO);
        vestingBase3.initiateClawback();

        // skip to a "far" weeks worth of time
        vm.warp(block.timestamp + ONE_YEAR);

        // cc vests 2 available weeks (4 were released total)
        vm.prank(OPTIMISM_EOA);
        vestingBase3.vest(OPTIMISM_EOA);

        // assert amounts vested are correct
        assertEq(
            vestingBase3.amountClawedBack(),
            (TEST_AMOUNT * 4 weeks) / 8 weeks
        );
        assertEq(kwenta.balanceOf(OPTIMISM_EOA), (TEST_AMOUNT * 4 weeks) / 8 weeks);
    }

    function testVestClawBackScenario_2() public {
        deployVestingProxy({
            vestingAmount: TEST_AMOUNT,
            duration: 5 weeks,
            beneficiary: OPTIMISM_EOA,
            startDate: block.timestamp
        });

        // skip 3 weeks
        vm.warp(block.timestamp + 3 weeks);

        // cc vests 3 weeks
        vm.prank(OPTIMISM_EOA);
        vestingBase3.vest(OPTIMISM_EOA);

        // skip 1 week
        vm.warp(block.timestamp + 1 weeks);

        // owner claws back remaining week(s)
        vm.prank(OPTIMISM_PDAO);
        vestingBase3.initiateClawback();

        // skip to a "far" weeks worth of time
        vm.warp(block.timestamp + ONE_YEAR);

        // cc vests eligible weeks (1 weeks) (4 total weeks released at this point)
        vm.prank(OPTIMISM_EOA);
        vestingBase3.vest(OPTIMISM_EOA);

        // assert amounts vested are correct
        assertEq(
            vestingBase3.amountClawedBack(),
            (TEST_AMOUNT * 1 weeks) / 5 weeks
        );
        assertEq(kwenta.balanceOf(OPTIMISM_EOA), (TEST_AMOUNT * 4 weeks) / 5 weeks);
    }

    /**
     * HARVEST/TRANSFER/STAKE/VEST ESCROWED
     */

    function testGetStakedAmount() public {
        assertEq(
            TEST_AMOUNT,
            IStakingRewardsV2(OPTIMISM_STAKING_REWARDS_V2).balanceOf(
                address(vestingBase3)
            )
        );
    }

    function testHarvestRewards() public {
        // skip 5 weeks
        vm.warp(block.timestamp + 5 weeks);

        // claim staking rewards and move them to escrow
        uint256 preEscrowBal = kwenta.balanceOf(OPTIMISM_REWARD_ESCROW_V2);
        vm.prank(OPTIMISM_EOA);
        vestingBase3.harvestRewards();
        uint256 postEscrowBal = kwenta.balanceOf(OPTIMISM_REWARD_ESCROW_V2);

        // expect increase (postEscrowBal > preEscrowBal)
        assertGt(postEscrowBal, preEscrowBal);
    }

    function testTransferAccruedRewards() public {
        // get vesting id
        IRewardEscrowV2 escrow = IRewardEscrowV2(OPTIMISM_REWARD_ESCROW_V2);
        uint256 id = rewardEscrowV2.nextEntryId();
        uint256[] memory entryIDs = new uint256[](1);
        entryIDs[0] = id;

        // skip 5 weeks
        vm.warp(block.timestamp + 5 weeks);

        vm.prank(OPTIMISM_EOA);
        vestingBase3.harvestRewards();

        // transfer to DAO
        vm.prank(OPTIMISM_EOA);
        vestingBase3.transferAccruedRewards(entryIDs, OPTIMISM_PDAO);

        //make sure EOA can't vest now
        uint256 preEOABal = kwenta.balanceOf(OPTIMISM_EOA);
        vm.prank(OPTIMISM_EOA);
        vestingBase3.vestEscrowed(entryIDs, OPTIMISM_EOA);
        uint256 postEOABal = kwenta.balanceOf(OPTIMISM_EOA);
        // expect no change (postEOABal = preEOABal)
        assertEq(postEOABal, preEOABal);

        //make sure DAO can vest
        uint256 preDAOBal = kwenta.balanceOf(OPTIMISM_PDAO);
        vm.prank(OPTIMISM_PDAO);
        escrow.vest(entryIDs);
        uint256 postDAOBal = kwenta.balanceOf(OPTIMISM_PDAO);
        // expect increase (postDAOBal > preDAOBal)
        assertGt(postDAOBal, preDAOBal);
    }

    function testCompoundRewards() public {
        // skip 5 weeks
        vm.warp(block.timestamp + 5 weeks);

        // compound rewards (harvest and stake)
        uint256 preStakedBal = IStakingRewardsV2(OPTIMISM_STAKING_REWARDS_V2)
            .balanceOf(address(vestingBase3));
        vm.prank(OPTIMISM_EOA);
        vestingBase3.compoundRewards();
        uint256 postStakedBal = IStakingRewardsV2(OPTIMISM_STAKING_REWARDS_V2)
            .balanceOf(address(vestingBase3));

        // expect increase (postStakedBal > preStakedBal)
        assertGt(postStakedBal, preStakedBal);
    }

    function testStakeEscrowed() public {

        // skip 5 weeks
        vm.warp(block.timestamp + 5 weeks);

        // claim staking rewards and move them to escrow
        vm.prank(OPTIMISM_EOA);
        vestingBase3.harvestRewards();

        // stake rewards that were escrowed above
        uint256 preStakedBal = IStakingRewardsV2(OPTIMISM_STAKING_REWARDS_V2)
            .balanceOf(address(vestingBase3));
        vm.prank(OPTIMISM_EOA);
        vestingBase3.stakeEscrowed();
        uint256 postStakedBal = IStakingRewardsV2(OPTIMISM_STAKING_REWARDS_V2)
            .balanceOf(address(vestingBase3));

        // expect increase (postStakedBal > preStakedBal)
        assertGt(postStakedBal, preStakedBal);
    }

    function testVestEscrowed() public {
        // get vesting id
        uint256 id = rewardEscrowV2.nextEntryId();
        uint256[] memory entryIDs = new uint256[](1);
        entryIDs[0] = id;

        // skip 5 weeks
        vm.warp(block.timestamp + 5 weeks);

        // claim staking rewards and move them to escrow
        vm.prank(OPTIMISM_EOA);
        vestingBase3.harvestRewards();

        // vest rewards that were escrowed above
        uint256 preEOABal = kwenta.balanceOf(OPTIMISM_EOA);
        vm.prank(OPTIMISM_EOA);
        vestingBase3.vestEscrowed(entryIDs, OPTIMISM_EOA);
        uint256 postEOABal = kwenta.balanceOf(OPTIMISM_EOA);

        // expect increase (postEOABal > preEOABal)
        assertGt(postEOABal, preEOABal);
    }

    function testVestEscrowedFuzz(uint time, uint time2) public {
        // get vesting id
        uint256 id = rewardEscrowV2.nextEntryId();
        uint256[] memory entryIDs = new uint256[](1);
        entryIDs[0] = id;

        // skip 2 weeks to get past cooldown
        vm.warp(block.timestamp + 2 weeks);

        // skip to random time to harvest rewards
        /// @dev 52 weeks is arbitrary to stop overflow
        vm.assume(time < 52 weeks);
        vm.warp(block.timestamp + time);

        // claim staking rewards and move them to escrow
        vm.prank(OPTIMISM_EOA);
        vestingBase3.harvestRewards();

        // skip to random time to vest rewards
        /// @dev 52 weeks is arbitrary to stop overflow
        vm.assume(time2 < 52 weeks);
        vm.warp(block.timestamp + time2);

        // vest rewards that were escrowed above
        uint256 preEOABal = kwenta.balanceOf(OPTIMISM_EOA);
        vm.prank(OPTIMISM_EOA);
        vestingBase3.vestEscrowed(entryIDs, OPTIMISM_EOA);
        uint256 postEOABal = kwenta.balanceOf(OPTIMISM_EOA);

        // expect increase (postEOABal > preEOABal)
        assertGt(postEOABal, preEOABal);
    }

    function testCannotCallVestAfterStakeEscrowed() public {
        // skip 2 weeks
        vm.warp(block.timestamp + 2 weeks);

        // cc vests 2 weeks
        vm.prank(OPTIMISM_EOA);
        vestingBase3.vest(OPTIMISM_EOA);

        // claim staking rewards and move them to escrow
        vm.prank(OPTIMISM_EOA);
        vestingBase3.harvestRewards();

        // stake rewards that were escrowed above
        vm.prank(OPTIMISM_EOA);
        vestingBase3.stakeEscrowed();

        // try to vest again
        vm.expectRevert(
            abi.encodeWithSelector(VestingBase3.NoEligibleTokens.selector)
        );
        vm.prank(OPTIMISM_EOA);
        vestingBase3.vest(OPTIMISM_EOA);
    }

    function testStakeEscrowedDoesNotImpactVest() public {
        // skip 2 weeks
        vm.warp(block.timestamp + 2 weeks);

        // claim staking rewards and move them to escrow
        vm.prank(OPTIMISM_EOA);
        vestingBase3.harvestRewards();

        // stake rewards that were escrowed above
        vm.prank(OPTIMISM_EOA);
        vestingBase3.stakeEscrowed();

        // skip 2 weeks
        vm.warp(block.timestamp + 2 weeks);

        // cc vests 2 weeks
        vm.prank(OPTIMISM_EOA);
        vestingBase3.vest(OPTIMISM_EOA);

        // skip 2 more weeks
        vm.warp(block.timestamp + 2 weeks);

        // cc vests 4 more weeks (total of 6 weeks released now)
        vm.prank(OPTIMISM_EOA);
        vestingBase3.vest(OPTIMISM_EOA);

        // EOA should only have 6 weeks of token
        assertEq(kwenta.balanceOf(OPTIMISM_EOA), (6 weeks * TEST_AMOUNT) / 52 weeks);

        // EOA should have more than remaining week(s) of token staked
        // due to staking the escrowed rewards
        assertGt(
            IStakingRewardsV2(OPTIMISM_STAKING_REWARDS_V2).balanceOf(
                address(vestingBase3)
            ),
            ((46 weeks * TEST_AMOUNT) / 52 weeks)
        );
    }

    /*//////////////////////////////////////////////////////////////
                            UTILS
    //////////////////////////////////////////////////////////////*/

    function mintKwentaTo(address dest, uint256 amount) public {
        vm.prank(OPTIMISM_TREASURY_DAO);
        kwenta.transfer(dest, amount);
    }

    function increaseKwentaAllowanceFor(
        address _owner,
        address _dest,
        uint256 _amount
    ) public {
        vm.prank(_owner);
        kwenta.approve(_dest, _amount);
    }

    function predictAddressForProxy(
        uint256 salt,
        address beneficiary,
        uint256 startDate,
        uint256 vestingAmount,
        uint256 duration
    ) public view returns (address) {
        // bytecode of vestingBase to be deployed
        bytes memory baseBytes = abi.encodePacked(
            type(BeaconProxy).creationCode,
            abi.encode(
                address(factory),
                abi.encodeWithSelector(
                    VestingBase3(address(0)).initialize.selector,
                    OPTIMISM_PDAO,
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
                address(factory), // address of factory contract
                salt + 1, // salt
                keccak256(baseBytes) // bytecode of contract to be deployed
            )
        );

        // Cast last 20 bytes of hash to address
        return address(uint160(uint256(hash)));
    }

    function deployVestingProxy(
        uint256 vestingAmount,
        uint256 duration,
        address beneficiary,
        uint256 startDate
    ) internal {
        // attach kwenta to correct address
        kwenta = Kwenta(OPTIMISM_KWENTA);

        // mint kwenta to DAO
        mintKwentaTo(OPTIMISM_PDAO, vestingAmount);

        // deploy vestingBase implementation
        vestingBaseImplementation = new VestingBase3({
            _stakingRewards: address(OPTIMISM_STAKING_REWARDS_V2),
            _rewardEscrow: address(OPTIMISM_REWARD_ESCROW_V2),
            _kwenta: OPTIMISM_KWENTA
        });

        // deploy factory
        vm.prank(OPTIMISM_PDAO);
        factory = new VestingFactoryBeacon({
            _kwenta: OPTIMISM_KWENTA,
            _adminDAO: OPTIMISM_PDAO,
            _stakingRewards: address(OPTIMISM_STAKING_REWARDS_V2),
            _rewardEscrow: address(OPTIMISM_REWARD_ESCROW_V2),
            _implementation: address(vestingBaseImplementation)
        });

        // approve factory to spend kwenta
        increaseKwentaAllowanceFor(OPTIMISM_PDAO, address(factory), vestingAmount);

        // generate vestingBase data (beneficiary, startDate, vesting amount)
        address[] memory a = new address[](1);
        a[0] = beneficiary;
        uint256[] memory b = new uint256[](1);
        b[0] = startDate;
        uint256[] memory c = new uint256[](1);
        c[0] = vestingAmount;
        uint256[] memory d = new uint256[](1);
        d[0] = duration;

        // deploy vestingBase
        vm.prank(OPTIMISM_PDAO);
        factory.createVestingPackage({
            _beneficiary: a,
            _startDate: b,
            _vestingAmount: c,
            _duration: d
        });

        // set vestingBase internally
        vestingBase3 = VestingBase3(factory.getVestingProxyAddresses(OPTIMISM_EOA)[0]);
    }
}
