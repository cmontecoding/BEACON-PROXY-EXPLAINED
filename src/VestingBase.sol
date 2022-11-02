// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

import "@solmate/tokens/ERC20.sol";
import "@solmate/auth/Owned.sol";

/// @author jaredborders
contract VestingBase is Owned {
    /*//////////////////////////////////////////////////////////////
                          CONSTANTS/IMMUTABLES
    //////////////////////////////////////////////////////////////*/

    ERC20 private immutable KWENTA;

    /*//////////////////////////////////////////////////////////////
                             DATA STRUCTURES
    //////////////////////////////////////////////////////////////*/

    struct TokenPackage {
        address beneficiary;
        address alternateAuth;
        uint256 startDate;
        uint256 vestingAmount;
    }

    /*//////////////////////////////////////////////////////////////
                             BENEFICIARY AUTH
    //////////////////////////////////////////////////////////////*/

    modifier onlyBeneficiary(address _beneficiary, address _alternateAuth)
        virtual {
        require(
            msg.sender == _beneficiary || msg.sender == _alternateAuth,
            "UNAUTHORIZED"
        );
        _;
    }

    /*//////////////////////////////////////////////////////////////
                               CONSTRUCTOR
    //////////////////////////////////////////////////////////////*/

    constructor(address _kwenta, address _adminDAO) Owned(_adminDAO) {
        KWENTA = ERC20(_kwenta);
    }

    /*//////////////////////////////////////////////////////////////
                           TOKEN PACKAGE VIEWS
    //////////////////////////////////////////////////////////////*/

    function getPackageStartDate(address _beneficiary) public view {}

    function getPackageNextVestingCliffDate(address _beneficiary) public view {}

    function getPackageTotalVestingAmount(address _beneficiary) public view {}

    function getPackageEscrowedAmount(address _beneficiary) public view {}

    function getPackageStakedAmount(address _beneficiary) public view {}

    /*//////////////////////////////////////////////////////////////
                        GENERAL TOKEN PACKAGE LOGIC
    //////////////////////////////////////////////////////////////*/

    function createPackage() public onlyOwner returns (uint256 id) {}

    function adjustPackage() public onlyOwner {}

    function removePackage() public onlyOwner {}

    /*//////////////////////////////////////////////////////////////
                           AUTH PACKAGE LOGIC
    //////////////////////////////////////////////////////////////*/

    function clawBackUnvestedKwenta() public onlyOwner {}

    /*//////////////////////////////////////////////////////////////
                        BENEFICIARY PACKAGE LOGIC
    //////////////////////////////////////////////////////////////*/

    function harvestRewards(address _beneficiary, address _alternateAuth)
        public
        onlyBeneficiary(_beneficiary, _alternateAuth)
    {}

    function vest(address _beneficiary, address _alternateAuth)
        public
        onlyBeneficiary(_beneficiary, _alternateAuth)
    {}

    function stakeEscrowed(address _beneficiary, address _alternateAuth)
        public
        onlyBeneficiary(_beneficiary, _alternateAuth)
    {}
}
