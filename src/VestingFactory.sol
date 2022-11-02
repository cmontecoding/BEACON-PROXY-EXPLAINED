// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

import "@solmate/tokens/ERC20.sol";
import "@solmate/auth/Owned.sol";
import "./VestingBase.sol";

/// @title CC Vesting Contract Factory
/// @author JaredBorders (jaredborders@pm.me)
/// @notice Deploys Vesting Base contracts for given addresses
/// @dev contract is expected to hold $KWENTA
contract VestingFactory is Owned {
    /*//////////////////////////////////////////////////////////////
                        CONSTANTS/IMMUTABLES
    //////////////////////////////////////////////////////////////*/

    /// @notice $KWENTA token address on OE
    ERC20 private immutable KWENTA;

    /*//////////////////////////////////////////////////////////////
                                STATE
    //////////////////////////////////////////////////////////////*/

    /// @notice addresses of EOA mapped to vesting contracts
    mapping(address => address) public ccVestingAddresses;

    /*//////////////////////////////////////////////////////////////
                                EVENTS
    //////////////////////////////////////////////////////////////*/

    /// @notice vestingBaseAddress: address of VestingBase contract
    /// @notice beneficiary: CC address
    event PackageCreated(
        address indexed vestingBaseAddress,
        address indexed beneficiary
    );

    /*//////////////////////////////////////////////////////////////
                                ERRORS
    //////////////////////////////////////////////////////////////*/

    /// @notice thrown when this contract lacks $KWENTA
    error InsufficientKwentaBalance();

    /*//////////////////////////////////////////////////////////////
                            CONSTRUCTOR
    //////////////////////////////////////////////////////////////*/

    /// @notice initialize $KWENTA and owner (which is the AdminDAO)
    /// @param _kwenta: $KWENTA token address on OE
    /// @param _adminDAO: owner address which creates packages
    constructor(address _kwenta, address _adminDAO) Owned(_adminDAO) {
        KWENTA = ERC20(_kwenta);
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

    /// @notice create vesting package for given address
    /// @dev this contract sends $KWENTA to new VestingBase contract
    /// @param _package: defines vesting package
    function createVestingPackage(Package calldata _package) public onlyOwner {
        // create VestingBase contract
        VestingBase vb = new VestingBase(
            address(KWENTA),
            owner,
            _package.beneficiary,
            _package.startDate,
            _package.vestingAmount
        );

        // map beneficiary to VestingBase contract address
        ccVestingAddresses[_package.beneficiary] = address(vb);

        bool success = KWENTA.transfer(address(vb), _package.vestingAmount);
        if (!success) {
            revert InsufficientKwentaBalance();
        }

        // emit event
        emit PackageCreated(address(vb), _package.beneficiary);
    }

    /// @notice create vesting package(s) for given address(es)
    /// @param _packages: defines vesting package(s)
    function batchCreateVestingPackages(Package[] calldata _packages)
        public
        onlyOwner
    {
        uint256 index = _packages.length;
        while (index > 0) {
            createVestingPackage(_packages[index - 1]);
            unchecked {
                index--;
            }
        }
    }

    /*//////////////////////////////////////////////////////////////
                            AUTH PACKAGE LOGIC
    //////////////////////////////////////////////////////////////*/

    function clawBackUnvestedKwenta() public onlyOwner {}
}
