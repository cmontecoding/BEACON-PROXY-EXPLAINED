// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.18;

import "forge-std/Test.sol";
import {VestingBase2} from "../src/VestingBase2.sol";
import {VestingFactory} from "../src/VestingFactory.sol";
import {RewardEscrow} from "@kwenta-token/RewardEscrow.sol";
import {IStakingRewards} from "@kwenta-token/interfaces/IStakingRewards.sol";
import {Kwenta} from "@kwenta-token/Kwenta.sol";

address constant KWENTA = 0x920Cf626a271321C151D027030D5d08aF699456b;
address constant STAKING_REWARDS = 0x6e56A5D49F775BA08041e28030bc7826b13489e0;
address constant REWARD_ESCROW = 0x1066A8eB3d90Af0Ad3F89839b974658577e75BE2;
address constant SUPPLY_SCHEDULE = 0x3e8b82326Ff5f2f10da8CEa117bD44343ccb9c26;
address constant DAO = 0xc625F59d51ecDff57FEFE535C80d318CA42A0Ec4;
address constant EOA = 0x42f9134E9d3Bf7eEE1f8A5Ac2a4328B059E7468c;
uint256 constant TEST_AMOUNT = 10_000 ether;
uint256 constant SIX_MONTHS = 180 days;

// BLOCK_NUMBER corresponds to Jan-04-2023 08:36:29 PM +UTC
uint256 constant BLOCK_NUMBER = 60_242_268;

