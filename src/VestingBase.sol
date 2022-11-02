// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

import "@solmate/tokens/ERC20.sol";
import "@solmate/auth/Owned.sol";

/// @title CC Vesting Contract
/// @author JaredBorders (jaredborders@pm.me)
/// @notice Defines vesting package for CC
contract VestingBase is Owned {
    /*//////////////////////////////////////////////////////////////
                          CONSTANTS/IMMUTABLES
    //////////////////////////////////////////////////////////////*/

    /// @notice $KWENTA token address on OE
    ERC20 private immutable KWENTA;

    /// @notice total amount of $KWENTA token in package
    uint256 public immutable vestingAmount;

    /// @notice starting date of vesting package
    uint256 public immutable startDate;

    /*//////////////////////////////////////////////////////////////
                                STATE
    //////////////////////////////////////////////////////////////*/

    /// @notice address which package is for (i.e. CC's address)
    /// @dev can be changed
    address public beneficiary;

    /*//////////////////////////////////////////////////////////////
                             BENEFICIARY AUTH
    //////////////////////////////////////////////////////////////*/

    // @TODO docs
    modifier onlyBeneficiary() virtual {
        require(msg.sender == beneficiary, "UNAUTHORIZED");
        _;
    }

    /*//////////////////////////////////////////////////////////////
                               CONSTRUCTOR
    //////////////////////////////////////////////////////////////*/

    // @TODO docs
    constructor(
        address _kwenta,
        address _adminDAO,
        address _beneficiary,
        uint256 _startDate,
        uint256 _vestingAmount
    ) Owned(_adminDAO) {
        KWENTA = ERC20(_kwenta);
        beneficiary = _beneficiary;
        startDate = _startDate;
        vestingAmount = _vestingAmount;

        // @TODO stake kwenta
    }

    /*//////////////////////////////////////////////////////////////
                           TOKEN PACKAGE VIEWS
    //////////////////////////////////////////////////////////////*/

    function getNextVestingCliffDate() public view {}

    function getEscrowedAmount() public view {}

    function getStakedAmount() public view {}

    function getUnclaimedVestedAmount() public view {}

    /*//////////////////////////////////////////////////////////////
                        BENEFICIARY PACKAGE LOGIC
    //////////////////////////////////////////////////////////////*/

    function harvestRewards() public onlyBeneficiary {
        // @TODO puts rewards in escrow on behalf of beneficiary
    }

    function stakeEscrowed() public onlyBeneficiary {
        // @TODO stakes escrowed kwenta
    }

    function vestEscrowed() public onlyBeneficiary {
        // @TODO vest escrowed kwenta at any point when available
    }

    function vestStaked() public onlyBeneficiary {
        // @TODO unstakes amount defined by cliff and vests
    }

    /*//////////////////////////////////////////////////////////////
                        BENEFICIARY AUTH
    //////////////////////////////////////////////////////////////*/

    // @TODO docs
    function transferBeneficiaryOwnershipTo(address _newBeneficiary)
        public
        onlyBeneficiary
    {
        beneficiary = _newBeneficiary;
    }
}
