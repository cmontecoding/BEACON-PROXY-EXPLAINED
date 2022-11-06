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

    // CONSTANTS //////////////////////////////////////////

    /// @notice 6 months where 30 days is 1 month
    uint256 private constant SIX_MONTHS = 180 days;

    /// @notice total amount of cliffs
    uint256 private constant CLIFF_COUNT = 8;

    // CONTRACTS //////////////////////////////////////////

    /// @notice $KWENTA token on OE
    ERC20 private immutable KWENTA;

    /// @notice Kwenta's StakingRewards contract
    IStakingRewards private immutable STAKING_REWARDS;

    /// @notice Kwenta's RewardEscrow contract
    IRewardEscrow private immutable REWARD_ESCROW;

    // PACKAGE DETAILS ////////////////////////////////////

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

    /// @notice number of cliffs which have been vested by the beneficiary
    uint256 public countOfBeneficiaryVestedCliffs;

    /// @notice number of cliffs which have been vested by the owner (adminDAO)
    uint256 public countOfOwnerVestedCliffs;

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

    /// @notice thrown when caller != beneficiary
    error NotBeneficiary();

    /// @notice thrown when all cliffs are eligible to vest and clawback is called
    error AllCliffsEligible();

    /// @notice thrown when beneficiary tries to vest when no cliffs are eligible
    error NoEligibleCliffs();

    /// @notice thrown $KWENTA transfer fails
    error KwentaTransferFailed();

    /// @notice prevent owner from calling clawBackUnvestedKwenta() more than once
    error CanOnlyClawBackOnce();

    /*//////////////////////////////////////////////////////////////
                             BENEFICIARY AUTH
    //////////////////////////////////////////////////////////////*/

    // restricts function access to beneficiary address
    modifier onlyBeneficiary() {
        if (msg.sender != beneficiary) {
            revert NotBeneficiary();
        }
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
        cliffAmount = vestingAmount >> 3;

        // approve and stake $KWENTA
        KWENTA.approve(address(STAKING_REWARDS), _vestingAmount);
        STAKING_REWARDS.stake(_vestingAmount);
    }

    /*//////////////////////////////////////////////////////////////
                           TOKEN PACKAGE VIEWS
    //////////////////////////////////////////////////////////////*/

    /// @return last eligible cliff date
    /// @dev returns startDate if no cliff has been passed
    function getLastVestingCliffDate() external view returns (uint256) {
        return startDate + (getNumberOfCliffDatesPassed() * SIX_MONTHS);
    }

    /// @return amount of tokens staked by this address
    function getStakedAmount() external view returns (uint256) {
        return STAKING_REWARDS.balanceOf(address(this));
    }

    /// @return total amount of $KWENTA which can be unstaked and vested
    function getUnclaimedVestedAmount() external view returns (uint256) {
        return
            countOfOwnerVestedCliffs == 0
                ? (getNumberOfCliffDatesPassed() -
                    countOfBeneficiaryVestedCliffs) * cliffAmount
                : (CLIFF_COUNT -
                    countOfOwnerVestedCliffs -
                    countOfBeneficiaryVestedCliffs) * cliffAmount;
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
        // six month periods passed since startDate
        uint256 count = (block.timestamp - startDate) / SIX_MONTHS;
        return count > CLIFF_COUNT ? CLIFF_COUNT : count;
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
        bool success = KWENTA.transfer(
            _address,
            KWENTA.balanceOf(address(this))
        );

        // ensure transfer succeeded
        if (!success) {
            revert KwentaTransferFailed();
        }
    }

    /// @notice unstakes ALL available $KWENTA
    /// @param _address: address vested $KWENTA is sent to
    function vest(address _address) external payable onlyBeneficiary {
        // load storage variable into memory
        uint256 m_countOfBeneficiaryVestedCliffs = countOfBeneficiaryVestedCliffs;

        // records cliffs user can vest
        uint256 eligibleCliffs;

        /// @dev if owner has clawed back cliffs then those will
        /// never be eligible for cc to claim, thus we do
        /// not calculate eligibleCliffs based on
        /// getNumberOfCliffDatesPassed()
        if (countOfOwnerVestedCliffs != 0) {
            eligibleCliffs =
                CLIFF_COUNT -
                countOfOwnerVestedCliffs -
                m_countOfBeneficiaryVestedCliffs;
        } else {
            eligibleCliffs =
                getNumberOfCliffDatesPassed() -
                m_countOfBeneficiaryVestedCliffs;
        }

        // ensure cliffs are available to vest
        if (eligibleCliffs == 0) revert NoEligibleCliffs();

        // update internal accounting of beneficiary vested cliffs
        countOfBeneficiaryVestedCliffs =
            m_countOfBeneficiaryVestedCliffs +
            eligibleCliffs;

        // vest cliff(s) (i.e. unstake it and send to this address)
        STAKING_REWARDS.unstake(eligibleCliffs * cliffAmount);

        // send vested $KWENTA to _address
        bool success = KWENTA.transfer(
            _address,
            KWENTA.balanceOf(address(this))
        );

        // ensure transfer succeeded
        if (!success) {
            revert KwentaTransferFailed();
        }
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
        // ensure only called once
        if (countOfOwnerVestedCliffs != 0) revert CanOnlyClawBackOnce();

        // based on time, how many cliffs dates would be eligible for cc
        uint256 cliffDatesPassed = getNumberOfCliffDatesPassed();

        // cannot clawback if all cliffs are eligible to vest
        if (cliffDatesPassed == CLIFF_COUNT) revert AllCliffsEligible();

        // count of cliffs which are not eligible for cc to vest and can be clawed back
        uint256 ineligibleCount = CLIFF_COUNT - cliffDatesPassed;

        // update internal accounting of owner vested cliffs
        countOfOwnerVestedCliffs = ineligibleCount;

        // vest cliff(s) (i.e. unstake it and send to this address)
        STAKING_REWARDS.unstake(ineligibleCount * cliffAmount);

        // send vested $KWENTA to _address
        bool success = KWENTA.transfer(owner, KWENTA.balanceOf(address(this)));

        // ensure transfer succeeded
        if (!success) {
            revert KwentaTransferFailed();
        }
    }
}
