# veKwenta

[![Github Actions][gha-badge]][gha] 
[![Foundry][foundry-badge]][foundry] 
[![License: MIT][license-badge]][license]

[gha]: https://github.com/Kwenta/cc-vesting/actions
[gha-badge]: https://github.com/Kwenta/cc-vesting/actions/workflows/test.yml/badge.svg
[foundry]: https://getfoundry.sh/
[foundry-badge]: https://img.shields.io/badge/Built%20with-Foundry-FFDB1C.svg
[license]: https://opensource.org/licenses/MIT
[license-badge]: https://img.shields.io/badge/License-MIT-blue.svg


CC Vesting Smart Contracts

## Contracts

```
script/MainnetDeploy.s.sol ^0.8.13
├── lib/forge-std/src/Script.sol >=0.6.0 <0.9.0
│   ├── lib/forge-std/src/console.sol >=0.4.22 <0.9.0
│   ├── lib/forge-std/src/console2.sol >=0.4.22 <0.9.0
│   └── lib/forge-std/src/StdJson.sol >=0.6.0 <0.9.0
│       └── lib/forge-std/src/Vm.sol >=0.6.0 <0.9.0
└── src/VestingFactory.sol ^0.8.13
    ├── lib/solmate/src/tokens/ERC20.sol >=0.8.0
    ├── lib/solmate/src/auth/Owned.sol >=0.8.0
    ├── lib/token/contracts/interfaces/IStakingRewards.sol ^0.8.0
    ├── lib/token/contracts/interfaces/IRewardEscrow.sol ^0.8.0
    └── src/VestingBase.sol ^0.8.13
        ├── lib/solmate/src/tokens/ERC20.sol >=0.8.0
        ├── lib/solmate/src/auth/Owned.sol >=0.8.0
        ├── lib/token/contracts/interfaces/IStakingRewards.sol ^0.8.0
        └── lib/token/contracts/interfaces/IRewardEscrow.sol ^0.8.0
script/TestnetDeploy.s.sol ^0.8.13
├── lib/forge-std/src/Script.sol >=0.6.0 <0.9.0 (*)
└── src/VestingFactory.sol ^0.8.13 (*)
src/VestingBase.sol ^0.8.13 (*)
src/VestingFactory.sol ^0.8.13 (*)
test/Vesting.t.sol ^0.8.13
├── lib/forge-std/src/Test.sol >=0.6.0 <0.9.0
│   ├── lib/forge-std/src/Script.sol >=0.6.0 <0.9.0 (*)
│   └── lib/forge-std/lib/ds-test/src/test.sol >=0.5.0
├── src/VestingBase.sol ^0.8.13 (*)
├── src/VestingFactory.sol ^0.8.13 (*)
├── lib/token/contracts/RewardEscrow.sol ^0.8.0
│   ├── lib/token/contracts/utils/Owned.sol ^0.8.0
│   ├── lib/token/contracts/interfaces/IRewardEscrow.sol ^0.8.0
│   ├── lib/token/contracts/libraries/SafeDecimalMath.sol ^0.8.0
│   ├── lib/token/contracts/interfaces/IKwenta.sol ^0.8.0
│   │   └── lib/token/contracts/interfaces/IERC20.sol >=0.5.0 <0.9.0
│   └── lib/token/contracts/interfaces/IStakingRewards.sol ^0.8.0
└── lib/token/contracts/Kwenta.sol ^0.8.0
    ├── lib/token/contracts/utils/ERC20.sol ^0.8.0
    │   ├── lib/token/contracts/interfaces/IERC20.sol >=0.5.0 <0.9.0
    │   ├── lib/token/contracts/interfaces/IERC20Metadata.sol ^0.8.0
    │   │   └── lib/token/contracts/interfaces/IERC20.sol >=0.5.0 <0.9.0
    │   └── lib/token/contracts/utils/Context.sol ^0.8.0
    ├── lib/token/contracts/utils/Owned.sol ^0.8.0
    ├── lib/token/contracts/interfaces/ISupplySchedule.sol >=0.4.24
    └── lib/token/contracts/interfaces/IKwenta.sol ^0.8.0 (*)
```

## Code Coverage

```
+----------------------------+----------------+----------------+----------------+-----------------+
| File                       | % Lines        | % Statements   | % Branches     | % Funcs         |
+=================================================================================================+
| script/MainnetDeploy.s.sol | 0.00% (0/4)    | 0.00% (0/5)    | 100.00% (0/0)  | 0.00% (0/1)     |
|----------------------------+----------------+----------------+----------------+-----------------|
| script/TestnetDeploy.s.sol | 0.00% (0/4)    | 0.00% (0/5)    | 100.00% (0/0)  | 0.00% (0/1)     |
|----------------------------+----------------+----------------+----------------+-----------------|
| src/VestingBase.sol        | 91.18% (31/34) | 93.18% (41/44) | 78.57% (11/14) | 100.00% (11/11) |
|----------------------------+----------------+----------------+----------------+-----------------|
| src/VestingFactory.sol     | 93.75% (15/16) | 96.15% (25/26) | 70.00% (7/10)  | 100.00% (3/3)   |
|----------------------------+----------------+----------------+----------------+-----------------|
| Total                      | 79.31% (46/58) | 82.50% (66/80) | 75.00% (18/24) | 87.50% (14/16)  |
+----------------------------+----------------+----------------+----------------+-----------------+
```

## Deployment Addresses

#### Optimism
tbd

#### Optimism Goerli
tbd