# El Niño Supply Chain Disruption Index

A blockchain-based derivative system that hedges global trade disruptions by tracking El Niño Southern Oscillation (ENSO) phases and port congestion metrics.

## Overview

The El Niño Supply Chain Disruption Index combines climate data from ENSO indicators with real-time port logistics to create a parametric insurance product for global trade. When extreme weather patterns coincide with port congestion, payouts are triggered automatically via smart contracts.

## System Architecture

This project consists of three interconnected smart contracts built on the Stacks blockchain using Clarity:

### 1. ENSO Oracle (`enso-oracle.clar`)

Manages El Niño Southern Oscillation data including:
- **Niño 3.4 Index**: Sea surface temperature anomalies in the central Pacific
- **Oceanic Niño Index (ONI)**: 3-month running mean of SST anomalies
- **Probabilistic Outlooks**: Forecasted likelihood of El Niño, La Niña, or neutral conditions
- **Historical Data Storage**: Tracks monthly ENSO values and classifications

### 2. Port Logistics Contract (`port-logistics.clar`)

Tracks real-time port congestion metrics:
- **AIS Vessel Queue Length**: Number of vessels waiting at anchor
- **Dwell Time Indicators**: Average time containers spend at port
- **Port Status Monitoring**: Real-time congestion levels across major trade hubs
- **Threshold Alerts**: Automatic flagging when congestion exceeds critical levels

### 3. Trade Payouts Contract (`trade-payouts.clar`)

Executes parametric insurance logic:
- **Multi-Factor Triggering**: Payouts occur when both ENSO and congestion thresholds are met
- **Premium Collection**: Manages policy purchases and premium pools
- **Automated Settlements**: Distributes payouts when conditions are satisfied
- **Policy Management**: Tracks active policies, coverage amounts, and beneficiaries

## Use Cases

### Shipping Companies
Hedge against delays caused by El Niño weather patterns disrupting major trade routes.

### Agricultural Exporters
Protect against port bottlenecks during harvest seasons coinciding with adverse climate conditions.

### Supply Chain Managers
Mitigate financial risk from simultaneous climate and logistical disruptions affecting inventory delivery.

## How It Works

1. **Policy Purchase**: Users buy coverage by specifying trade routes, coverage amounts, and premium payments
2. **Data Monitoring**: Oracle contracts continuously update ENSO indicators and port congestion metrics
3. **Condition Evaluation**: System checks if both climate and logistics thresholds are breached
4. **Automatic Payout**: When trigger conditions are met, smart contract releases funds to policyholders
5. **Settlement**: Claims are settled on-chain without requiring manual intervention

## ENSO Classification

- **El Niño**: ONI ≥ +0.5°C (warmer Pacific waters)
- **La Niña**: ONI ≤ -0.5°C (cooler Pacific waters)
- **Neutral**: -0.5°C < ONI < +0.5°C

Severe trade disruptions typically occur during moderate to strong El Niño events (ONI > +1.0°C).

## Port Congestion Metrics

- **Low Congestion**: < 10 vessels queued, dwell time < 3 days
- **Moderate Congestion**: 10-25 vessels queued, dwell time 3-5 days
- **High Congestion**: > 25 vessels queued, dwell time > 5 days

## Smart Contract Features

- **No Cross-Contract Calls**: Each contract operates independently for security
- **Data Validation**: Built-in checks for oracle data integrity
- **Access Controls**: Admin functions restricted to authorized addresses
- **Event Logging**: Comprehensive audit trail of all system actions
- **Error Handling**: Robust validation preventing invalid state transitions

## Technology Stack

- **Blockchain**: Stacks (Bitcoin-secured smart contracts)
- **Language**: Clarity (decidable, non-Turing complete)
- **Development Tool**: Clarinet
- **Testing**: Vitest with Clarinet SDK

## Getting Started

### Prerequisites

- Clarinet CLI installed
- Node.js and npm
- Git

### Installation

```bash
git clone https://github.com/abusaniloko-del/ElNino-Supply-Chain-Disruption-Index.git
cd ElNino-Supply-Chain-Disruption-Index
npm install
```

### Running Tests

```bash
clarinet test
```

### Checking Contract Syntax

```bash
clarinet check
```

## Development Workflow

1. Contracts are located in `contracts/`
2. Test files in `tests/`
3. Configuration in `Clarinet.toml`
4. Deploy settings in `settings/` (Devnet, Testnet, Mainnet)

## Data Sources

This system is designed to integrate with:
- **NOAA Climate Prediction Center**: ENSO forecasts and ONI data
- **AIS Marine Traffic Data**: Vessel positioning and queue lengths
- **Port Authority APIs**: Dwell time and throughput statistics
- **Blockchain Oracles**: On-chain data feeds via Redstone or Chainlink

## Risk Considerations

- **Oracle Risk**: System depends on accurate external data feeds
- **Basis Risk**: Actual losses may not perfectly correlate with index values
- **Liquidity Risk**: Premium pool must maintain sufficient reserves for payouts
- **Smart Contract Risk**: Code vulnerabilities could lead to fund loss

## Future Enhancements

- Multi-region support for Asia-Pacific, Americas, and European trade routes
- Integration with satellite weather data for real-time storm tracking
- Dynamic premium pricing based on historical payout frequency
- DAO governance for parameter adjustments

## License

MIT License

## Contributing

Contributions welcome! Please open issues or submit pull requests.

## Contact

For questions or partnership inquiries, reach out via GitHub issues.

---

**Disclaimer**: This is an experimental DeFi product. Use at your own risk. Past climate patterns do not guarantee future results.
