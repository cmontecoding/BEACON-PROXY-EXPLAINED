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
import "../utils/Constants.t.sol";

contract VestingUpgradeTest is Test {
    // contracts
    VestingFactoryBeacon public factory;
    VestingBase3 public vestingBase3Implementation;
    VestingBase3 public vestingBase3V2Implementation;
    VestingBase3 public vestingBase3;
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
        vestingBase3V2Implementation = new VestingBase3({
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
        factory.upgradeTo(address(vestingBase3V2Implementation));
        assertEq(
            factory.implementation(),
            address(vestingBase3V2Implementation)
        );
        assertTrue(
            address(vestingBase3V2Implementation) !=
                address(vestingBase3Implementation)
        );

        assertEq(
            factory.implementation(),
            address(vestingBase3V2Implementation)
        );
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
        vm.prank(DAO);
        factory.upgradeTo(address(vestingBase3V2Implementation));
        assertEq(
            factory.implementation(),
            address(vestingBase3V2Implementation)
        );
        assertTrue(
            address(vestingBase3V2Implementation) !=
                address(vestingBase3Implementation)
        );

        // check state did not change
        assertEq(vestingAmount, vestingBase3.vestingAmount());
        assertEq(startDate, vestingBase3.startDate());
        assertEq(duration, vestingBase3.duration());
        assertEq(beneficiary, vestingBase3.beneficiary());
        assertEq(amountClaimed, vestingBase3.amountClaimed());
        assertEq(amountClawedBack, vestingBase3.amountClawedBack());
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
        vestingBase3Implementation = new VestingBase3({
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
            _implementation: address(vestingBase3Implementation)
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
        vestingBase3 = VestingBase3(factory.getVestingProxyAddresses(EOA)[0]);
    }
}
