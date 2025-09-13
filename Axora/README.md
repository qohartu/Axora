# Axora Smart Contract

A decentralized drone fleet management and mission validation system built on the Stacks blockchain.

## Overview

Axora is a smart contract that enables decentralized management of drone fleets through blockchain technology. It provides a trustless system for drone deployment, mission execution, peer validation, and automated reward distribution.

## Features

- **Decentralized Drone Fleet Management**: Deploy and manage drones on the blockchain
- **Mission Validation System**: Peer-to-peer mission validation with consensus mechanism
- **Fuel Management**: STX-based fuel system for drone operations
- **Automated Rewards**: Smart contract-based bounty system for successful missions
- **Flight Scoring**: Performance tracking for drone pilots
- **Emergency Controls**: Fleet commander override capabilities

## Contract Architecture

### Core Components

1. **Drone Fleet Registry**: Tracks all deployed drones and their operational status
2. **Mission Logs**: Records all missions and their validation status
3. **Pilot Registry**: Maps pilots to their assigned drones
4. **Validation System**: Peer validation mechanism for mission verification
5. **Fuel Management**: STX-based fuel reserves for drone operations

## Getting Started

### Prerequisites

- Stacks wallet with STX tokens
- Clarinet CLI for local development and testing
- Basic understanding of Clarity smart contracts

### Deployment

1. Clone or download the contract file
2. Deploy to Stacks testnet or mainnet using Clarinet:

```bash
clarinet deployments apply --devnet
```

### Initial Setup

The contract automatically designates the deploying address as the `FLEET_COMMANDER` with administrative privileges.

## Core Functions

### For Drone Operators

#### Deploy a Drone

Register a new drone in the fleet with initial fuel deposit:

```clarity
(contract-call? .skyguard deploy-drone u1000000) ;; 1 STX minimum fuel
```

**Parameters:**
- `fuel-deposit`: Amount of STX in microSTX (minimum 1,000,000 microSTX = 1 STX)

**Returns:** Drone serial number

#### Launch a Mission

Submit a mission for validation by other pilots:

```clarity
(contract-call? .skyguard launch-mission 0x1234567890abcdef...) ;; mission hash
```

**Parameters:**
- `mission-hash`: 32-byte hash representing mission data

**Returns:** Mission code for tracking

#### Refuel Drone

Add additional fuel to your drone:

```clarity
(contract-call? .skyguard refuel-drone u500000) ;; 0.5 STX
```

**Parameters:**
- `additional-fuel`: Amount of STX to add in microSTX

#### Collect Mission Bounty

Claim rewards for successfully validated missions:

```clarity
(contract-call? .skyguard collect-bounty u1) ;; mission code
```

**Parameters:**
- `mission-code`: ID of the validated mission

### For Validators

#### Validate Missions

Review and validate missions launched by other pilots:

```clarity
(contract-call? .skyguard validate-mission u1 true) ;; mission code, success status
```

**Parameters:**
- `mission-code`: ID of the mission to validate
- `mission-success`: Boolean indicating mission success

**Requirements:**
- Must own an operational drone
- Cannot validate own missions
- Each pilot can only validate a mission once

### Administrative Functions

#### Ground Drone (Emergency)

Disable a drone's operations (Fleet Commander or drone owner only):

```clarity
(contract-call? .skyguard ground-drone u1) ;; drone serial
```

## Read-Only Functions

### Drone Information

```clarity
;; Get drone details by serial number
(contract-call? .skyguard get-drone-info u1)

;; Get drone owned by specific pilot
(contract-call? .skyguard get-pilot-drone 'SP1234...)

;; Get fuel reserves for a drone
(contract-call? .skyguard get-fuel-reserves u1)
```

### Mission Information

```clarity
;; Get mission details
(contract-call? .skyguard get-mission-info u1)

;; Check if mission is validated
(contract-call? .skyguard is-mission-validated u1)

;; Get specific validation record
(contract-call? .skyguard get-mission-validation u1 'SP1234...)
```

