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
    uint256 public vestingAmount;

    /// @notice starting date of vesting package
    uint256 public immutable startDate;

    /*//////////////////////////////////////////////////////////////
                                STATE
    //////////////////////////////////////////////////////////////*/

    /// @notice address which package is for (i.e. CC's address)
    /// @dev can be changed
    address public beneficiary;

    /// @notice mapping of dates when cliff amount is unlocked
    uint256[8] public cliffs;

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
        STAKING_REWARDS = IStakingRewards(_stakingRewards);
        REWARD_ESCROW = IRewardEscrow(_rewardEscrow);
        KWENTA = ERC20(_kwenta);
        beneficiary = _beneficiary;
        startDate = _startDate;
        vestingAmount = _vestingAmount;

        // approve and stake $KWENTA
        KWENTA.approve(address(STAKING_REWARDS), _vestingAmount);
        STAKING_REWARDS.stake(_vestingAmount);

        // create cliffs
        uint256 cliff = 8;
        uint256 amountPerCliff = vestingAmount / 8;
        while (true) {
            unchecked {
                --cliff;
            }
            cliffs[cliff] = amountPerCliff;
            if (cliff == 0) break;
        }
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
        // determine amount in escrow
        uint256 amountInEscrow = REWARD_ESCROW.balanceOf(address(this));

        // attempt to stake escrow amount
        /// @dev StakingRweards will throw if amount is zero
        REWARD_ESCROW.stakeEscrow(amountInEscrow);
    }

    /// @notice vest escrowed $KWENTA at any point when available
    /// @param _entryIDs: escrow entry id('s)
    function vestEscrowed(uint256[] calldata _entryIDs)
        external
        onlyBeneficiary
    {
        // vest claimable $KWENTA which sends vested amount to this address
        /// @dev to claim this $KWENTA, use VestingBase.claimToAddress()
        REWARD_ESCROW.vest(_entryIDs);
    }

    /// @notice unstakes amount defined by cliff and vests
    /// @dev cc will need to call claimToAddress afterward to recieve $KWENTA
    /// @param _cliffs: cliffs cc wishes to vest
    function vestStaked(uint256[] calldata _cliffs) external onlyBeneficiary {
        // check cliffs
        uint256 index = _cliffs.length;

        while (true) {
            unchecked {
                --index;
            }

            // cliff attempting to claim
            /// @dev ELIGIBLE CLIFFS ARE NON-ZERO AND LESS THAN 9
            uint256 cliff = _cliffs[index];
            if (cliff == 0 || cliff > 9) {
                revert InvalidCliff();
            }

            bool canClaim = block.timestamp > startDate + (cliff * SIX_MONTHS)
                ? true
                : false;

            if (canClaim) {
                /// @dev cliff is constrained to [1-8] however, the array of cliffs is still
                /// indexed [0-7], thus we subtract 1
                uint256 amount = cliffs[cliff - 1];

                // update internal state
                cliffs[cliff - 1] = 0;

                // unstake $KWENTA and send amount to this address
                /// @dev if amount is zero, tx will throw in StakingRewards
                STAKING_REWARDS.unstake(amount);

                // emit event
                emit CliffVested(beneficiary, amount, cliff);
            }

            if (index == 0) break;
        }
    }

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

    /*´:°•.°+.*•´.*:˚.°*.˚•´.°:°•.°•.*•´.*:˚.°*.˚•´.°:°•.°+.*•´.*:*/
    /*                       CLAIM KWENTA                         */
    /*.•°:°.´+˚.*°.˚:*.´•*.+°.•°:´*.´•*.•°.•°:°.´:•˚°.*°.˚:*.´+°.•*/

    /// @notice claim/pull/transfer $KWENTA which has
    /// been unlocked and exists in this contract
    /// @dev beware! beneficiary address is not where balance is pulled to by default
    /// @param _address: address to transfer $KWENTA to
    function claimToAddress(address _address) external onlyBeneficiary {
        // transfer $KWENTA balance to _address
        bool success = KWENTA.transfer(
            _address,
            KWENTA.balanceOf(address(this))
        );

        // ensure this contract has enough $KWENTA and transfer succeeded
        if (!success) {
            revert InsufficientVestingBaseKwentaBalance();
        }
    }
}
