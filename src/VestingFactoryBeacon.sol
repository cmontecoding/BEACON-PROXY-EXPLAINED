// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.19;

import {BeaconProxy} from
    "../lib/openzeppelin-contracts/contracts/proxy/beacon/BeaconProxy.sol";
import {ERC20} from "../lib/solmate/src/tokens/ERC20.sol";
import {IBeacon} from
    "../lib/openzeppelin-contracts/contracts/proxy/beacon/IBeacon.sol";
import {IRewardEscrowV2} from
    "../lib/token/contracts/interfaces/IRewardEscrowV2.sol";
import {IStakingRewardsV2} from
    "../lib/token/contracts/interfaces/IStakingRewardsV2.sol";
import {UpgradeableBeacon} from
    "../lib/openzeppelin-contracts/contracts/proxy/beacon/UpgradeableBeacon.sol";
import {VestingBase3} from "./VestingBase3.sol";

/// @title CC Vesting Contract Factory
/// @author JaredBorders (jaredborders@pm.me)
/// @author AndrewChiaramonte (andrewchiaramonte4104@gmail.com)
/// @notice Deploys Vesting Base proxies for given addresses
/// and points to implementation contract (upgradeable)
contract VestingFactoryBeacon is UpgradeableBeacon {
    /*//////////////////////////////////////////////////////////////
                        CONSTANTS/IMMUTABLES
    //////////////////////////////////////////////////////////////*/

    /// @notice $KWENTA token address on OE
    ERC20 private immutable KWENTA;

    /// @notice Kwenta's StakingRewards contract
    IStakingRewardsV2 private immutable STAKING_REWARDS;

    /// @notice Kwenta's RewardEscrow contract
    IRewardEscrowV2 private immutable REWARD_ESCROW;

    /*//////////////////////////////////////////////////////////////
                                STATE
    //////////////////////////////////////////////////////////////*/

    /// @notice count of base contracts factory has deployed
    uint256 public nonce;

    /// @notice addresses of EOA mapped to vesting contracts
    mapping(address => address[]) private ccVestingAddresses;

    /*//////////////////////////////////////////////////////////////
                                EVENTS
    //////////////////////////////////////////////////////////////*/

    /// @notice emitted when package is created by factory
    /// @param vestingBaseAddress: address of VestingBase contract
    /// @param beneficiary: CC address
    event PackageCreated(
        address indexed vestingBaseAddress, address indexed beneficiary
    );

    /*//////////////////////////////////////////////////////////////
                                ERRORS
    //////////////////////////////////////////////////////////////*/

    /// @notice array of packages must be non-empty
    error NoPackagesSpecified();

    /// @notice thrown when owner attempts to transfer $KWENTA and it fails
    error KwentaTransferFailed();

    /// @notice thrown when param lengths do not match
    error InvalidPackageParams();

    /// @notice thrown when package proxy owner can't be set
    error FailedToSetPackageOwner(bytes);

    /*//////////////////////////////////////////////////////////////
                            CONSTRUCTOR
    //////////////////////////////////////////////////////////////*/

    /// @notice initialize $KWENTA and owner (which is the AdminDAO)
    /// @param _kwenta: $KWENTA token address on OE
    /// @param _adminDAO: owner address which creates packages
    /// @param _stakingRewards: Kwenta's StakingRewards contract
    /// @param _rewardEscrow: Kwenta's RewardEscrow contract
    /// @param _implementation: Vesting implementation contract
    constructor(
        address _kwenta,
        address _adminDAO,
        address _stakingRewards,
        address _rewardEscrow,
        address _implementation
    ) payable UpgradeableBeacon(_implementation) {
        _transferOwnership({newOwner: _adminDAO});
        KWENTA = ERC20(_kwenta);
        STAKING_REWARDS = IStakingRewardsV2(_stakingRewards);
        REWARD_ESCROW = IRewardEscrowV2(_rewardEscrow);
    }

    /*//////////////////////////////////////////////////////////////
                            VIEWS
    //////////////////////////////////////////////////////////////*/

    /// @return cc's vesting contract addresses
    function getVestingProxyAddresses(address _address)
        external
        view
        returns (address[] memory)
    {
        return ccVestingAddresses[_address];
    }

    /*//////////////////////////////////////////////////////////////
                            FACTORY LOGIC
    //////////////////////////////////////////////////////////////*/

    /// @notice create vesting package(s) for given account(s)
    /// @dev owner must approve contract to spend $KWENTA
    /// @param _beneficiary: defines vesting package(s) beneficiary
    /// @param _startDate: defines vesting package(s) startDate
    /// @param _vestingAmount: defines vesting package(s) vestingAmount
    /// @param _duration: defines vesting package(s) duration
    function createVestingPackage(
        address[] calldata _beneficiary,
        uint256[] calldata _startDate,
        uint256[] calldata _vestingAmount,
        uint256[] calldata _duration
    ) external payable onlyOwner {
        // number of cc vesting packages
        uint256 length = _beneficiary.length;

        // if lengths are zero, thow
        if (length == 0) revert NoPackagesSpecified();

        // if not all params are the same length, throw
        if (
            length != _startDate.length || length != _vestingAmount.length
                || length != _duration.length
        ) {
            revert InvalidPackageParams();
        }

        // create VestingBase contract for each package
        do {
            unchecked {
                --length;
            }

            _createVestingPackage(
                _beneficiary[length],
                _startDate[length],
                _vestingAmount[length],
                _duration[length]
            );
        } while (length != 0);
    }

    /// @notice create vesting package for given address
    /// @param _beneficiary: defines vesting package beneficiary
    /// @param _startDate: defines vesting package startDate
    /// @param _vestingAmount: defines vesting package vestingAmount
    /// @param _duration: defines vesting package duration
    function _createVestingPackage(
        address _beneficiary,
        uint256 _startDate,
        uint256 _vestingAmount,
        uint256 _duration
    ) internal {
        // increment nonce
        ++nonce;

        // store in stack
        uint256 m_nonce = nonce;

        bytes memory initializerData = abi.encodeWithSelector(
            VestingBase3(address(0)).initialize.selector,
            owner(),
            _beneficiary,
            _startDate,
            _vestingAmount,
            _duration
        );

        // bytecode of contract to be deployed
        bytes memory base = abi.encodePacked(
            type(BeaconProxy).creationCode,
            abi.encode(address(this), initializerData)
        );

        // get a hash concatenating args passed to encodePacked
        bytes32 hash = keccak256(
            abi.encodePacked(
                bytes1(0xff), // 0
                address(this), // address of factory contract
                m_nonce, // salt
                keccak256(base) // bytecode of contract to be deployed
            )
        );

        // Cast last 20 bytes of hash to address
        address bpAddress = address(uint160(uint256(hash)));

        // transfer $KWENTA to new contract
        KWENTA.transferFrom(owner(), bpAddress, _vestingAmount);

        // This syntax is a newer way to invoke create2 without assembly, you just need to pass salt
        // https://docs.soliditylang.org/en/latest/control-structures.html#salted-contract-creations-create2
        BeaconProxy bp = new BeaconProxy{salt: bytes32(m_nonce)}({
            beacon: address(this),
            data: initializerData
        });

        // sanity check
        assert(address(bp) == bpAddress);

        // map beneficiary to VestingBase contract address
        ccVestingAddresses[_beneficiary].push(bpAddress);

        // emit event
        emit PackageCreated(bpAddress, _beneficiary);
    }
}