### Fleet Statistics

```clarity
;; Get overall fleet statistics
(contract-call? .skyguard get-fleet-stats)
```

Returns:
- Active drones count
- Completed missions count
- Next drone serial number
- Next mission code

## Economic Model

### Costs

- **Minimum Fuel Deposit**: 1 STX (1,000,000 microSTX)
- **Mission Launch**: Gas fees only
- **Validation**: Gas fees only

### Rewards

- **Mission Bounty**: 0.1 STX (100,000 microSTX) per validated mission
- **Flight Score**: +10 points per successful mission

### Validation Requirements

- Missions require **3 validator confirmations** for completion
- Validators must own operational drones
- Self-validation is prohibited

## Data Structures

### Drone Record

```clarity
{
  pilot: principal,           ;; Drone owner's address
  fuel-reserve: uint,         ;; Available fuel in microSTX
  flight-score: uint,         ;; Accumulated performance score
  is-operational: bool,       ;; Operational status
  deployment-time: uint,      ;; Block height when deployed
  last-mission: uint          ;; Block height of last activity
}
```

### Mission Record

```clarity
{
  lead-pilot: principal,      ;; Mission initiator
  drone-serial: uint,         ;; Drone used for mission
  mission-hash: (buff 32),    ;; Mission data hash
  is-validated: bool,         ;; Validation status
  validation-count: uint,     ;; Number of validations received
  launch-time: uint,          ;; Block height when launched
  bounty-collected: bool      ;; Whether bounty was claimed
}
```

## Error Codes

| Code | Error | Description |
|------|-------|-------------|
| u100 | `ERR_COMMANDER_ONLY` | Function restricted to fleet commander |
| u101 | `ERR_DRONE_NOT_FOUND` | Drone or record doesn't exist |
| u102 | `ERR_DRONE_EXISTS` | Drone already exists or duplicate action |
| u103 | `ERR_INSUFFICIENT_FUEL` | Not enough fuel for operation |
| u104 | `ERR_INVALID_MISSION` | Mission doesn't exist or invalid |
| u105 | `ERR_DRONE_OFFLINE` | Drone is not operational |
| u106 | `ERR_ACCESS_DENIED` | Insufficient permissions |
| u107 | `ERR_INVALID_FUEL_AMOUNT` | Invalid fuel amount specified |

## Security Considerations

### Access Control

- **Fleet Commander**: Can ground any drone in emergencies
- **Drone Pilots**: Can only manage their own drones
- **Validators**: Must own operational drones to validate missions

### Validation Security

- Prevents self-validation of missions
- Requires consensus from 3 independent validators
- One validation per validator per mission

### Economic Security

- Minimum fuel requirements prevent spam
- Fuel deposits create economic commitment
- Bounty system incentivizes honest validation

## Development and Testing

### Local Development

1. Install Clarinet:
```bash
curl -L https://github.com/hirosystems/clarinet/releases/download/v1.7.0/clarinet-linux-x64.tar.gz | tar xz
```

2. Initialize project:
```bash
clarinet new skyguard-project
cd skyguard-project
```

3. Add the contract to `contracts/skyguard.clar`

4. Run tests:
```bash
clarinet test
```

### Test Scenarios

Key testing scenarios should include:

- Drone deployment with various fuel amounts
- Mission launch and validation workflows
- Multi-validator consensus mechanism
- Bounty collection and distribution
- Emergency grounding procedures
- Edge cases and error conditions

## Deployment Checklist

- [ ] Contract deployed to target network
- [ ] Fleet commander permissions verified
- [ ] Minimum fuel constants configured correctly
- [ ] Bounty amounts set appropriately
- [ ] Emergency procedures documented
- [ ] Integration with frontend/API tested

## Contributing

When contributing to SkyGuard:

1. Follow Clarity best practices
2. Ensure comprehensive test coverage
3. Document all public functions
4. Consider gas optimization
5. Maintain security standards