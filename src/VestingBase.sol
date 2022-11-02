// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

import "@solmate/tokens/ERC20.sol";
import "@solmate/auth/Owned.sol";
import "@kwenta-token/interfaces/IStakingRewards.sol";
import "@kwenta-token/interfaces/IRewardEscrow.sol";

/// @title CC Vesting Contract
/// @author JaredBorders (jaredborders@pm.me)
/// @notice Defines vesting package for CC
/// @dev `owner` is the adminDAO's address
/// @dev `beneficiary` is the cc's address
contract VestingBase is Owned {
    /*//////////////////////////////////////////////////////////////
                          CONSTANTS/IMMUTABLES
    //////////////////////////////////////////////////////////////*/

    /// @notice $KWENTA token on OE
    ERC20 private immutable KWENTA;

    /// @notice Kwenta's StakingRewards contract
    IStakingRewards private immutable STAKING_REWARDS;

    /// @notice Kwenta's RewardEscrow contract
    IRewardEscrow private immutable REWARD_ESCROW;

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

    // restricts function access to beneficiary address
    modifier onlyBeneficiary() virtual {
        require(msg.sender == beneficiary, "UNAUTHORIZED");
        _;
    }

    /*//////////////////////////////////////////////////////////////
                               CONSTRUCTOR
    //////////////////////////////////////////////////////////////*/

    /// @notice initialize and stake $KWENTA for CC's
    /// @dev tx creating this contract will also
    /// transfer _vestingAmount of $KWENTA to this address
    /// @param _stakingRewards: Kwenta's StakingRewards contract
    /// @param _rewardEscrow: Kwenta's RewardEscrow contract
    /// @param _kwenta: $KWENTA token address on OE
    /// @param _adminDAO: owner of this contract
    /// @param _beneficiary: address which package is for
    /// @param _startDate: starting date of vesting package
    /// @param _vestingAmount: total amount of $KWENTA token in package
    constructor(
        address _stakingRewards,
        address _rewardEscrow,
        address _kwenta,
        address _adminDAO,
        address _beneficiary,
        uint256 _startDate,
        uint256 _vestingAmount
    ) Owned(_adminDAO) {
        STAKING_REWARDS = IStakingRewards(_stakingRewards);
        REWARD_ESCROW = IRewardEscrow(_rewardEscrow);
        KWENTA = ERC20(_kwenta);
        beneficiary = _beneficiary;
        startDate = _startDate;
        vestingAmount = _vestingAmount;

        // approve and stake $KWENTA
        KWENTA.approve(address(STAKING_REWARDS), _vestingAmount);
        STAKING_REWARDS.stake(_vestingAmount);
    }

    /*//////////////////////////////////////////////////////////////
                           TOKEN PACKAGE VIEWS
    //////////////////////////////////////////////////////////////*/

    function getNextVestingCliffDate() external view {}

    function getEscrowedAmount() external view {}

    function getStakedAmount() external view {}

    function getUnclaimedVestedAmount() external view {}

    /*//////////////////////////////////////////////////////////////
                        BENEFICIARY PACKAGE LOGIC
    //////////////////////////////////////////////////////////////*/

    /// @notice puts rewards in escrow on behalf of beneficiary
    function harvestRewards() public onlyBeneficiary {
        STAKING_REWARDS.getReward();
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

    /*//////////////////////////////////////////////////////////////
                            ADMIN DAO AUTH 
    //////////////////////////////////////////////////////////////*/

    function clawBackUnvestedKwenta() public onlyOwner {}
}
