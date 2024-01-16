// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.18;

import {RewardEscrowV2} from "../lib/token/contracts/RewardEscrowV2.sol";
import {StakingRewardsV2} from "../lib/token/contracts/StakingRewardsV2.sol";
import {Ownable2Step} from "lib/openzeppelin-contracts/contracts/access/Ownable2Step.sol";

/// @title Staking Manager
/// @author Thomas Harper
/// @notice Allows the compounding of multiple staking positions (such as vesting contracts)
/// @notice with a single click!
contract StakingManager is Ownable2Step {
    /*//////////////////////////////////////////////////////////////
                               IMMUTABLES
    //////////////////////////////////////////////////////////////*/

    StakingRewardsV2 public immutable stakingRewardsV2;
    RewardEscrowV2 public immutable rewardEscrowV2;

    /*//////////////////////////////////////////////////////////////
                                 STATE
    //////////////////////////////////////////////////////////////*/

    /// @notice addresses of operators for the compounding functions
    mapping(address => bool) public operators;

    /// @notice addresses of staking positions (EOAs or vesting contracts) owned by the owner
    address[] public stakers;

    /*//////////////////////////////////////////////////////////////
                              CONSTRUCTOR
    //////////////////////////////////////////////////////////////*/

    /// @param _stakingRewardsV2: address of the StakingRewardsV2 contract
    /// @param _owner: address of the owner
    constructor(address _stakingRewardsV2, address _owner) {
        stakingRewardsV2 = StakingRewardsV2(_stakingRewardsV2);
        rewardEscrowV2 = RewardEscrowV2(
            address(stakingRewardsV2.rewardEscrow())
        );
        _transferOwnership(_owner);
    }

    /*//////////////////////////////////////////////////////////////
                               MODIFIERS
    //////////////////////////////////////////////////////////////*/

    /// @notice only the owner or an operator can call this function
    modifier onlyOperator() {
        if (msg.sender == owner() || operators[msg.sender]) {
            _;
        } else {
            revert Unauthorized();
        }
    }

    /*//////////////////////////////////////////////////////////////
                             OPERATOR LOGIC
    //////////////////////////////////////////////////////////////*/

    /// @notice sets an operator
    /// @param _operator: address of the operator
    function addOperator(address _operator) external onlyOwner {
        operators[_operator] = true;
    }

    /// @notice removes an operator
    /// @param _operator: address of the operator
    function removeOperator(address _operator) external onlyOwner {
        delete operators[_operator];
    }

    /*//////////////////////////////////////////////////////////////
                              STAKER LOGIC
    //////////////////////////////////////////////////////////////*/

    /// @notice returns the number of stakers
    /// @return number of stakers
    function numStakers() external view returns (uint256) {
        return stakers.length;
    }

    /// @notice returns the stakers
    /// @return stakers
    function viewStakers() external view returns (address[] memory) {
        return stakers;
    }

    /// @notice sets the stakers
    /// @param _stakers: array of stakers
    function setStakers(address[] memory _stakers) external onlyOwner {
        stakers = _stakers;
    }

    /// @notice adds a staker
    /// @param _staker: address of the staker
    function addStaker(address _staker) external onlyOwner {
        stakers.push(_staker);
    }

    /// @notice removes a staker
    /// @param _staker: address of the staker to remove
    function removeStaker(address _staker) external onlyOwner {
        for (uint256 i = 0; i < stakers.length; i++) {
            if (stakers[i] == _staker) {
                stakers[i] = stakers[stakers.length - 1];
                stakers.pop();
                break;
            }
        }
    }

    /*//////////////////////////////////////////////////////////////
                           COMPOUNDING LOGIC
    //////////////////////////////////////////////////////////////*/

    /*
    You cannot use these function until the appropriate approvals are setup.

    1) You must approve this contract as a StakingRewardsV2 operator for all stakers
        i) For vesting contracts call vestingBase3.approveOperator(stakingManager, true) from the beneficiary
        ii) For EOAs call stakingRewardsV2.approveOperator(stakingManager, true) from the EOA
    2) For multiCompoundTo you must also approve the transfer of escrow entries
        i) For vesting contracts call vestingBase3.setApprovalForAll(stakingManager, true) from the beneficiary
        ii) For EOAs call rewardEscrowV2.setApprovalForAll(stakingManager, true) from the EOA
    */

    /// @notice compounds rewards for all staking positions
    function multiCompound() external onlyOperator {
        for (uint256 i = 0; i < stakers.length; i++) {
            stakingRewardsV2.compoundOnBehalf(stakers[i]);
        }
    }

    /// @notice compounds rewards for all staking positions and transfers them to the given address
    /// @param _to: address to transfer the rewards to
    function multiCompoundTo(address _to) external onlyOperator {
        uint256 nextEntryId = rewardEscrowV2.nextEntryId();

        for (uint256 i = 0; i < stakers.length; i++) {
            address staker = stakers[i];
            stakingRewardsV2.getRewardOnBehalf(staker);

            if (staker != _to) {
                rewardEscrowV2.transferFrom(staker, _to, nextEntryId + i);
            }
        }
        uint256 unstakedEscrow = stakingRewardsV2.unstakedEscrowedBalanceOf(
            _to
        );
        stakingRewardsV2.stakeEscrowOnBehalf(_to, unstakedEscrow);
    }

    /*//////////////////////////////////////////////////////////////
                                 ERRORS
    //////////////////////////////////////////////////////////////*/

    /// @notice error thrown when non-owner/operator attempts to compound
    error Unauthorized();
}
