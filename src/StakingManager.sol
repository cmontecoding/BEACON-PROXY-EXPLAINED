// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.18;

import {RewardEscrowV2} from "../lib/token/contracts/RewardEscrowV2.sol";
import {StakingRewardsV2} from "../lib/token/contracts/StakingRewardsV2.sol";
import {Ownable2Step} from "lib/openzeppelin-contracts/contracts/access/Ownable2Step.sol";

/// @title Staking Manager
/// @author Thomas Harper
/// @notice Helps when managing multiple vesting contracts and staking position
contract StakingManager is Ownable2Step {
    /*//////////////////////////////////////////////////////////////
                               IMMUTABLES
    //////////////////////////////////////////////////////////////*/

    StakingRewardsV2 public immutable stakingRewardsV2;
    RewardEscrowV2 public immutable rewardEscrowV2;

    /*//////////////////////////////////////////////////////////////
                                 STATE
    //////////////////////////////////////////////////////////////*/

    mapping(address => bool) public operators;
    address[] public stakers;

    /*//////////////////////////////////////////////////////////////
                              CONSTRUCTOR
    //////////////////////////////////////////////////////////////*/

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

    function addOperator(address _operator) external onlyOwner {
        operators[_operator] = true;
    }

    function removeOperator(address _operator) external onlyOwner {
        delete operators[_operator];
    }

    /*//////////////////////////////////////////////////////////////
                              STAKER LOGIC
    //////////////////////////////////////////////////////////////*/

    function numStakers() external view returns (uint256) {
        return stakers.length;
    }

    function viewStakers() external view returns (address[] memory) {
        return stakers;
    }

    function setStakers(address[] memory _stakers) external onlyOwner {
        stakers = _stakers;
    }

    function addStaker(address _staker) external onlyOwner {
        stakers.push(_staker);
    }

    /*//////////////////////////////////////////////////////////////
                           COMPOUNDING LOGIC
    //////////////////////////////////////////////////////////////*/

    function removeStaker(address _staker) external onlyOwner {
        for (uint256 i = 0; i < stakers.length; i++) {
            if (stakers[i] == _staker) {
                stakers[i] = stakers[stakers.length - 1];
                stakers.pop();
                break;
            }
        }
    }

    function multiCompound() external onlyOperator {
        for (uint256 i = 0; i < stakers.length; i++) {
            stakingRewardsV2.compoundOnBehalf(stakers[i]);
        }
    }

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

    error Unauthorized();
}
