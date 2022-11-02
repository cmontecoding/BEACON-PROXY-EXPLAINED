// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

import "@solmate/tokens/ERC20.sol";
import "@solmate/auth/Owned.sol";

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

    function createVestingPackage() public onlyOwner {}

    function batchCreateVestingPackages() public onlyOwner {}

    /*//////////////////////////////////////////////////////////////
                            AUTH PACKAGE LOGIC
    //////////////////////////////////////////////////////////////*/

    function clawBackUnvestedKwenta() public onlyOwner {}
}
