// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.19;

import {ERC20} from "../lib/solmate/src/tokens/ERC20.sol";
import {IERC20} from "../lib/token/contracts/interfaces/IERC20.sol";
import {RewardEscrowV2} from "../lib/token/contracts/RewardEscrowV2.sol";
import {IStakingRewardsV2} from
    "../lib/token/contracts/interfaces/IStakingRewardsV2.sol";
import {Initializable} from
    "../lib/openzeppelin-contracts/contracts/proxy/utils/Initializable.sol";
import {Owned} from "./util/Owned.sol";
import {IDelegateRegistry} from "./interfaces/IDelegateRegistry.sol";

/// @title CC Vesting Contract
/// @author JaredBorders (jaredborders@pm.me)
/// @author AndrewChiaramonte (andrewchiaramonte4104@gmail.com)
/// @notice Defines vesting package implemenation for CC proxies
/// @dev `owner` is the adminDAO's address
/// @dev `beneficiary` is the cc's address
contract VestingBase3 is Owned, Initializable {
    /*//////////////////////////////////////////////////////////////
                          CONSTANTS/IMMUTABLES
    //////////////////////////////////////////////////////////////*/

    uint256 public constant LOCK_PERIOD = 1 weeks;

    /// @notice SnapshotDelegation contract
    IDelegateRegistry private constant SNAPSHOT_DELEGATION =
        IDelegateRegistry(0x469788fE6E9E9681C6ebF3bF78e7Fd26Fc015446);

    /// @notice delegate id for snapshot delegation
    bytes32 public constant DELEGATE_ID = "kwenta.eth";

    // CONTRACTS //////////////////////////////////////////

    /// @notice $KWENTA token on OE
    ERC20 private immutable KWENTA;

    /// @notice Kwenta's StakingRewards contract
    IStakingRewardsV2 private immutable STAKING_REWARDS;

    /// @notice Kwenta's RewardEscrow contract
    RewardEscrowV2 private immutable REWARD_ESCROW;

    /// @notice USDC token
    IERC20 private immutable USDC;

    /*//////////////////////////////////////////////////////////////
                            PACKAGE DETAILS
    //////////////////////////////////////////////////////////////*/

    /// @notice total amount of $KWENTA token in package
    uint256 public vestingAmount;

    /// @notice starting date of vesting package
    uint256 public startDate;

    /// @notice total amount time
    uint256 public duration;

    /*//////////////////////////////////////////////////////////////
                                STATE
    //////////////////////////////////////////////////////////////*/

    /// @notice address which package is for (i.e. CC's address)
    /// @dev can be changed
    address public beneficiary;

    /// @notice amount that has been claimed by beneficiary
    uint256 public amountClaimed;

    /// @notice number of tokens which have been clawed back by the owner (adminDAO)
    uint256 public amountClawedBack;

    /// @notice indicates whether the clawbacked funds have been withdrawn
    bool public clawbackFundsWithdrawn;

    /// @notice time of contract deployment
    uint256 public deploymentTime;

    /*//////////////////////////////////////////////////////////////
                                ERRORS
    //////////////////////////////////////////////////////////////*/

    /// @notice thrown when caller != beneficiary
    error NotBeneficiary();

    /// @notice thrown when all tokens are eligible to vest and clawback is called
    error AllTokensEligible();

    /// @notice thrown when beneficiary tries to vest when no tokens are eligible
    error NoEligibleTokens();

    /// @notice thrown $KWENTA transfer fails
    error KwentaTransferFailed();

    /// @notice prevent owner from calling clawBackUnvestedKwenta() more than once
    error CanOnlyClawBackOnce();

    /// @notice must initiate the clawback before reclaiming funds
    error ClawbackNotInitiated();

    /// @notice package is locked and cannot be claimed
    error PackageLocked();

    /// @notice package is unlocked and cannot be revoked
    error PackageUnlocked();

    /// @notice cannot deploy a fully mature package
    error PackageAlreadyMature();

    /*//////////////////////////////////////////////////////////////
                             AUTH MODIFIERS
    //////////////////////////////////////////////////////////////*/

    // restricts function access to beneficiary address
    modifier onlyBeneficiary() {
        if (msg.sender != beneficiary) {
            revert NotBeneficiary();
        }

        _;
    }

    modifier onlyBeneficiaryThenOwnerAfterClawback() {
        if (amountClawedBack > 0) {
            // only allow the owner access after clawback
            if (msg.sender != owner) revert("UNAUTHORIZED");
            // only allow beneficiary before clawback
        } else if (msg.sender != beneficiary) {
            revert NotBeneficiary();
        }
        _;
    }

    /*//////////////////////////////////////////////////////////////
                               CONSTRUCTOR
    //////////////////////////////////////////////////////////////*/

    /// @param _stakingRewards: Kwenta's StakingRewards contract
    /// @param _rewardEscrow: Kwenta's RewardEscrow contract
    /// @param _kwenta: $KWENTA token address on OE
    /// @param _usdc: USDC token address on OE
    constructor(
        address _stakingRewards,
        address _rewardEscrow,
        address _kwenta,
        address _usdc
    ) Owned(address(0)) {
        _disableInitializers();
        // external contract init
        STAKING_REWARDS = IStakingRewardsV2(_stakingRewards);
        REWARD_ESCROW = RewardEscrowV2(_rewardEscrow);
        KWENTA = ERC20(_kwenta);
        USDC = IERC20(_usdc);
    }

    /*//////////////////////////////////////////////////////////////
                               Initializer
    //////////////////////////////////////////////////////////////*/

    /// @notice initialize and stake $KWENTA for CC's
    /// @dev tx creating this proxy will also
    /// transfer _vestingAmount of $KWENTA to this address
    /// @param _adminDAO: owner of this proxy
    /// @param _beneficiary: address which package is for
    /// @param _startDate: starting date of vesting package
    /// @param _vestingAmount: total amount of $KWENTA token in package
    /// @param _duration: total duration
    function initialize(
        address _adminDAO,
        address _beneficiary,
        uint256 _startDate,
        uint256 _vestingAmount,
        uint256 _duration
    ) external payable initializer {
        if (block.timestamp >= _startDate + _duration) {
            revert PackageAlreadyMature();
        }

        // set package owner
        owner = _adminDAO;

        // internal init
        beneficiary = _beneficiary;
        startDate = _startDate;
        vestingAmount = _vestingAmount;
        duration = _duration;

        // approve and stake $KWENTA
        KWENTA.approve(address(STAKING_REWARDS), _vestingAmount);
        STAKING_REWARDS.stake(_vestingAmount);

        deploymentTime = block.timestamp;
    }

    /*//////////////////////////////////////////////////////////////
                           TOKEN PACKAGE VIEWS
    //////////////////////////////////////////////////////////////*/

    /// @return unstaked amount in escrow
    function getNonStakedEscrowAmount() public view returns (uint256) {
        return STAKING_REWARDS.unstakedEscrowedBalanceOf(address(this));
    }

    /// @return staked amount in escrow
    function getStakedEscrowAmount() public view returns (uint256) {
        return STAKING_REWARDS.escrowedBalanceOf(address(this));
    }

    /// @return staked amount not in escrow
    function getStakedNonEscrowAmount() public view returns (uint256) {
        return STAKING_REWARDS.nonEscrowedBalanceOf(address(this));
    }

    /// @return total staked
    function getTotalStaked() public view returns (uint256) {
        return STAKING_REWARDS.balanceOf(address(this));
    }

    /// @return released total amount
    /// @return claimed amount
    /// @return available amount
    /// @return unreleased amount
    /// @return clawed back amount
    /// @return remainingTime left
    function getPackageStatus()
        public
        view
        returns (
            uint256 released,
            uint256 claimed,
            uint256 available,
            uint256 unreleased,
            uint256 clawed,
            uint256 remainingTime
        )
    {
        released = getAmountReleased();
        claimed = amountClaimed;
        available = getAmountAvailable();
        unreleased = getAmountUnreleased();
        clawed = amountClawedBack;
        remainingTime = getRemainingTime();
    }

    /// @return time remaining before the package is fully unlocked
    function getRemainingTime() public view returns (uint256) {
        uint256 timePassed = block.timestamp - startDate;
        if (timePassed >= duration || packageIsVoid()) {
            return 0;
        } else {
            return duration - timePassed;
        }
    }

    /// @return based on time, how many tokens would be eligible for vesting
    /// @dev tokens returned may have already been vested
    function getAmountReleased() public view returns (uint256) {
        uint256 count =
            (vestingAmount * (block.timestamp - startDate)) / duration;
        return count > vestingAmount ? vestingAmount : count;
    }

    /// @return how many tokens are still eligible to be released
    function getAmountUnreleased() public view returns (uint256) {
        if (packageIsVoid()) {
            return 0;
        } else {
            return vestingAmount - getAmountReleased();
        }
    }

    /// @notice get number of eligble tokens that can be vested
    function getAmountAvailable() public view returns (uint256) {
        /// @dev if owner has clawed back tokens then those will
        /// never be eligible for cc to claim, thus we do
        /// not calculate eligibleTokens based on
        /// getAmountReleased()
        if (packageIsVoid()) {
            return vestingAmount - amountClawedBack - amountClaimed;
        } else {
            return getAmountReleased() - amountClaimed;
        }
    }

    /// @notice see if package is void (clawed back)
    /// @return bool with true meaning package is void
    function packageIsVoid() public view returns (bool) {
        return amountClawedBack != 0;
    }

    /*//////////////////////////////////////////////////////////////
                            PACKAGE LOGIC
    //////////////////////////////////////////////////////////////*/

    /// @notice approves operator on behalf of beneficiary
    function approveOperator(address _operator, bool _approved)
        external
        onlyBeneficiaryThenOwnerAfterClawback
    {
        STAKING_REWARDS.approveOperator(_operator, _approved);
    }

    /// @notice receive USDC and puts rewards in escrow on behalf of beneficiary
    function harvestRewards() external onlyBeneficiary {
        _harvestRewards(msg.sender);
    }

    /// @notice receive USDC to specific address and puts rewards in escrow on behalf of beneficiary
    function harvestRewardsTo(address account) external onlyBeneficiary {
        _harvestRewards(account);
    }

    /// @notice transfers escrowed rewards NFT to address
    /// @param _entryIDs: escrow entry id('s)
    /// @param _address: address NFT(s) is sent to
    function transferAccruedRewards(
        uint256[] calldata _entryIDs,
        address _address
    ) external onlyBeneficiary {
        REWARD_ESCROW.bulkTransferFrom(address(this), _address, _entryIDs);
    }

    /// @notice approve an operator to transfer newly minted rewards
    /// @param _operator: address of operator
    /// @param _approved: bool indicating approval
    function setApprovalForAll(address _operator, bool _approved)
        external
        onlyBeneficiary
    {
        REWARD_ESCROW.setApprovalForAll(_operator, _approved);
    }

    /// @notice harvest rewards and stake them on behalf of beneficiary,
    /// also send the USDC to the beneficiary (msg.sender)
    function compoundRewards() external onlyBeneficiaryThenOwnerAfterClawback {
        _compoundRewards(msg.sender);
    }

    /// @notice harvest rewards and stake them on behalf of beneficiary,
    /// also send the USDC to a specific address
    function compoundRewardsTo(address account)
        external
        onlyBeneficiaryThenOwnerAfterClawback
    {
        _compoundRewards(account);
    }

    /// @notice stakes escrowed $KWENTA
    function stakeEscrowed() external onlyBeneficiaryThenOwnerAfterClawback {
        _stakeEscrowed();
    }

    function unstakeEscrow(uint256 amount) external onlyBeneficiary {
        STAKING_REWARDS.unstakeEscrow(amount);
    }

    /// @notice vest escrowed $KWENTA at any point when available
    /// @param _entryIDs: escrow entry id('s)
    /// @param _address: address vested $KWENTA is sent to
    function vestEscrowed(uint256[] calldata _entryIDs, address _address)
        external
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
    function vest(address _address) external onlyBeneficiary {
        if (block.timestamp <= deploymentTime + LOCK_PERIOD) {
            revert PackageLocked();
        }

        // get count of eligible tokens that can be vested
        uint256 amountAvailable = getAmountAvailable();

        // ensure tokens are available to vest
        if (amountAvailable == 0) revert NoEligibleTokens();

        // update internal accounting of beneficiary vested tokens
        amountClaimed = amountClaimed + amountAvailable;

        // vest token(s) (i.e. unstake it and send to this address)
        STAKING_REWARDS.unstake(amountAvailable);

        // send vested $KWENTA to _address
        KWENTA.transfer(_address, KWENTA.balanceOf(address(this)));
    }

    /// @notice unstakes ALL $KWENTA
    /// @param _address: address vested $KWENTA is sent to
    function vestAll(address _address) external onlyBeneficiary {
        // get all staked tokens that can be vested
        // this doesnt include staked escrow
        uint256 amountAvailable = getStakedNonEscrowAmount();

        // ensure tokens are available to vest
        if (amountAvailable == 0) revert NoEligibleTokens();

        // update internal accounting of beneficiary vested tokens
        amountClaimed = amountClaimed + amountAvailable;

        // vest token(s) (i.e. unstake it and send to this address)
        STAKING_REWARDS.unstake(amountAvailable);

        // send vested $KWENTA to _address
        KWENTA.transfer(_address, KWENTA.balanceOf(address(this)));
    }

    function _compoundRewards(address account) internal {
        STAKING_REWARDS.compound();
        USDC.transfer(account, USDC.balanceOf(address(this)));
    }

    function _harvestRewards(address account) internal {
        STAKING_REWARDS.getReward();
        USDC.transfer(account, USDC.balanceOf(address(this)));
    }

    function _stakeEscrowed() internal {
        // determine unstaked amount in escrow
        uint256 unstakedEscrow = getNonStakedEscrowAmount();

        // attempt to stake escrow amount generated above
        /// @dev StakingRewards will throw if amount is zero
        /// or value exceeds what is available to stake
        STAKING_REWARDS.stakeEscrow(unstakedEscrow);
    }

    function setDelegate(address _delegate) external onlyBeneficiary {
        SNAPSHOT_DELEGATION.setDelegate(DELEGATE_ID, _delegate);
    }

    function clearDelegate() external onlyBeneficiary {
        SNAPSHOT_DELEGATION.clearDelegate(DELEGATE_ID);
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

    /// @notice update beneficiary address by adminDAO
    /// @param _newBeneficiary: address for new beneficiary
    function rescueBeneficiary(address _newBeneficiary) external onlyOwner {
        beneficiary = _newBeneficiary;
    }

    /// @notice A package can be fully revoked and all funds reclaimed by the owner within the first 1 week
    /// @notice this is in case the admin dao accidentally creates a package with incorrect data such as a wrong start date
    function voidPackage() external onlyOwner {
        if (block.timestamp > deploymentTime + LOCK_PERIOD) {
            revert PackageUnlocked();
        }
        if (packageIsVoid()) revert CanOnlyClawBackOnce();

        /// @dev amount claimed will always be zero, as nothing can be vested with the package locked
        assert(amountClaimed == 0);

        amountClawedBack = vestingAmount;
    }

    /// @notice clawing back will unstake $KWENTA and return $KWENTA to the owner
    /// @dev can only be called by AdminDAO (i.e. owner)
    /// @dev does NOT include unclaimed KWENTA which is eligible for vesting
    function initiateClawback() external onlyOwner {
        // ensure only called once
        if (packageIsVoid()) revert CanOnlyClawBackOnce();

        // based on time, how many tokens would be eligible for cc
        uint256 released = getAmountReleased();

        // cannot clawback if all tokens are eligible to vest
        if (released == vestingAmount) revert AllTokensEligible();

        // count of tokens which are not eligible for cc to vest and can be clawed back
        uint256 outstanding = vestingAmount - released;

        // update internal accounting of owner vesting
        amountClawedBack = outstanding;
    }

    /// @notice Withdraws the clawed back funds to the owner.
    /// @dev Only the owner can call this function.
    /// @dev The clawback must have been initiated and the funds must not have been withdrawn before.
    function withdrawClawedbackFunds() external onlyOwner {
        if (amountClawedBack == 0) revert ClawbackNotInitiated();
        if (clawbackFundsWithdrawn) revert CanOnlyClawBackOnce();

        clawbackFundsWithdrawn = true;

        // vest token(s) (i.e. unstake it and send to this address)
        STAKING_REWARDS.unstake(amountClawedBack);

        // send vested $KWENTA to _address
        KWENTA.transfer(owner, amountClawedBack);
    }
}
