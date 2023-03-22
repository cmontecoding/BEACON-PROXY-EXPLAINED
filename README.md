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
src
├── VestingBase.sol
├── VestingBase2.sol
└── VestingFactory.sol
```

## Code Coverage

```
| File                       | % Lines         | % Statements    | % Branches     | % Funcs         |
|----------------------------|-----------------|-----------------|----------------|-----------------|
| src/VestingBase2.sol       | 100.00% (27/27) | 100.00% (34/34) | 100.00% (8/8)  | 100.00% (10/10) |
| src/VestingFactory.sol     | 100.00% (16/16) | 100.00% (23/23) | 83.33% (5/6)   | 100.00% (3/3)   |
```

## Run tests
```
forge test --fork-url $(grep OPTIMISM_RPC_URL .env | cut -d '=' -f2) --gas-report -vvv
```

## Run coverage
```
forge coverage --fork-url $(grep OPTIMISM_RPC_URL .env | cut -d '=' -f2) 
```

## Deployment Addresses

#### Optimism
VestingFactory
> 0x7D840210cB8FB67Ba6394C675dde3408BE3aeCff

#### Optimism Goerli
VestingFactory 
> 0xb3E58002aAf9d21a39a19DB784f10c30c9e5bE76