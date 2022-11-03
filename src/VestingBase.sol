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

    /// @notice 6 months where 30 days is 1 month
    uint256 private constant SIX_MONTHS = 180 days;

    /// @notice $KWENTA token on OE
    ERC20 private immutable KWENTA;

    /// @notice Kwenta's StakingRewards contract
    IStakingRewards private immutable STAKING_REWARDS;

    /// @notice Kwenta's RewardEscrow contract
    IRewardEscrow private immutable REWARD_ESCROW;

    /// @notice total amount of $KWENTA token in package
    uint256 public immutable vestingAmount;

    /// @notice amount of $KWENTA token eligible to vest per cliff
    uint256 public immutable cliffAmount;

    /// @notice starting date of vesting package
    uint256 public immutable startDate;

    /*//////////////////////////////////////////////////////////////
                                STATE
    //////////////////////////////////////////////////////////////*/

    /// @notice address which package is for (i.e. CC's address)
    /// @dev can be changed
    address public beneficiary;

    /// @notice array of cliffs which are available to vest
    bool[8] public availableCliffs;

    /// @notice array of cliffs which have been vested
    bool[8] public vestedCliffs;

    /*//////////////////////////////////////////////////////////////
                                EVENTS
    //////////////////////////////////////////////////////////////*/

    /// @notice emitted when cliff has been vested
    /// @param beneficiary: cc who called function to vest
    /// @param amountClaimed: amount vested and sent to this contract
    /// @param cliffClaimed: cliff claimed (i.e. 1 - 8)
    event CliffVested(
        address indexed beneficiary,
        uint256 amountClaimed,
        uint256 cliffClaimed
    );

    /*//////////////////////////////////////////////////////////////
                                ERRORS
    //////////////////////////////////////////////////////////////*/

    /// @notice thrown when this contract lacks $KWENTA
    error InsufficientVestingBaseKwentaBalance();

    /// @notice thrown when cliff is invalid (i.e. not in range 1 - 8)
    error InvalidCliff();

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
        // external contract init
        STAKING_REWARDS = IStakingRewards(_stakingRewards);
        REWARD_ESCROW = IRewardEscrow(_rewardEscrow);
        KWENTA = ERC20(_kwenta);

        // internal init
        beneficiary = _beneficiary;
        startDate = _startDate;
        vestingAmount = _vestingAmount;
        cliffAmount = vestingAmount / 8;

        // approve and stake $KWENTA
        KWENTA.approve(address(STAKING_REWARDS), _vestingAmount);
        STAKING_REWARDS.stake(_vestingAmount);
    }

    /*//////////////////////////////////////////////////////////////
                           TOKEN PACKAGE VIEWS
    //////////////////////////////////////////////////////////////*/

    // @TODO
    function getNextVestingCliffDate() external view {}

    // @TODO
    function getEscrowedAmount() external view {}

    // @TODO
    function getStakedAmount() external view {}

    // @TODO
    function getUnclaimedVestedAmount() external view {}

    /*//////////////////////////////////////////////////////////////
                            PACKAGE LOGIC
    //////////////////////////////////////////////////////////////*/

    /// @notice puts rewards in escrow on behalf of beneficiary
    function harvestRewards() external onlyBeneficiary {
        STAKING_REWARDS.getReward();
    }

    /// @notice stakes escrowed $KWENTA
    function stakeEscrowed() external onlyBeneficiary {
        // determine unstaked amount in escrow
        uint256 unstakedEscrow = REWARD_ESCROW.balanceOf(address(this)) -
            STAKING_REWARDS.escrowedBalanceOf(address(this));

        // attempt to stake escrow amount generated above
        /// @dev StakingRweards will throw if amount is zero
        /// or value exceeds what is available to stake
        REWARD_ESCROW.stakeEscrow(unstakedEscrow);
    }

    /// @notice vest escrowed $KWENTA at any point when available
    /// @param _entryIDs: escrow entry id('s)
    function vestEscrowed(uint256[] calldata _entryIDs)
        external
        onlyBeneficiary
    {
        // vest claimable $KWENTA which sends vested amount to this address
        /// @dev RewardEscrow emits Vested Event
        REWARD_ESCROW.vest(_entryIDs);

        // send vested $KWENTA to beneficiary
        KWENTA.transfer(beneficiary, KWENTA.balanceOf(address(this)));
    }

    /// @notice unstakes amount defined by cliff and vests
    function vest(uint256[] calldata _cliffs) external onlyBeneficiary {}

    /*//////////////////////////////////////////////////////////////
                            BENEFICIARY AUTH
    //////////////////////////////////////////////////////////////*/

    /// @notice update beneficiary address
    /// @param _newBeneficiary: address for new beneficiary
    function transferBeneficiaryOwnershipTo(address _newBeneficiary)
        external
        onlyBeneficiary
    {
        beneficiary = _newBeneficiary;
    }

    /*//////////////////////////////////////////////////////////////
                            ADMIN DAO AUTH 
    //////////////////////////////////////////////////////////////*/

    // @TODO
    function clawBackUnvestedKwenta() external onlyOwner {}
}