contract VestingTest is Test {
    // contracts
    VestingFactory public factory;
    VestingBase2 public base;
    Kwenta public kwenta;

    // events we test for
    event PackageCreated(
        address indexed vestingBaseAddress, address indexed beneficiary
    );

    /*//////////////////////////////////////////////////////////////
                            SETUP
    //////////////////////////////////////////////////////////////*/

    function setUp() public {
        vm.rollFork(BLOCK_NUMBER);
        deployVestingbase({
            vestingAmount: TEST_AMOUNT,
            cliffCount: 4,
            beneficiary: EOA,
            startDate: block.timestamp
        });
    }

    /*//////////////////////////////////////////////////////////////
                            FACTORY
    //////////////////////////////////////////////////////////////*/

    function testFactoryOwnerSet() public {
        assertEq(factory.owner(), DAO);
    }

    function testPackageCreatedEvent() public {
        // setup for this test
        mintKwentaTo(DAO, 1);
        increaseKwentaAllowanceFor(DAO, address(factory), TEST_AMOUNT);

        // generate base data (beneficiary, startDate, vesting amount)
        address[] memory a = new address[](1);
        a[0] = DAO;
        uint256[] memory b = new uint256[](1);
        b[0] = block.timestamp;
        uint256[] memory c = new uint256[](1);
        c[0] = 1; // small non-zero value
        uint256[] memory d = new uint256[](1);
        d[0] = 4;

        // Check topic 1 and topic 2, but do not check data
        vm.expectEmit(true, true, false, false);
        // The event we expect
        emit PackageCreated(
            predictAddressForBase(factory.nonce(), a[0], b[0], c[0], d[0]), a[0]
            );

        // deploy base
        vm.prank(DAO);
        factory.createVestingPackage({
            _beneficiary: a,
            _startDate: b,
            _vestingAmount: c,
            _cliffCount: d
        });
    }

    function testCanCreateTwoPackagesForSameAddress() public {
        // setup for this test
        mintKwentaTo(DAO, 2);
        increaseKwentaAllowanceFor(DAO, address(factory), TEST_AMOUNT);

        // generate base data (beneficiary, startDate, vesting amount)
        address[] memory a = new address[](1);
        a[0] = address(
            uint160(uint256(keccak256(abi.encodePacked(TEST_AMOUNT / 1)))) // random data
        );
        uint256[] memory b = new uint256[](1);
        b[0] = block.timestamp;
        uint256[] memory c = new uint256[](1);
        c[0] = 1; // small non-zero value
        uint256[] memory d = new uint256[](1);
        d[0] = 4;

        // deploy base
        vm.prank(DAO);
        factory.createVestingPackage({
            _beneficiary: a,
            _startDate: b,
            _vestingAmount: c,
            _cliffCount: d
        });

        // deploy another base w/ same params
        vm.prank(DAO);
        factory.createVestingPackage({
            _beneficiary: a,
            _startDate: b,
            _vestingAmount: c,
            _cliffCount: d
        });

        address[] memory bases = factory.getVestingBaseAddresses(a[0]);
        assert(bases.length == 2);
        assert(bases[0] != bases[1]);
        assertEq(
            predictAddressForBase(factory.nonce() - 2, a[0], b[0], c[0], d[0]),
            bases[0]
        );
        assertEq(
            predictAddressForBase(factory.nonce() - 1, a[0], b[0], c[0], d[0]),
            bases[1]
        );
    }

    function testCannotPassEmptyParams() public {
        // setup for this test
        mintKwentaTo(DAO, 1);
        increaseKwentaAllowanceFor(DAO, address(factory), TEST_AMOUNT);

        // generate base data (beneficiary, startDate, vesting amount, cliff count)
        address[] memory a;
        uint256[] memory b;
        uint256[] memory c;
        uint256[] memory d;

        // expect next call to revert
        vm.expectRevert(
            abi.encodeWithSelector(VestingFactory.NoPackagesSpecified.selector)
        );

        // attempt to deploy base w/ empty params
        vm.prank(DAO);
        factory.createVestingPackage({
            _beneficiary: a,
            _startDate: b,
            _vestingAmount: c,
            _cliffCount: d
        });
    }

    function testParamLengthsMustMatch() public {
        // setup for this test
        mintKwentaTo(DAO, 1);
        increaseKwentaAllowanceFor(DAO, address(factory), TEST_AMOUNT);

        // generate base data (beneficiary, startDate, vesting amount)
        address[] memory a = new address[](2);
        uint256[] memory b = new uint256[](3);
        uint256[] memory c = new uint256[](4);
        uint256[] memory d = new uint256[](5);

        // expect next call to revert
        vm.expectRevert(
            abi.encodeWithSelector(VestingFactory.InvalidPackageParams.selector)
        );

        // attempt to deploy base w/ params of differing lengths
        vm.prank(DAO);
        factory.createVestingPackage({
            _beneficiary: a,
            _startDate: b,
            _vestingAmount: c,
            _cliffCount: d
        });
    }

    function testParamLengthsMustMatchFuzz(
        uint8 beneficiaryLength,
        uint8 startDateLength,
        uint8 vestingAmountLength,
        uint8 cliffCountLength
    ) public {
        // All lengths must be > 0 or NoPackagesSpecified error is thrown
        vm.assume(beneficiaryLength > 0);
        vm.assume(startDateLength > 0);
        vm.assume(vestingAmountLength > 0);
        vm.assume(cliffCountLength > 0);

        // Ensure that all the lengths are not the same
        bool allSameLength = beneficiaryLength == startDateLength &&
            startDateLength == vestingAmountLength &&
            vestingAmountLength == cliffCountLength;
        vm.assume(!allSameLength);

        // setup for this test
        mintKwentaTo(DAO, 1);
        increaseKwentaAllowanceFor(DAO, address(factory), TEST_AMOUNT);

        // generate base data (beneficiary, startDate, vesting amount)
        address[] memory a = new address[](beneficiaryLength);
        uint256[] memory b = new uint256[](startDateLength);
        uint256[] memory c = new uint256[](vestingAmountLength);
        uint256[] memory d = new uint256[](cliffCountLength);

        // expect next call to revert
        vm.expectRevert(
            abi.encodeWithSelector(VestingFactory.InvalidPackageParams.selector)
        );

        // attempt to deploy base w/ params of differing lengths
        vm.prank(DAO);
        factory.createVestingPackage({
            _beneficiary: a,
            _startDate: b,
            _vestingAmount: c,
            _cliffCount: d
        });
    }

    function testCliffCountParamLengthsMustMatch() public {
        // setup for this test
        mintKwentaTo(DAO, 1);
        increaseKwentaAllowanceFor(DAO, address(factory), TEST_AMOUNT);

        // generate base data (beneficiary, startDate, vesting amount)
        address[] memory a = new address[](2);
        uint256[] memory b = new uint256[](2);
        uint256[] memory c = new uint256[](2);
        uint256[] memory d = new uint256[](3);

        // expect next call to revert
        vm.expectRevert(
            abi.encodeWithSelector(VestingFactory.InvalidPackageParams.selector)
        );

        // attempt to deploy base w/ params of differing lengths
        vm.prank(DAO);
        factory.createVestingPackage({
            _beneficiary: a,
            _startDate: b,
            _vestingAmount: c,
            _cliffCount: d
        });
    }

    function testCreateMultiplePackages() public {
        // setup for this test
        mintKwentaTo(DAO, TEST_AMOUNT);
        increaseKwentaAllowanceFor(DAO, address(factory), TEST_AMOUNT);

        // generate base data (beneficiary, startDate, vesting amount)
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

        // deploy base(s)
        vm.prank(DAO);
        factory.createVestingPackage({
            _beneficiary: a,
            _startDate: b,
            _vestingAmount: c,
            _cliffCount: d
        });

        // ensure addresses are correct
        address predictedAddr;
        address actualAddr;
        for (uint256 i = 0; i < 4; i++) {
            predictedAddr = predictAddressForBase(
                factory.nonce() - (1 + i), a[i], b[i], c[i], d[i]
            );
            actualAddr = factory.getVestingBaseAddresses(a[i])[0];
            assertEq(predictedAddr, actualAddr);
        }
    }

    /**
     * Ensure address prediction method works.
     * Below, calculate address the same way it is done
     * in VestingFactory.sol and test the base it deploys matches
     * the address this test predicts
     */
    function testCreateVestingPackages(uint64 random) public {
        // setup for this test
        mintKwentaTo(DAO, 1);
        increaseKwentaAllowanceFor(DAO, address(factory), TEST_AMOUNT);

        // generate base data (beneficiary, startDate, vesting amount)
        address[] memory a = new address[](1);
        a[0] = address(
            uint160(uint256(keccak256(abi.encodePacked(uint256(random)))))
        );
        uint256[] memory b = new uint256[](1);
        b[0] = block.timestamp;
        uint256[] memory c = new uint256[](1);
        c[0] = 1; // small non-zero value
        uint256[] memory d = new uint256[](1);
        d[0] = 8;

        // predict address it will be deployed to internally
        address predictedAddr =
            predictAddressForBase(factory.nonce(), a[0], b[0], c[0], d[0]);
        // deploy base with same params
        vm.prank(DAO);
        factory.createVestingPackage({
            _beneficiary: a,
            _startDate: b,
            _vestingAmount: c,
            _cliffCount: d
        });
        // fetch actual deployed address
        address actualAddr = factory.getVestingBaseAddresses(a[0])[0];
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
        assertEq(base.owner(), DAO);
    }

    function testCliffAmount() public {
        assertEq(TEST_AMOUNT / base.cliffCount(), base.cliffAmount());
    }

    function testBeneficiarySet() public {
        assertEq(EOA, base.beneficiary());
    }

    /**
     * AUTH
     */

    function testOnlyBeneficiary_HarvestRewards() public {
        // expect next call to revert
        vm.expectRevert(
            abi.encodeWithSelector(VestingBase2.NotBeneficiary.selector)
        );

        // attempt to deploy base w/ params of differing lengths
        base.harvestRewards();
    }

    function testOnlyBeneficiary_StakeEscrowed() public {
        // expect next call to revert
        vm.expectRevert(
            abi.encodeWithSelector(VestingBase2.NotBeneficiary.selector)
        );

        // attempt to deploy base w/ params of differing lengths
        base.stakeEscrowed();
    }

    function testOnlyBeneficiary_VestEscrowed() public {
        // expect next call to revert
        vm.expectRevert(
            abi.encodeWithSelector(VestingBase2.NotBeneficiary.selector)
        );

        // attempt to deploy base w/ params of differing lengths
        base.vestEscrowed(new uint256[](1), address(0));
    }

    function testOnlyBeneficiary_Vest() public {
        // expect next call to revert
        vm.expectRevert(
            abi.encodeWithSelector(VestingBase2.NotBeneficiary.selector)
        );

        // attempt to deploy base w/ params of differing lengths
        base.vest(address(0));
    }

    function testOnlyOwner_ClawBackUnvestedKwenta() public {
        // expect next call to revert
        vm.expectRevert(bytes("UNAUTHORIZED"));

        // attempt to deploy base w/ params of differing lengths
        vm.prank(EOA);
        base.clawBackUnvestedKwenta();
    }

    /**
     * VIEWS
     */

    function testNoCliffsHavePassed() public {
        assertEq(0, base.getNumberOfCliffDatesPassed());
    }

    function testCliffsHavePassed(uint32 x) public {
        vm.warp(block.timestamp + uint256(x));
        uint256 cliffsPassed = x / SIX_MONTHS > base.cliffCount()
            ? base.cliffCount()
            : x / SIX_MONTHS;
        assertEq(cliffsPassed, base.getNumberOfCliffDatesPassed());
    }

    function testGetLastCliffPassedWhenNoneHave() public {
        assertEq(block.timestamp, base.getLastVestingCliffDate());
    }

    function testGetLastCliffPassed(uint32 x) public {
        uint256 startDate = block.timestamp;
        vm.warp(startDate + uint256(x));
        uint256 cliffsPassed = x / SIX_MONTHS > base.cliffCount()
            ? base.cliffCount()
            : x / SIX_MONTHS;
        assertEq(
            startDate + (cliffsPassed * SIX_MONTHS),
            base.getLastVestingCliffDate()
        );
    }

    function testGetNonStakedEscrowAmount() public {
        assertEq(base.getNonStakedEscrowAmount(), 0);
    }

    function testGetNumberAndValueOfEligibleCliffs() public {
        (uint256 count, uint256 amount) =
            base.getNumberAndValueOfEligibleCliffs();
        assertEq(count, 0);
        assertEq(amount, 0);
    }

    /**
     * VEST/CLAWBACK LOGIC
     */

    function testVest() public {
        vm.warp(block.timestamp + SIX_MONTHS);
        vm.prank(EOA);
        base.vest(EOA);
        assertEq(
            kwenta.balanceOf(EOA),
            base.getNumberOfCliffDatesPassed()
                * (TEST_AMOUNT / base.cliffCount())
        );
    }

    function testVestFuzz(uint32 x) public {
        vm.warp(block.timestamp + uint256(x));

        if (x < SIX_MONTHS) {
            // expect next call to revert
            vm.expectRevert(
                abi.encodeWithSelector(VestingBase2.NoEligibleCliffs.selector)
            );
            vm.prank(EOA);
            base.vest(EOA);
        } else {
            vm.prank(EOA);
            base.vest(EOA);
            assertEq(
                kwenta.balanceOf(EOA),
                base.getNumberOfCliffDatesPassed()
                    * (TEST_AMOUNT / base.cliffCount())
            );
        }
    }

    function testVestMultipleTimes() public {
        uint256 cliffCount = base.cliffCount();
        for (uint256 i = 0; i < cliffCount; i++) {
            vm.warp(block.timestamp + SIX_MONTHS);
            vm.prank(EOA);
            base.vest(EOA);
        }

        assertEq(
            kwenta.balanceOf(EOA),
            base.getNumberOfCliffDatesPassed()
                * (TEST_AMOUNT / base.cliffCount())
        );
    }

    function testTransferBeneficiaryOwnershipTo() public {
        assertEq(EOA, base.beneficiary());
        vm.prank(EOA);
        base.transferBeneficiaryOwnershipTo(DAO);
        assertEq(DAO, base.beneficiary());
    }

    function testClawBackUnvestedKwenta() public {
        vm.prank(DAO);
        base.clawBackUnvestedKwenta();
        assertEq(
            kwenta.balanceOf(DAO),
            (base.cliffCount() - base.getNumberOfCliffDatesPassed())
                * (TEST_AMOUNT / base.cliffCount())
        );
    }

    function testClawBackUnvestedKwentaFuzz(uint32 x) public {
        vm.warp(block.timestamp + uint256(x));

        if (x >= SIX_MONTHS * base.cliffCount()) {
            // expect next call to revert
            vm.expectRevert(
                abi.encodeWithSelector(VestingBase2.AllCliffsEligible.selector)
            );
            vm.prank(DAO);
            base.clawBackUnvestedKwenta();
        } else {
            vm.prank(DAO);
            base.clawBackUnvestedKwenta();
            assertEq(
                kwenta.balanceOf(DAO),
                (base.cliffCount() - base.getNumberOfCliffDatesPassed())
                    * (TEST_AMOUNT / base.cliffCount())
            );
        }
    }

    function testClawBackAndVest(uint8 i) public {
        // ensure i = [1, base.cliffCount()]
        i = uint8((uint256(i) % base.cliffCount()) + 1);

        // skip so i cliff(s) is/are eligible
        vm.warp(block.timestamp + (SIX_MONTHS * i));

        // owner claw back all available cliffs
        if (i == base.cliffCount()) {
            // expect next call to revert
            vm.expectRevert(
                abi.encodeWithSelector(VestingBase2.AllCliffsEligible.selector)
            );
            vm.prank(DAO);
            base.clawBackUnvestedKwenta();
        } else {
            vm.prank(DAO);
            base.clawBackUnvestedKwenta();
        }

        // cc vests all available cliffs (i)
        vm.prank(EOA);
        base.vest(EOA);

        // assert amounts vested are correct
        assertEq(
            kwenta.balanceOf(DAO),
            (base.cliffCount() - i) * (TEST_AMOUNT / base.cliffCount())
        );
        assertEq(kwenta.balanceOf(EOA), i * (TEST_AMOUNT / base.cliffCount()));
    }

    function testVestAndClawBack(uint8 i) public {
        // ensure i = [1, base.cliffCount()]
        i = uint8((uint256(i) % base.cliffCount()) + 1);

        // skip so i cliff(s) is/are eligible
        vm.warp(block.timestamp + (SIX_MONTHS * i));

        // cc vests all available cliffs (i)
        vm.prank(EOA);
        base.vest(EOA);

        // owner claw back all available cliffs
        if (i == base.cliffCount()) {
            // expect next call to revert
            vm.expectRevert(
                abi.encodeWithSelector(VestingBase2.AllCliffsEligible.selector)
            );
            vm.prank(DAO);
            base.clawBackUnvestedKwenta();
        } else {
            vm.prank(DAO);
            base.clawBackUnvestedKwenta();
        }

        // assert amounts vested are correct
        assertEq(
            kwenta.balanceOf(DAO),
            (base.cliffCount() - i) * (TEST_AMOUNT / base.cliffCount())
        );
        assertEq(kwenta.balanceOf(EOA), i * (TEST_AMOUNT / base.cliffCount()));
    }

    function testTryToVestAfterClawBackFuzz() public {
        // claw back all cliffs
        vm.prank(DAO);
        base.clawBackUnvestedKwenta();

        // skip all cliffs
        vm.warp(block.timestamp + (SIX_MONTHS * base.cliffCount()));

        // cc attempts to vest
        // expect next call to revert
        vm.expectRevert(
            abi.encodeWithSelector(VestingBase2.NoEligibleCliffs.selector)
        );
        vm.prank(EOA);
        base.vest(EOA);
    }

    function testTryToClawBackAfterVest() public {
        // skip all cliffs
        vm.warp(block.timestamp + (SIX_MONTHS * base.cliffCount()));

        // cc vests all cliffs
        vm.prank(EOA);
        base.vest(EOA);

        // attempt to claw back
        // expect next call to revert
        vm.expectRevert(
            abi.encodeWithSelector(VestingBase2.AllCliffsEligible.selector)
        );
        vm.prank(DAO);
        base.clawBackUnvestedKwenta();
    }

    function testCannotVestTwiceInSameCliff() public {
        // skip cliff
        vm.warp(block.timestamp + (SIX_MONTHS));

        // cc vests cliff
        vm.prank(EOA);
        base.vest(EOA);

        // cc tries to vest cliff again
        vm.expectRevert(
            abi.encodeWithSelector(VestingBase2.NoEligibleCliffs.selector)
        );
        vm.prank(EOA);
        base.vest(EOA);
    }

    function testCannotClawBackTwice() public {
        // claw back all cliffs
        vm.prank(DAO);
        base.clawBackUnvestedKwenta();

        // owner tries to claw back cliffs again
        vm.expectRevert(
            abi.encodeWithSelector(VestingBase2.CanOnlyClawBackOnce.selector)
        );
        vm.prank(DAO);
        base.clawBackUnvestedKwenta();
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
        deployVestingbase({
            vestingAmount: TEST_AMOUNT,
            cliffCount: 8,
            beneficiary: EOA,
            startDate: block.timestamp
        });

        // skip 2 cliffs
        vm.warp(block.timestamp + (SIX_MONTHS * 2));

        // cc vests 2 cliffs
        vm.prank(EOA);
        base.vest(EOA);

        // skip 2 cliff (4 passed in total)
        vm.warp(block.timestamp + (SIX_MONTHS * 2));

        // owner claws back remaining cliff(s)
        vm.prank(DAO);
        base.clawBackUnvestedKwenta();
        uint256 cliffsClawedBack = base.cliffCount() - 4;

        // skip "far" cliffs worth of time
        vm.warp(block.timestamp + (SIX_MONTHS * 100));

        // cc vests 2 eligible cliffs (4 total)
        vm.prank(EOA);
        base.vest(EOA);

        // assert amounts vested are correct
        assertEq(kwenta.balanceOf(DAO), cliffsClawedBack * base.cliffAmount());
        assertEq(kwenta.balanceOf(EOA), 4 * base.cliffAmount());
    }

    function testVestClawBackScenario_2() public {
        deployVestingbase({
            vestingAmount: TEST_AMOUNT,
            cliffCount: 5,
            beneficiary: EOA,
            startDate: block.timestamp
        });

        // skip 3 cliffs
        vm.warp(block.timestamp + (SIX_MONTHS * 3));

        // cc vests 3 cliffs
        vm.prank(EOA);
        base.vest(EOA);

        // skip 1 cliffs
        vm.warp(block.timestamp + (SIX_MONTHS * 1));

        // owner claws back remaining cliff(s)
        vm.prank(DAO);
        base.clawBackUnvestedKwenta();
        uint256 cliffsClawedBack = base.cliffCount() - 4;

        // skip "far" cliffs worth of time
        vm.warp(block.timestamp + (SIX_MONTHS * 100));

        // cc vests eligible cliffs (1 cliff) (4 total at this point)
        vm.prank(EOA);
        base.vest(EOA);

        // assert amounts vested are correct
        assertEq(kwenta.balanceOf(DAO), cliffsClawedBack * base.cliffAmount());
        assertEq(kwenta.balanceOf(EOA), 4 * base.cliffAmount());
    }

    /**
     * HARVEST/STAKE/VEST ESCROWED
     */

    function testGetStakedAmount() public {
        assertEq(
            TEST_AMOUNT,
            IStakingRewards(STAKING_REWARDS).balanceOf(address(base))
        );
    }

    function testHarvestRewards() public {
        deployVestingbase({
            vestingAmount: TEST_AMOUNT,
            cliffCount: 5,
            beneficiary: EOA,
            startDate: block.timestamp
        });

        // skip 2 cliffs (1 year)
        vm.warp(block.timestamp + (SIX_MONTHS * 2));

        // claim staking rewards and move them to escrow
        uint256 preEscrowBal = kwenta.balanceOf(REWARD_ESCROW);
        vm.prank(EOA);
        base.harvestRewards();
        uint256 postEscrowBal = kwenta.balanceOf(REWARD_ESCROW);

        // expect increase (postEscrowBal > preEscrowBal)
        assertGt(postEscrowBal, preEscrowBal);
    }

    function testStakeEscrowed() public {
        // skip 2 cliffs (1 year)
        vm.warp(block.timestamp + (SIX_MONTHS * 2));

        // claim staking rewards and move them to escrow
        vm.prank(EOA);
        base.harvestRewards();

        // stake rewards that were escrowed above
        uint256 preStakedBal =
            IStakingRewards(STAKING_REWARDS).balanceOf(address(base));
        vm.prank(EOA);
        base.stakeEscrowed();
        uint256 postStakedBal =
            IStakingRewards(STAKING_REWARDS).balanceOf(address(base));

        // expect increase (postStakedBal > preStakedBal)
        assertGt(postStakedBal, preStakedBal);
    }

    function testVestEscrowed() public {
        // get vesting id
        RewardEscrow escrow = RewardEscrow(REWARD_ESCROW);
        uint256 id = escrow.nextEntryId();
        uint256[] memory entryIDs = new uint256[](1);
        entryIDs[0] = id;

        // skip 2 cliffs (1 year)
        vm.warp(block.timestamp + (SIX_MONTHS * 2));

        // claim staking rewards and move them to escrow
        vm.prank(EOA);
        base.harvestRewards();

        // vest rewards that were escrowed above
        uint256 preEOABal = kwenta.balanceOf(EOA);
        vm.prank(EOA);
        base.vestEscrowed(entryIDs, EOA);
        uint256 postEOABal = kwenta.balanceOf(EOA);

        // expect increase (postEOABal > preEOABal)
        assertGt(postEOABal, preEOABal);
    }

    function testCannotCallVestAfterStakeEscrowed() public {
        // skip 2 cliffs (1 year)
        vm.warp(block.timestamp + (SIX_MONTHS * 2));

        // cc vests 2 cliffs
        vm.prank(EOA);
        base.vest(EOA);

        // claim staking rewards and move them to escrow
        vm.prank(EOA);
        base.harvestRewards();

        // stake rewards that were escrowed above
        vm.prank(EOA);
        base.stakeEscrowed();

        // try to vest again
        vm.expectRevert(
            abi.encodeWithSelector(VestingBase2.NoEligibleCliffs.selector)
        );
        vm.prank(EOA);
        base.vest(EOA);
    }

    function testStakeEscrowedDoesNotImpactVest() public {
        // skip 2 cliffs (1 year)
        vm.warp(block.timestamp + (SIX_MONTHS * 2));

        // claim staking rewards and move them to escrow
        vm.prank(EOA);
        base.harvestRewards();

        // stake rewards that were escrowed above
        vm.prank(EOA);
        base.stakeEscrowed();

        // cc vests 2 cliffs
        vm.prank(EOA);
        base.vest(EOA);

        // skip 2 cliffs (1 year)
        vm.warp(block.timestamp + (SIX_MONTHS * 2));

        // cc vests 2 more cliffs (total of 4 now)
        vm.prank(EOA);
        base.vest(EOA);

        // EOA should only have 4 cliffs of token
        assertEq(kwenta.balanceOf(EOA), 4 * base.cliffAmount());

        // EOA should have more than remaining cliff(s) of token staked
        // due to staking the escrowed rewards
        assertGt(
            IStakingRewards(STAKING_REWARDS).balanceOf(address(base)),
            (base.cliffCount() - 4) * (base.cliffAmount())
        );
    }

    /*//////////////////////////////////////////////////////////////
                            UTILS
    //////////////////////////////////////////////////////////////*/

    function mintKwentaTo(address dest, uint256 amount) public {
        vm.prank(SUPPLY_SCHEDULE);
        kwenta.mint(dest, amount);
    }

    function increaseKwentaAllowanceFor(
        address owner,
        address dest,
        uint256 amount
    ) public {
        vm.prank(owner);
        kwenta.approve(dest, amount);
    }

    function predictAddressForBase(
        uint256 salt,
        address beneficiary,
        uint256 startDate,
        uint256 vestingAmount,
        uint256 cliffCount
    ) public view returns (address) {
        // bytecode of contract to be deployed
        bytes memory baseBytes = abi.encodePacked(
            type(VestingBase2).creationCode,
            abi.encode(
                STAKING_REWARDS,
                REWARD_ESCROW,
                KWENTA,
                DAO,
                beneficiary,
                startDate,
                vestingAmount,
                cliffCount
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

    function deployVestingbase(
        uint256 vestingAmount,
        uint256 cliffCount,
        address beneficiary,
        uint256 startDate
    ) internal {
        // attach kwenta to correct address
        kwenta = Kwenta(KWENTA);

        // mint kwenta to DAO
        mintKwentaTo(DAO, vestingAmount);

        // deploy factory
        factory = new VestingFactory({
            _kwenta: KWENTA,
            _adminDAO: DAO,
            _stakingRewards: STAKING_REWARDS,
            _rewardEscrow: REWARD_ESCROW
        });

        // approve factory to spend kwenta
        increaseKwentaAllowanceFor(DAO, address(factory), vestingAmount);

        // generate base data (beneficiary, startDate, vesting amount)
        address[] memory a = new address[](1);
        a[0] = beneficiary;
        uint256[] memory b = new uint256[](1);
        b[0] = startDate;
        uint256[] memory c = new uint256[](1);
        c[0] = vestingAmount;
        uint256[] memory d = new uint256[](1);
        d[0] = cliffCount;

        // deploy base
        vm.prank(DAO);
        factory.createVestingPackage({
            _beneficiary: a,
            _startDate: b,
            _vestingAmount: c,
            _cliffCount: d
        });

        // set base internally
        base = VestingBase2(factory.getVestingBaseAddresses(EOA)[0]);
    }
}
