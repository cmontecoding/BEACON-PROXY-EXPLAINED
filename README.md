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


## Upgradability

CC Vesting contracts are upgradable. This is achieved using a beaconproxy pattern. The ```VestingBase```
contract is the implementation and ```VestingProxy``` is the proxy. The ```VestingProxy``` contract is the
contract deployed by the ```FactoryBeacon``` and what CC's interact with. The ```VestingProxy``` delegates all calls
to the current implemenation (```VestingBase```) defined by the ```FactoryBeacon```. The ```VestingBase``` can be upgraded
by deploying a ```VestingBaseV2``` and telling the ```FactoryBeacon``` to point to the new implementation. That will upgrade
all new and current ```VestingProxy``` contracts.   

```FactoryBeacon``` will only be accessible by the owner (AdminDAO) to ensure safety of ```VestingProxy``` contracts.


CC Vesting Smart Contracts
> abi's for each contract can be found in the `abi` folder

## Contracts

```
src
├── VestingBase.sol
├── VestingBase2.sol
├── VestingBase3.sol
├── VestingFactory.sol
└── VestingFactoryBeacon.sol
```

## Code Coverage

```
| File                         | % Lines         | % Statements    | % Branches      | % Funcs         |
|------------------------------|-----------------|-----------------|-----------------|-----------------|
| src/VestingBase3.sol         | 100.00% (55/55) | 100.00% (64/64) | 100.00% (14/14) | 100.00% (21/21) |
| src/VestingFactoryBeacon.sol | 100.00% (16/16) | 100.00% (23/23) | 83.33% (5/6)    | 100.00% (3/3)   |
```

## Run tests
```
forge test --fork-url $(grep OPTIMISM_GOERLI_RPC_URL .env | cut -d '=' -f2) --gas-report -vvv
```

## Run coverage
```
forge coverage --fork-url $(grep OPTIMISM_GOERLI_RPC_URL .env | cut -d '=' -f2) 
```

## Deployment Addresses

#### Optimism
VestingFactory (for VestingBase2)
> 0x769a0246afecba504389d0d295cae4bc951daa8e

VestingFactory (for VestingBase)
> 0x7D840210cB8FB67Ba6394C675dde3408BE3aeCff

VestingFactoryBeacon (for VestingBase3)
> 0x03C926329D432e2f7a2e99212183bfD055401551

VestingBase3 (for VestingBase3)
> 0xD6fc79c3De003494c4D26Aa1df41dE926C3e4C1F

#### Optimism Goerli
VestingFactory 
> 0xf37b7e3933d3b8b1eec60112ac073fc7d3b5cb9e