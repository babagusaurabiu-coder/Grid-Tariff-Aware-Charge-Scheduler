# Grid-Tariff-Aware-Charge-Scheduler

A blockchain-based smart contract system for optimizing electric vehicle (EV) charging schedules based on grid feeder capacity, dynamic electricity tariffs, and fair slot allocation.

## Overview

The Grid-Tariff-Aware-Charge-Scheduler is a decentralized solution designed to address the challenges of EV charging infrastructure management. By leveraging blockchain technology and smart contracts, the system ensures transparent, fair, and efficient allocation of charging resources while optimizing costs based on time-of-use (TOU) tariffs and real-time pricing.

## Problem Statement

As electric vehicle adoption accelerates, charging infrastructure faces several critical challenges:

- **Grid Capacity Constraints**: Feeders have limited capacity and can become overloaded during peak demand
- **Dynamic Pricing**: Electricity costs vary throughout the day based on demand and supply
- **Fair Access**: Multiple users compete for limited charging slots
- **Congestion Management**: Uncoordinated charging can lead to grid instability
- **Transparency**: Users need verifiable information about feeder capacity and pricing

## Solution Architecture

The system consists of three interconnected smart contracts:

### 1. Feeder Telemetry Attestor
Provides cryptographically signed proofs of feeder capacity and real-time meter readings. This contract ensures that all capacity claims are verifiable and tamper-proof.

**Key Features:**
- Records and attests feeder capacity limits
- Provides signed meter readings for verification
- Maintains historical telemetry data
- Enables trustless capacity verification

### 2. Tariff Oracle
Manages time-of-use (TOU) and real-time electricity pricing with versioning support. The oracle provides reliable, verifiable pricing information for optimal charging cost calculations.

**Key Features:**
- Publishes TOU rate schedules
- Updates real-time pricing data
- Maintains price history with versioning
- Enables cost-optimized charging decisions

### 3. Slot Scheduler
Implements fair allocation algorithms and congestion avoidance mechanisms. This contract coordinates charging requests to prevent grid overload while ensuring equitable access.

**Key Features:**
- Manages charging slot reservations
- Implements priority and fairness algorithms
- Prevents feeder congestion
- Coordinates with telemetry and pricing data
- Enables optimized charging windows

## Benefits

- **Cost Optimization**: Schedule charging during low-tariff periods to minimize electricity costs
- **Grid Stability**: Prevent overload by respecting feeder capacity limits
- **Fair Access**: Transparent, blockchain-based allocation ensures equitable access
- **Verifiability**: All capacity and pricing data are cryptographically attested
- **Decentralization**: No single point of failure or control
- **Transparency**: All rules and data are publicly auditable on the blockchain

## Use Cases

1. **Residential EV Charging**: Homeowners optimize charging schedules based on TOU rates
2. **Commercial Fleets**: Fleet operators coordinate charging to minimize demand charges
3. **Public Charging Stations**: Fair slot allocation for competing users
4. **Grid Operators**: Monitor and manage load distribution
5. **Energy Retailers**: Implement dynamic pricing strategies

## Technical Stack

- **Blockchain Platform**: Stacks blockchain
- **Smart Contract Language**: Clarity
- **Development Framework**: Clarinet
- **Data Verification**: Cryptographic attestations

## Getting Started

### Prerequisites

- Clarinet installed
- Stacks wallet for contract deployment
- Basic understanding of Clarity smart contracts

### Installation

```bash
# Clone the repository
git clone https://github.com/babagusaurabiu-coder/Grid-Tariff-Aware-Charge-Scheduler.git

# Navigate to project directory
cd Grid-Tariff-Aware-Charge-Scheduler

# Check contract syntax
clarinet check
```

### Testing

```bash
# Run all contract tests
clarinet test

# Run specific contract tests
clarinet test tests/feeder-telemetry-attestor_test.ts
clarinet test tests/tariff-oracle_test.ts
clarinet test tests/slot-scheduler_test.ts
```

### Deployment

```bash
# Deploy to devnet
clarinet integrate

# Deploy to testnet
clarinet deploy --testnet

# Deploy to mainnet
clarinet deploy --mainnet
```

## Smart Contract Interactions

### Feeder Telemetry Attestor
```clarity
;; Register feeder capacity
(contract-call? .feeder-telemetry-attestor register-feeder-capacity feeder-id capacity)

;; Submit meter reading
(contract-call? .feeder-telemetry-attestor submit-meter-reading feeder-id reading signature)

;; Verify capacity proof
(contract-call? .feeder-telemetry-attestor verify-capacity-proof feeder-id)
```

### Tariff Oracle
```clarity
;; Publish TOU schedule
(contract-call? .tariff-oracle publish-tou-schedule schedule-data)

;; Update real-time price
(contract-call? .tariff-oracle update-realtime-price price timestamp)

;; Get current rate
(contract-call? .tariff-oracle get-current-rate time-period)
```

### Slot Scheduler
```clarity
;; Request charging slot
(contract-call? .slot-scheduler request-slot feeder-id start-time duration)

;; Confirm reservation
(contract-call? .slot-scheduler confirm-reservation reservation-id)

;; Cancel slot
(contract-call? .slot-scheduler cancel-slot reservation-id)
```

## Project Structure

```
Grid-Tariff-Aware-Charge-Scheduler/
├── contracts/
│   ├── feeder-telemetry-attestor.clar
│   ├── tariff-oracle.clar
│   └── slot-scheduler.clar
├── tests/
│   ├── feeder-telemetry-attestor_test.ts
│   ├── tariff-oracle_test.ts
│   └── slot-scheduler_test.ts
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── Clarinet.toml
├── package.json
└── README.md
```

## Security Considerations

- All feeder capacity attestations are cryptographically signed
- Price updates are versioned to prevent manipulation
- Slot allocations are immutable once confirmed
- Access control mechanisms prevent unauthorized modifications
- Historical data is preserved for auditability

## Roadmap

- **Phase 1**: Core contract deployment and testing
- **Phase 2**: Integration with real feeder telemetry systems
- **Phase 3**: Mobile application for end users
- **Phase 4**: Integration with utility billing systems
- **Phase 5**: Cross-chain support for broader adoption

## Contributing

Contributions are welcome! Please follow these guidelines:

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass with `clarinet test`
5. Submit a pull request with detailed description

## License

This project is licensed under the MIT License.

## Contact

- **Project Maintainer**: babagusaurabiu-coder
- **Email**: babagusaurabiu@gmail.com
- **GitHub**: https://github.com/babagusaurabiu-coder

## Acknowledgments

- Stacks blockchain community
- Clarity smart contract developers
- Electric vehicle infrastructure researchers
- Grid operators providing technical insights

---

*Built with ❤️ for a sustainable energy future*
