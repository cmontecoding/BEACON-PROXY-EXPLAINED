// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

import "forge-std/Test.sol";
import {VestingBase} from "../src/VestingBase.sol";
import {VestingFactory} from "../src/VestingFactory.sol";
import {Kwenta} from "@kwenta-token/Kwenta.sol";

address constant KWENTA = 0xDA0C33402Fc1e10d18c532F0Ed9c1A6c5C9e386C;
address constant STAKING_REWARDS = 0x1653A3A3c4cceE0538685F1600a30dF5E3EE830A;
address constant REWARD_ESCROW = 0xaFD87d1a62260bD5714C55a1BB4057bDc8dFA413;
address constant SUPPLY_SCHEDULE = 0x671423b2e8a99882FD14BbD07e90Ae8B64A0E63A;
address constant DAO = 0x82d2242257115351899894eF384f779b5ba8c695;
address constant EOA = 0xc625F59d51ecDff57FEFE535C80d318CA42A0Ec4;
uint256 constant TEST_AMOUNT = 10_000 ether;
uint256 constant SALT = 69;
uint256 constant BLOCK = 2458364;

contract VestingTest is Test {
    string RPC_URL = vm.envString("OPTIMISM_GOERLI_RPC_URL");

    // the identifier of the fork
    uint256 optimismGoerliFork;

    // contracts
    VestingFactory public factory;
    VestingBase public base;
    Kwenta public kwenta;

    // helpful state for testing
    uint256 kwentaBalanceOfSR;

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

    function setUp() public {
        // create fork of optimism goerli test network
        optimismGoerliFork = vm.createFork(RPC_URL, BLOCK);

        // select the fork
        vm.selectFork(optimismGoerliFork);

        // attach kwenta to correct address
        kwenta = Kwenta(KWENTA);

        // establish kwenta staked at this block
        kwentaBalanceOfSR = kwenta.balanceOf(STAKING_REWARDS);

        // mint kwenta to DAO
        mintKwentaTo(DAO, TEST_AMOUNT);

        // deploy factory
        /// @notice this addres is the owner
        factory = new VestingFactory({
            _kwenta: KWENTA,
            _adminDAO: DAO,
            _stakingRewards: STAKING_REWARDS,
            _rewardEscrow: REWARD_ESCROW
        });

        // approve factory to spend kwenta
        increaseKwentaAllowanceFor(DAO, address(factory), TEST_AMOUNT);

        // create base
        address[] memory a = new address[](1);
        a[0] = EOA;
        uint256[] memory b = new uint256[](1);
        b[0] = block.timestamp;
        uint256[] memory c = new uint256[](1);
        c[0] = TEST_AMOUNT;

        vm.prank(DAO);
        factory.createVestingPackage({
            _beneficiary: a,
            _startDate: b,
            _vestingAmount: c,
            _salt: SALT
        });

        base = VestingBase(factory.getVestingBaseAddress(EOA));
    }

    /*//////////////////////////////////////////////////////////////
                            FACTORY
    //////////////////////////////////////////////////////////////*/

    function testFactoryOwnerSet() public {
        assertEq(factory.owner(), DAO);
    }

    function testCreateVestingPackages(uint256 salt) public {
        mintKwentaTo(DAO, 1);
        increaseKwentaAllowanceFor(DAO, address(factory), TEST_AMOUNT);

        address[] memory a = new address[](1);
        a[0] = address(uint160(uint256(keccak256(abi.encodePacked(salt)))));
        uint256[] memory b = new uint256[](1);
        b[0] = block.timestamp;
        uint256[] memory c = new uint256[](1);
        c[0] = 1; // small non-zero value
        vm.prank(DAO);
        factory.createVestingPackage({
            _beneficiary: a,
            _startDate: b,
            _vestingAmount: c,
            _salt: salt
        });
    }

    /*//////////////////////////////////////////////////////////////
                            BASE
    //////////////////////////////////////////////////////////////*/

    function testBaseOwnerSet() public {
        assertEq(base.owner(), DAO);
    }

    function testKwentaStaked() public {
        assertEq(
            kwenta.balanceOf(STAKING_REWARDS) - kwentaBalanceOfSR,
            TEST_AMOUNT
        );
    }
}
