// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.18;

import {BeaconProxy} from "../../lib/openzeppelin-contracts/contracts/proxy/beacon/BeaconProxy.sol";
import {IRewardEscrowV2} from "../../lib/token/contracts/interfaces/IRewardEscrowV2.sol";
import {IStakingRewardsV2} from "../../lib/token/contracts/interfaces/IStakingRewardsV2.sol";
import {ISupplySchedule} from "../../lib/token/contracts/interfaces/ISupplySchedule.sol";
import {Kwenta} from "../../lib/token/contracts/Kwenta.sol";
import {Test} from "../../lib/forge-std/src/Test.sol";
import {VestingBase3} from "../../src/VestingBase3.sol";
import {VestingFactoryBeacon} from "../../src/VestingFactoryBeacon.sol";

address constant KWENTA = 0xDA0C33402Fc1e10d18c532F0Ed9c1A6c5C9e386C;
address constant STAKING_REWARDS_V2_IMPLEMENTATION = 0xE0aD43191312D6220DE64aFA54dbdD6982991A87;
address constant STAKING_REWARDS_V2_PROXY = 0x3e5371D909Bf1996c95e9D179b0Bc91C26fb1279;
address constant REWARD_ESCROW_V2_IMPLEMENTATION = 0x0A34aee61770b3cE293Fb17CfC9d4a7F70945260;
address constant REWARD_ESCROW_V2_PROXY = 0xf211F298C6985fF4cF6f9488e065292B818163F8;
address constant SUPPLY_SCHEDULE = 0x671423b2e8a99882FD14BbD07e90Ae8B64A0E63A;
address constant DAO = 0xC2ecD777d06FFDF8B3179286BEabF52B67E9d991;
address constant EOA = 0x42f9134E9d3Bf7eEE1f8A5Ac2a4328B059E7468c;
uint256 constant TEST_AMOUNT = 10_000 ether;
uint256 constant ONE_YEAR = 52 weeks;

// BLOCK_NUMBER corresponds to Jun-12-2023 04:28:08 PM +UTC
uint256 constant BLOCK_NUMBER = 10_579_610;

contract VestingUpgradeTest is Test {
    // contracts
    VestingFactoryBeacon public factory;
    VestingBase3 public vestingBase;
    VestingBase3 public vestingBase3V2;
    VestingBase3 public proxy;
    Kwenta public kwenta;
    ISupplySchedule public supplySchedule;

    // events we test for
    event PackageCreated(
        address indexed vestingBaseAddress,
        address indexed beneficiary
    );

    /*//////////////////////////////////////////////////////////////
                            SETUP
    //////////////////////////////////////////////////////////////*/

    function setUp() public {
        vm.rollFork(BLOCK_NUMBER);
        supplySchedule = ISupplySchedule(SUPPLY_SCHEDULE);
        deployVestingProxy({
            vestingAmount: TEST_AMOUNT,
            duration: ONE_YEAR,
            beneficiary: EOA,
            startDate: block.timestamp
        });
        // deploy V2 implementation
        vestingBase3V2 = new VestingBase3({
            _stakingRewards: address(STAKING_REWARDS_V2_PROXY),
            _rewardEscrow: address(REWARD_ESCROW_V2_PROXY),
            _kwenta: KWENTA
        });
    }

    /*//////////////////////////////////////////////////////////////
                            TESTS
    //////////////////////////////////////////////////////////////*/

    /// @notice make sure the factory upgraded to the new implementation
    function testUpgradedImplementationAddress() public {
        // upgrade
        vm.prank(DAO);
        factory.upgradeTo(address(vestingBase3V2));
        assertEq(factory.implementation(), address(vestingBase3V2));
        assertTrue(address(vestingBase3V2) != address(vestingBase));

        assertEq(factory.implementation(), address(vestingBase3V2));
    }

    /// @notice make sure the state did not change from the upgrade
    function testUpgrade() public {
        // record state prior to upgrade
        uint vestingAmount = proxy.vestingAmount();
        uint startDate = proxy.startDate(); 
        uint duration = proxy.duration(); 
        address beneficiary = proxy.beneficiary(); 
        uint amountClaimed = proxy.amountClaimed(); 
        uint amountClawedBack = proxy.amountClawedBack();     

        // upgrade
        vm.prank(DAO);
        factory.upgradeTo(address(vestingBase3V2));
        assertEq(factory.implementation(), address(vestingBase3V2));
        assertTrue(address(vestingBase3V2) != address(vestingBase));

        // check state did not change
        assertEq(vestingAmount, proxy.vestingAmount());
        assertEq(startDate, proxy.startDate());
        assertEq(duration, proxy.duration());
        assertEq(beneficiary, proxy.beneficiary());
        assertEq(amountClaimed, proxy.amountClaimed());
        assertEq(amountClawedBack, proxy.amountClawedBack());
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
                address(factory),
                abi.encodeWithSelector(
                    VestingBase3(address(0)).initialize.selector,
                    DAO,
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
        kwenta = Kwenta(KWENTA);

        // mint kwenta to DAO
        mintKwentaTo(DAO, vestingAmount);

        // deploy proxy implementation
        vestingBase = new VestingBase3({
            _stakingRewards: address(STAKING_REWARDS_V2_PROXY),
            _rewardEscrow: address(REWARD_ESCROW_V2_PROXY),
            _kwenta: KWENTA
        });

        // deploy factory
        vm.prank(DAO);
        factory = new VestingFactoryBeacon({
            _kwenta: KWENTA,
            _adminDAO: DAO,
            _stakingRewards: address(STAKING_REWARDS_V2_PROXY),
            _rewardEscrow: address(REWARD_ESCROW_V2_PROXY),
            _implementation: address(vestingBase)
        });

        // approve factory to spend kwenta
        increaseKwentaAllowanceFor(DAO, address(factory), vestingAmount);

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
        vm.prank(DAO);
        factory.createVestingPackage({
            _beneficiary: a,
            _startDate: b,
            _vestingAmount: c,
            _duration: d
        });

        // set proxy internally
        proxy = VestingBase3(factory.getVestingProxyAddresses(EOA)[0]);
    }
}
