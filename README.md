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
script/TestnetDeploy.s.sol ^0.8.13
└── lib/forge-std/src/Script.sol >=0.6.0 <0.9.0
    ├── lib/forge-std/src/console.sol >=0.4.22 <0.9.0
    ├── lib/forge-std/src/console2.sol >=0.4.22 <0.9.0
    └── lib/forge-std/src/StdJson.sol >=0.6.0 <0.9.0
        └── lib/forge-std/src/Vm.sol >=0.6.0 <0.9.0
src/VestingBase.sol ^0.8.13
├── lib/solmate/src/tokens/ERC20.sol >=0.8.0
├── lib/solmate/src/auth/Owned.sol >=0.8.0
├── lib/token/contracts/interfaces/IStakingRewards.sol ^0.8.0
└── lib/token/contracts/interfaces/IRewardEscrow.sol ^0.8.0
src/VestingFactory.sol ^0.8.13
├── lib/solmate/src/tokens/ERC20.sol >=0.8.0
├── lib/solmate/src/auth/Owned.sol >=0.8.0
├── lib/token/contracts/interfaces/IStakingRewards.sol ^0.8.0
├── lib/token/contracts/interfaces/IRewardEscrow.sol ^0.8.0
└── src/VestingBase.sol ^0.8.13 (*)
test/VestingBase.t.sol ^0.8.13
├── lib/forge-std/src/Test.sol >=0.6.0 <0.9.0
│   ├── lib/forge-std/src/Script.sol >=0.6.0 <0.9.0 (*)
│   └── lib/forge-std/lib/ds-test/src/test.sol >=0.5.0
├── src/VestingBase.sol ^0.8.13 (*)
├── lib/solmate/src/tokens/ERC20.sol >=0.8.0
└── lib/solmate/src/auth/Owned.sol >=0.8.0
```

## Code Coverage

```
+----------------------------+--------------+--------------+---------------+--------------+
| File                       | % Lines      | % Statements | % Branches    | % Funcs      |
+=========================================================================================+
| script/TestnetDeploy.s.sol | 0.00% (0/3)  | 0.00% (0/4)  | 100.00% (0/0) | 0.00% (0/1)  |
|----------------------------+--------------+--------------+---------------+--------------|
| src/VestingBase.sol        | 0.00% (0/2)  | 0.00% (0/2)  | 100.00% (0/0) | 0.00% (0/10) |
|----------------------------+--------------+--------------+---------------+--------------|
| src/VestingFactory.sol     | 0.00% (0/14) | 0.00% (0/16) | 0.00% (0/4)   | 0.00% (0/4)  |
|----------------------------+--------------+--------------+---------------+--------------|
| Total                      | 0.00% (0/19) | 0.00% (0/22) | 0.00% (0/4)   | 0.00% (0/15) |
+----------------------------+--------------+--------------+---------------+--------------+
```

## Deployment Addresses

#### Optimism
tbd

#### Optimism Goerli
tbd