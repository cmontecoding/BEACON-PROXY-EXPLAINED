// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

import "@solmate/tokens/ERC20.sol";
import "@solmate/auth/Owned.sol";
import "@kwenta-token/interfaces/IStakingRewards.sol";
import "@kwenta-token/interfaces/IRewardEscrow.sol";
import "./VestingBase.sol";

/// @title CC Vesting Contract Factory
/// @author JaredBorders (jaredborders@pm.me)
/// @notice Deploys Vesting Base contracts for given addresses
contract VestingFactory is Owned {
    /*//////////////////////////////////////////////////////////////
                        CONSTANTS/IMMUTABLES
    //////////////////////////////////////////////////////////////*/

    /// @notice $KWENTA token address on OE
    ERC20 private immutable KWENTA;

    /// @notice Kwenta's StakingRewards contract
    IStakingRewards private immutable STAKING_REWARDS;

    /// @notice Kwenta's RewardEscrow contract
    IRewardEscrow private immutable REWARD_ESCROW;

    /*//////////////////////////////////////////////////////////////
                                STATE
    //////////////////////////////////////////////////////////////*/

    /// @notice addresses of EOA mapped to vesting contracts
    mapping(address => address) private ccVestingAddresses;

    /*//////////////////////////////////////////////////////////////
                                EVENTS
    //////////////////////////////////////////////////////////////*/

    /// @notice emitted when package is created by factory
    /// @param vestingBaseAddress: address of VestingBase contract
    /// @param beneficiary: CC address
    event PackageCreated(
        address indexed vestingBaseAddress,
        address indexed beneficiary
    );

    /*//////////////////////////////////////////////////////////////
                                ERRORS
    //////////////////////////////////////////////////////////////*/

    /// @notice array of packages must be non-empty
    error NoPackagesSpecified();

    /// @notice thrown when this contract has already
    /// created vesting package for given address
    /// @param vestingBaseAddress: address of VestingBase contract
    /// @param beneficiary: CC address
    error PackageAlreadyCreated(
        address vestingBaseAddress,
        address beneficiary
    );

    /// @notice thrown when owner attempts to tranfer $KWENTA and it fails
    error KwentaTransferFailed();

    /// @notice thrown when param lengths do not match
    error InvalidPackageParams();

    /*//////////////////////////////////////////////////////////////
                            CONSTRUCTOR
    //////////////////////////////////////////////////////////////*/

    /// @notice initialize $KWENTA and owner (which is the AdminDAO)
    /// @param _kwenta: $KWENTA token address on OE
    /// @param _adminDAO: owner address which creates packages
    /// @param _stakingRewards: Kwenta's StakingRewards contract
    /// @param _rewardEscrow: Kwenta's RewardEscrow contract
    constructor(
        address _kwenta,
        address _adminDAO,
        address _stakingRewards,
        address _rewardEscrow
    ) payable Owned(_adminDAO) {
        KWENTA = ERC20(_kwenta);
        STAKING_REWARDS = IStakingRewards(_stakingRewards);
        REWARD_ESCROW = IRewardEscrow(_rewardEscrow);
    }

    /*//////////////////////////////////////////////////////////////
                            VIEWS
    //////////////////////////////////////////////////////////////*/

    /// @return current $KWENTA balance
    function getContractBalance() external view returns (uint256) {
        return KWENTA.balanceOf(address(this));
    }

    /// @return cc's vesting contract address
    function getVestingBaseAddress(address _address)
        external
        view
        returns (address)
    {
        return ccVestingAddresses[_address];
    }

    /*//////////////////////////////////////////////////////////////
                            FACTORY LOGIC
    //////////////////////////////////////////////////////////////*/

    /// @notice create vesting package(s) for given account(s)
    /// @dev owner must approve contract to spend $KWENTA
    /// @param _beneficiary: defines vesting package(s) beneficiary
    /// @param _startDate: defines vesting package(s) startDate
    /// @param _vestingAmount: defines vesting package(s) vestingAmount
    /// @param _salt: random data used as an additional input to a one-way function (deploy)
    function createVestingPackage(
        address[] calldata _beneficiary,
        uint256[] calldata _startDate,
        uint256[] calldata _vestingAmount,
        uint256 _salt
    ) external payable onlyOwner {
        // number of cc vesting packages
        uint256 length = _beneficiary.length;

        // if lengths are zero, thow
        if (length == 0) revert NoPackagesSpecified();

        // if not all params are the same length, throw
        if (length != _startDate.length || length != _vestingAmount.length) {
            revert InvalidPackageParams();
        }

        // create VestingBase contract for each package
        do {
            unchecked {
                --length;
            }

            // ensure beneficiary is unique, else would overwrite package
            /// @dev design decision since contracts will be interacted with
            /// mostly via etherscan and we do not want to rely on events/
            /// subgraphs for keeping track of VestingBase addresses
            if (ccVestingAddresses[_beneficiary[length]] != address(0)) {
                revert PackageAlreadyCreated(
                    _beneficiary[length],
                    ccVestingAddresses[_beneficiary[length]]
                );
            }

            _createVestingPackage(
                _beneficiary[length],
                _startDate[length],
                _vestingAmount[length],
                _salt
            );
        } while (length != 0);
    }

    /// @notice create vesting package for given address
    /// @param _beneficiary: defines vesting package beneficiary
    /// @param _startDate: defines vesting package startDate
    /// @param _vestingAmount: defines vesting package vestingAmount
    /// @param _salt: random data used as an additional input to a one-way function (deploy)
    function _createVestingPackage(
        address _beneficiary,
        uint256 _startDate,
        uint256 _vestingAmount,
        uint256 _salt
    ) internal {
        // bytecode of contract to be deployed
        bytes memory base = abi.encodePacked(
            type(VestingBase).creationCode,
            abi.encode(
                address(STAKING_REWARDS),
                address(REWARD_ESCROW),
                address(KWENTA),
                owner,
                _beneficiary,
                _startDate,
                _vestingAmount
            )
        );

        // get a hash concatenating args passed to encodePacked
        bytes32 hash = keccak256(
            abi.encodePacked(
                bytes1(0xff), // 0
                address(this), // address of factory contract
                _salt, // a random salt
                keccak256(base) // bytecode of contract to be deployed
            )
        );

        // Cast last 20 bytes of hash to address
        address vbAddress = address(uint160(uint256(hash)));

        // transfer $KWENTA to new contract
        bool success = KWENTA.transferFrom(owner, vbAddress, _vestingAmount);

        // ensure owner has enough $KWENTA and transfer succeeded
        if (!success) {
            revert KwentaTransferFailed();
        }

        // This syntax is a newer way to invoke create2 without assembly, you just need to pass salt
        // https://docs.soliditylang.org/en/latest/control-structures.html#salted-contract-creations-create2
        VestingBase vb = new VestingBase{salt: bytes32(_salt)}({
            _stakingRewards: address(STAKING_REWARDS),
            _rewardEscrow: address(REWARD_ESCROW),
            _kwenta: address(KWENTA),
            _adminDAO: owner,
            _beneficiary: _beneficiary,
            _startDate: _startDate,
            _vestingAmount: _vestingAmount
        });

        // sanity check
        assert(address(vb) == vbAddress);

        // map beneficiary to VestingBase contract address
        ccVestingAddresses[_beneficiary] = vbAddress;

        // emit event
        emit PackageCreated(vbAddress, _beneficiary);
    }
}
