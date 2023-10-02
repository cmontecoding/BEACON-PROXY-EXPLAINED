// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.19;

import {BeaconProxy} from "../../lib/openzeppelin-contracts/contracts/proxy/beacon/BeaconProxy.sol";
import {Kwenta} from "../../lib/token/contracts/Kwenta.sol";
import {RewardEscrow} from "../../lib/token/contracts/RewardEscrow.sol";
import {StakingRewards} from "../../lib/token/contracts/StakingRewards.sol";
import {Test} from "../../lib/forge-std/src/Test.sol";
import {VestingBase3} from "../../src/VestingBase3.sol";
import {VestingFactoryBeacon} from "../../src/VestingFactoryBeacon.sol";
import {Initializable} from "../../lib/openzeppelin-contracts/contracts/proxy/utils/Initializable.sol";
import {console} from "../../lib/forge-std/src/console.sol";

contract VestingBase3Test is Test {
    uint256 constant TEST_AMOUNT = 10_000 ether;

    RewardEscrow public rewardEscrow;
    StakingRewards public stakingRewards;
    VestingFactoryBeacon public factory;
    VestingBase3 public vestingBase3Implementation;
    VestingBase3 public vestingBase3;
    Kwenta public kwenta;
    address public user1;
    address public user2;
    address public adminDAO;
    address public supplySchedule;

    uint256 public userNonce;
    uint256 public nonce;

    /*//////////////////////////////////////////////////////////////
                            SETUP
    //////////////////////////////////////////////////////////////*/

    function setUp() public {
        adminDAO = createUser();
        supplySchedule = createUser();
        user1 = createUser();
        user2 = createUser();

        kwenta = new Kwenta({
            name: "Kwenta",
            symbol: "Kwe",
            _initialSupply: 10_000,
            _owner: address(this),
            _initialHolder: address(this)
        });
        kwenta.setSupplySchedule(supplySchedule);
        rewardEscrow = new RewardEscrow(adminDAO, address(kwenta));
        stakingRewards = new StakingRewards(
            address(kwenta),
            address(rewardEscrow),
            address(kwenta)
        );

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
        vestingBase3Implementation.initialize(user2, user2, block.timestamp, 1, 0);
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
        vestingBase3.clawBackUnvestedKwenta();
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
        goForward(1 days);
        vm.prank(adminDAO);
        vestingBase3.clawBackUnvestedKwenta();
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
        vestingBase3.clawBackUnvestedKwenta();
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
        goForward(1 days);
        vm.prank(adminDAO);
        vestingBase3.clawBackUnvestedKwenta();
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
        goForward(1 days);
        vm.prank(user1);
        vestingBase3.vest(user1);
        uint result = vestingBase3.getAmountAvailable();
        assertEq(result, 0);
    }

    /// @notice amount available after 2 weeks and vested after 1st week
    /// @dev should be 1 weeks worth available
    function testGetAmountAvailable2Weeks() public {
        goForward(1 weeks);
        vm.prank(user1);
        vestingBase3.vest(user1);
        goForward(1 weeks);

        uint result = vestingBase3.getAmountAvailable();
        assertEq(result, (TEST_AMOUNT * 1 weeks) / 52 weeks);
        uint balanceResult = (TEST_AMOUNT * 1 weeks) / 52 weeks;
        uint balance = kwenta.balanceOf(user1);
        assertEq(balanceResult, balance);
    }

    /// @notice amount available after 1 week and then clawed back
    /// @dev should be 1 week available
    function testGetAmountAvailableClawBack() public {
        goForward(1 weeks);
        vm.prank(adminDAO);
        vestingBase3.clawBackUnvestedKwenta();
        goForward(1 weeks);
        uint result = vestingBase3.getAmountAvailable();
        assertEq(result, (TEST_AMOUNT * 1 weeks) / 52 weeks);
    }

    /// @notice amount available when clawed back immediately
    /// @dev should be 0
    function testGetAmountAvailableClawBackImmediately() public {
        vm.prank(adminDAO);
        vestingBase3.clawBackUnvestedKwenta();
        uint result = vestingBase3.getAmountAvailable();
        assertEq(result, 0);
    }

    /// @notice fuzz amount available without claw back:
    /// random time before vest, random time after
    function testFuzzGetAmountAvailable(
        uint256 timeBeforeVest,
        uint256 timeAfterVest
    ) public {
        /// @dev Must be eligible tokens
        vm.assume(timeBeforeVest > 0);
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
        uint256 timeBeforeVest,
        uint256 timeBeforeClaw
    ) public {
        /// @dev Must be eligible tokens
        vm.assume(timeBeforeVest > 0);
        /// @dev must be less than package duration
        vm.assume(timeBeforeClaw < 26 weeks);
        vm.assume(timeBeforeVest < 26 weeks);

        goForward(timeBeforeVest);
        vm.prank(user1);
        vestingBase3.vest(user1);
        goForward(timeBeforeClaw);
        vm.prank(adminDAO);
        vestingBase3.clawBackUnvestedKwenta();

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
        vm.prank(adminDAO);
        vestingBase3.clawBackUnvestedKwenta();
        assertTrue(vestingBase3.packageIsVoid());
    }

    // vest

    /// @notice vest after 1 day
    function testVest1Day() public {
        goForward(1 days);
        vm.prank(user1);
        vestingBase3.vest(user1);
        uint result = (TEST_AMOUNT * 1 days) / 52 weeks;
        uint balance = kwenta.balanceOf(user1);
        assertEq(result, balance);
    }

    /// @notice vest immediately - should fail
    function testVestImmediately() public {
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
        vm.assume(time > 0);
        goForward(time);
        vm.prank(user1);
        vestingBase3.vest(user1);
        uint result = (TEST_AMOUNT * time) / 52 weeks;
        uint balance = kwenta.balanceOf(user1);
        assertEq(result, balance);
    }

    /// @notice vest after 1 day but the start date was 2 weeks ago
    /// @dev should be 2 weeks + 1 days worth
    function testVestWithEarlyStartDate() public {
        // go forward an arbitrary amount
        goForward(4 weeks);

        deployVestingProxy({
            vestingAmount: TEST_AMOUNT,
            duration: 52 weeks,
            beneficiary: user1,
            startDate: block.timestamp - 2 weeks
        });

        goForward(1 days);
        vm.prank(user1);
        vestingBase3.vest(user1);
        uint result = (TEST_AMOUNT * (2 weeks + 1 days)) / 52 weeks;
        uint balance = kwenta.balanceOf(user1);
        assertEq(result, balance);
    }

    /// @notice vest immediately but the start date was 52 weeks ago
    /// @dev whole pacakge should be ready for vest
    function testVestWholePackageWithEarlyStartDate() public {
        // go forward an arbitrary amount
        goForward(53 weeks);

        deployVestingProxy({
            vestingAmount: TEST_AMOUNT,
            duration: 52 weeks,
            beneficiary: user1,
            startDate: block.timestamp - 52 weeks
        });

        vm.prank(user1);
        vestingBase3.vest(user1);
        uint result = TEST_AMOUNT;
        uint balance = kwenta.balanceOf(user1);
        assertEq(result, balance);
    }

    /// @notice vest immediately but the start date was in the past (fuzzed)
    /// @dev should be fuzzed amount of tokens
    function testFuzzVestWithEarlyStartDate(uint startedEarlyBy) public {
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

        vm.prank(user1);
        vestingBase3.vest(user1);
        uint result = (TEST_AMOUNT * startedEarlyBy) / 52 weeks;
        uint balance = kwenta.balanceOf(user1);
        assertEq(result, balance);
    }

    /// @notice vest after accidentally leaving kwenta in the contract
    /// (happens when vesting to the contract)
    /// @dev user should get all the tokens
    function testVestAnyDust() public {
        goForward(1 days);
        vm.prank(user1);
        vestingBase3.vest(address(vestingBase3));
        /// @dev proxy should have the 1 days worth of vest
        uint result = (TEST_AMOUNT * 1 days) / 52 weeks;
        uint balance = kwenta.balanceOf(address(vestingBase3));
        assertEq(result, balance);

        /// @dev user should get all the tokens after
        /// vesting again (2 days worth)
        goForward(1 days);
        vm.prank(user1);
        vestingBase3.vest(user1);
        uint result2 = (TEST_AMOUNT * 2 days) / 52 weeks;
        uint balance2 = kwenta.balanceOf(user1);
        assertEq(result2, balance2);
    }

    // auth

    /// @notice test beneficiary transfer
    function testTransferBeneficiaryOwnership() public {
        goForward(1 days);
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
        goForward(1 days);
        vm.prank(adminDAO);
        vestingBase3.clawBackUnvestedKwenta();
        vm.expectRevert(
            abi.encodeWithSelector(VestingBase3.CanOnlyClawBackOnce.selector)
        );
        vm.prank(adminDAO);
        vestingBase3.clawBackUnvestedKwenta();
    }

    /// @notice claw back when everything has been released - fail
    function testClawBackAllTokensReleased() public {
        goForward(52 weeks);
        vm.expectRevert(
            abi.encodeWithSelector(VestingBase3.AllTokensEligible.selector)
        );
        vm.prank(adminDAO);
        vestingBase3.clawBackUnvestedKwenta();
    }

    /// @notice fuzz claw back
    function testFuzzClawBack(uint time) public {
        vm.assume(time < 52 weeks);
        goForward(time);
        vm.prank(adminDAO);
        vestingBase3.clawBackUnvestedKwenta();
        uint result = TEST_AMOUNT - vestingBase3.getAmountReleased();
        uint balance = kwenta.balanceOf(adminDAO);
        assertEq(result, balance);
    }

    /// @notice test claw back when user accidentally leaves
    /// kwenta in the contract (by vesting to the contract)
    /// @dev this should not claw back the users vested amount
    function testCantClawBackIdleTokens() public {
        goForward(1 days);
        vm.prank(user1);
        vestingBase3.vest(address(vestingBase3));
        vm.prank(adminDAO);
        vestingBase3.clawBackUnvestedKwenta();
        uint result = TEST_AMOUNT - vestingBase3.getAmountReleased();
        uint balance = kwenta.balanceOf(adminDAO);
        assertEq(result, balance);
    }

    /*//////////////////////////////////////////////////////////////
                            UTILS
    //////////////////////////////////////////////////////////////*/

    /// @dev create a new user address
    function createUser() public returns (address) {
        userNonce++;
        return vm.addr(userNonce);
    }

    /// @dev forward the time and block
    function goForward(uint256 time) internal {
        vm.warp(block.timestamp + time);
        uint256 blockNumber = time / 12;
        vm.roll(block.number + blockNumber);
    }

    function mintKwentaTo(address dest, uint256 amount) public {
        vm.prank(supplySchedule);
        kwenta.mint(dest, amount);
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
            _stakingRewards: address(stakingRewards),
            _rewardEscrow: address(rewardEscrow),
            _kwenta: address(kwenta)
        });

        // deploy factory
        vm.prank(adminDAO);
        factory = new VestingFactoryBeacon({
            _kwenta: address(kwenta),
            _adminDAO: adminDAO,
            _stakingRewards: address(stakingRewards),
            _rewardEscrow: address(rewardEscrow),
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
