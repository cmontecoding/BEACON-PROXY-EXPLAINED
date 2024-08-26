// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.19;

import {BeaconProxy} from
    "../../lib/openzeppelin-contracts/contracts/proxy/beacon/BeaconProxy.sol";
import {IStakingRewardsV2} from
    "../../lib/token/contracts/interfaces/IStakingRewardsV2.sol";
import {DefaultStakingV2Setup} from
    "lib/token/test/foundry/utils/setup/DefaultStakingV2Setup.t.sol";
import {Test} from "../../lib/forge-std/src/Test.sol";
import {VestingBase3} from "../../src/VestingBase3.sol";
import {VestingFactoryBeacon} from "../../src/VestingFactoryBeacon.sol";
import {Initializable} from
    "../../lib/openzeppelin-contracts/contracts/proxy/utils/Initializable.sol";
import {console} from "../../lib/forge-std/src/console.sol";

contract UnitTestUtils is DefaultStakingV2Setup {
    uint256 constant TEST_AMOUNT = 10_000 ether;

    VestingFactoryBeacon public factory;
    VestingBase3 public vestingBase3Implementation;
    VestingBase3 public vestingBase3;
    address public adminDAO;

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
            _kwenta: address(kwenta),
            _usdc: address(usdc)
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
