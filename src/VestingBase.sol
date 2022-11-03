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
    ) payable Owned(_adminDAO) {
        // external contract init
        STAKING_REWARDS = IStakingRewards(_stakingRewards);
        REWARD_ESCROW = IRewardEscrow(_rewardEscrow);
        KWENTA = ERC20(_kwenta);

        // internal init
        beneficiary = _beneficiary;
        startDate = _startDate;
        vestingAmount = _vestingAmount;
        cliffAmount = vestingAmount >> 8;

        // approve and stake $KWENTA
        KWENTA.approve(address(STAKING_REWARDS), _vestingAmount);
        STAKING_REWARDS.stake(_vestingAmount);
    }

    /*//////////////////////////////////////////////////////////////
                           TOKEN PACKAGE VIEWS
    //////////////////////////////////////////////////////////////*/

    /// @return next cliff date
    function getNextVestingCliffDate() external view returns (uint256) {
        return startDate + ((getNumberOfCliffDatesPassed() + 1) * SIX_MONTHS);
    }

    /// @return amount of tokens staked by this address
    function getStakedAmount() external view returns (uint256) {
        return STAKING_REWARDS.balanceOf(address(this));
    }

    /// @return total amount of $KWENTA which can be unstaked and vested
    function getUnclaimedVestedAmount() external view returns (uint256) {
        uint256 cliffDatesPassed = getNumberOfCliffDatesPassed();
        uint256 amount;
        bool[8] memory m_vestedCliffs = vestedCliffs;

        // loop through cliffs which are eligible *based on time alone*
        for (uint256 i = cliffDatesPassed; i >= 0; ) {
            // determine which cliffs have NOT been vested
            if (!m_vestedCliffs[i]) {
                amount += cliffAmount;
            }

            unchecked {
                --i;
            }
        }

        return amount;
    }

    /// @return unstaked amount in escrow
    function getNonStakedEscrowAmount() public view returns (uint256) {
        return
            REWARD_ESCROW.balanceOf(address(this)) -
            STAKING_REWARDS.escrowedBalanceOf(address(this));
    }

    /// @return based on time, how many cliff dates would be eligible for vesting
    /// @dev cliffs returned may have already been vested
    function getNumberOfCliffDatesPassed() public view returns (uint256) {
        return (block.timestamp - startDate) / SIX_MONTHS;
    }

    /*//////////////////////////////////////////////////////////////
                            PACKAGE LOGIC
    //////////////////////////////////////////////////////////////*/

    /// @notice puts rewards in escrow on behalf of beneficiary
    function harvestRewards() external payable onlyBeneficiary {
        STAKING_REWARDS.getReward();
    }

    /// @notice stakes escrowed $KWENTA
    function stakeEscrowed() external payable onlyBeneficiary {
        // determine unstaked amount in escrow
        uint256 unstakedEscrow = getNonStakedEscrowAmount();

        // attempt to stake escrow amount generated above
        /// @dev StakingRweards will throw if amount is zero
        /// or value exceeds what is available to stake
        REWARD_ESCROW.stakeEscrow(unstakedEscrow);
    }

    /// @notice vest escrowed $KWENTA at any point when available
    /// @param _entryIDs: escrow entry id('s)
    /// @param _address: address vested $KWENTA is sent to
    function vestEscrowed(uint256[] calldata _entryIDs, address _address)
        external
        payable
        onlyBeneficiary
    {
        // vest claimable $KWENTA which sends vested amount to this address
        /// @dev RewardEscrow emits Vested Event
        REWARD_ESCROW.vest(_entryIDs);

        // send vested $KWENTA to _address
        KWENTA.transfer(_address, KWENTA.balanceOf(address(this)));
    }

    /// @notice unstakes ALL available $KWENTA
    /// @param _address: address vested $KWENTA is sent to
    function vest(address _address) external payable onlyBeneficiary {
        // based on time, how many cliffs dates would be eligible
        uint256 cliffDatesPassed = getNumberOfCliffDatesPassed();
        bool[8] memory m_vestedCliffs = vestedCliffs;

        // loop through cliffs which are eligible *based on time alone*
        for (uint256 i = cliffDatesPassed - 1; i >= 0; ) {
            // determine which cliffs have NOT been vested
            if (!m_vestedCliffs[i]) {
                // update cliff as being vested
                m_vestedCliffs[i] = true;

                // vest cliff (i.e. unstake it and send to this address)
                STAKING_REWARDS.unstake(cliffAmount);
            }

            unchecked {
                --i;
            }
        }

        vestedCliffs = m_vestedCliffs;

        // send vested $KWENTA to _address
        KWENTA.transfer(_address, KWENTA.balanceOf(address(this)));
    }

    /*//////////////////////////////////////////////////////////////
                            BENEFICIARY AUTH
    //////////////////////////////////////////////////////////////*/

    /// @notice update beneficiary address
    /// @param _newBeneficiary: address for new beneficiary
    function transferBeneficiaryOwnershipTo(address _newBeneficiary)
        external
        payable
        onlyBeneficiary
    {
        beneficiary = _newBeneficiary;
    }

    /*//////////////////////////////////////////////////////////////
                            ADMIN DAO AUTH 
    //////////////////////////////////////////////////////////////*/

    /// @notice clawing back will unstake $KWENTA and return $KWENTA to the owner
    /// @dev can only be called by AdminDAO (i.e. owner)
    /// @dev does NOT include unclaimed KWENTA which is eligible for vesting
    function clawBackUnvestedKwenta() external payable onlyOwner {
        // based on time, how many cliffs dates would be eligible
        uint256 cliffDatesPassed = getNumberOfCliffDatesPassed();
        bool[8] memory m_vestedCliffs = vestedCliffs;

        // loop through cliffs which are NOT eligible *based on time alone*
        for (uint256 i = 7; i >= cliffDatesPassed; ) {
            // determine which cliffs have NOT been vested
            if (!m_vestedCliffs[i]) {
                // update cliff as being vested
                m_vestedCliffs[i] = true;

                // vest cliff (i.e. unstake it and send to this address)
                STAKING_REWARDS.unstake(cliffAmount);
            }

            unchecked {
                --i;
            }
        }

        vestedCliffs = m_vestedCliffs;

        // send vested $KWENTA to _address
        KWENTA.transfer(owner, KWENTA.balanceOf(address(this)));
    }
}
