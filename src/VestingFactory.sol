// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

import "@solmate/tokens/ERC20.sol";
import "@solmate/auth/Owned.sol";
import "@kwenta-token/interfaces/IStakingRewards.sol";
import "@kwenta-token/interfaces/IRewardEscrow.sol";
import "./VestingBase.sol";

/// @title CC Vesting Contract Factory
/// @author JaredBorders (jaredborders@pm.me)
/// @notice Deploys Vesting Base contracts for given addresses
contract VestingFactory is Owned {
    /*//////////////////////////////////////////////////////////////
                        CONSTANTS/IMMUTABLES
    //////////////////////////////////////////////////////////////*/

    /// @notice $KWENTA token address on OE
    ERC20 private immutable KWENTA;

    /// @notice Kwenta's StakingRewards contract
    IStakingRewards private immutable STAKING_REWARDS;

    /// @notice Kwenta's RewardEscrow contract
    IRewardEscrow private immutable REWARD_ESCROW;

    /*//////////////////////////////////////////////////////////////
                                STATE
    //////////////////////////////////////////////////////////////*/

    /// @notice addresses of EOA mapped to vesting contracts
    mapping(address => address) private ccVestingAddresses;

    /*//////////////////////////////////////////////////////////////
                                EVENTS
    //////////////////////////////////////////////////////////////*/

    /// @notice emitted when package is created by factory
    /// @param vestingBaseAddress: address of VestingBase contract
    /// @param beneficiary: CC address
    event PackageCreated(
        address indexed vestingBaseAddress,
        address indexed beneficiary
    );

    /*//////////////////////////////////////////////////////////////
                                ERRORS
    //////////////////////////////////////////////////////////////*/

    /// @notice array of packages must be non-empty
    error NoPackagesSpecified();

    /// @notice thrown when this contract has already
    /// created vesting package for given address
    /// @param vestingBaseAddress: address of VestingBase contract
    /// @param beneficiary: CC address
    error PackageAlreadyCreated(
        address vestingBaseAddress,
        address beneficiary
    );

    /// @notice thrown when owner attempts to tranfer $KWENTA and it fails
    error KwentaTransferFailed();

    /*//////////////////////////////////////////////////////////////
                            CONSTRUCTOR
    //////////////////////////////////////////////////////////////*/

    /// @notice initialize $KWENTA and owner (which is the AdminDAO)
    /// @param _kwenta: $KWENTA token address on OE
    /// @param _adminDAO: owner address which creates packages
    /// @param _stakingRewards: Kwenta's StakingRewards contract
    /// @param _rewardEscrow: Kwenta's RewardEscrow contract
    constructor(
        address _kwenta,
        address _adminDAO,
        address _stakingRewards,
        address _rewardEscrow
    ) payable Owned(_adminDAO) {
        KWENTA = ERC20(_kwenta);
        STAKING_REWARDS = IStakingRewards(_stakingRewards);
        REWARD_ESCROW = IRewardEscrow(_rewardEscrow);
    }

    /*//////////////////////////////////////////////////////////////
                            VIEWS
    //////////////////////////////////////////////////////////////*/

    /// @return current $KWENTA balance
    function getContractBalance() external view returns (uint256) {
        return KWENTA.balanceOf(address(this));
    }

    /// @return cc's vesting contract address
    function getVestingBaseAddress(address _address)
        external
        view
        returns (address)
    {
        return ccVestingAddresses[_address];
    }

    /*//////////////////////////////////////////////////////////////
                            FACTORY LOGIC
    //////////////////////////////////////////////////////////////*/

    /// @notice beneficiary: address which package is for (i.e. CC's address)
    /// @notice startDate: starting date of vesting package
    /// @notice vestingAmount: total amount of $KWENTA token in package
    struct Package {
        address beneficiary;
        uint256 startDate;
        uint256 vestingAmount;
    }

    /// @notice create vesting package(s) for given account(s)
    /// @param _packages: defines vesting package(s)
    function createVestingPackage(Package[] calldata _packages)
        external
        payable
        onlyOwner
    {
        uint256 index = _packages.length;
        if (index == 0) revert NoPackagesSpecified();
        do {
            unchecked {
                --index;
            }
            _createVestingPackage(_packages[index]);
        } while (index != 0);
    }

    /// @notice create vesting package for given address
    /// @dev owner sends $KWENTA to new VestingBase contract
    /// @dev owner must approve contract to spend $KWENTA
    /// @param _package: defines vesting package
    function _createVestingPackage(Package calldata _package) internal {
        // ensure beneficiary is unique
        if (ccVestingAddresses[_package.beneficiary] != address(0)) {
            revert PackageAlreadyCreated(
                _package.beneficiary,
                ccVestingAddresses[_package.beneficiary]
            );
        }

        // create VestingBase contract
        VestingBase vb = new VestingBase(
            address(STAKING_REWARDS),
            address(REWARD_ESCROW),
            address(KWENTA),
            owner,
            _package.beneficiary,
            _package.startDate,
            _package.vestingAmount
        );

        // map beneficiary to VestingBase contract address
        ccVestingAddresses[_package.beneficiary] = address(vb);

        // transfer $KWENTA to new contract
        bool success = KWENTA.transferFrom(
            owner,
            address(vb),
            _package.vestingAmount
        );

        // ensure owner has enough $KWENTA and transfer succeeded
        if (!success) {
            revert KwentaTransferFailed();
        }

        // emit event
        emit PackageCreated(address(vb), _package.beneficiary);
    }
}
