# Sports Event Insurance Platform

## Overview

The Sports Event Insurance Platform is a parametric insurance system built on the Stacks blockchain that provides automatic compensation for sports event cancellations. The platform uses real-time data feeds to monitor weather conditions, player availability, and venue status to trigger automatic payouts when predetermined conditions are met.

## System Architecture

The platform consists of three interconnected smart contracts that work together to provide comprehensive sports event insurance coverage:

### 1. Weather Venue Oracle (`weather-venue-oracle.clar`)
- **Purpose**: Monitors weather conditions and venue availability for outdoor sporting events
- **Functions**: 
  - Tracks real-time weather data (temperature, precipitation, wind speed, visibility)
  - Monitors venue operational status and capacity
  - Provides threshold-based triggering for weather-related cancellations
  - Maintains historical weather and venue data for claims processing

### 2. Player Injury Tracker (`player-injury-tracker.clar`)
- **Purpose**: Integrates with sports databases to track key player availability
- **Functions**:
  - Monitors injury reports and player status updates
  - Maintains lists of key players whose absence triggers coverage
  - Tracks team roster changes and substitutions
  - Provides automated notifications for coverage-triggering injuries

### 3. Event Cancellation Processor (`event-cancellation-processor.clar`)
- **Purpose**: Handles automated refunds and compensation for cancelled sporting events
- **Functions**:
  - Processes insurance claims automatically based on oracle data
  - Manages premium collection and payout calculations
  - Handles partial vs. full cancellation scenarios
  - Provides transparent claim settlement with audit trails

## Key Features

### Parametric Insurance Model
- **Objective Triggers**: No subjective claim assessment required
- **Fast Payouts**: Automatic settlement within hours of triggering conditions
- **Transparent Process**: All conditions and payouts defined in smart contracts
- **Reduced Friction**: Eliminates traditional insurance bureaucracy

### Multi-Factor Coverage
- **Weather Protection**: Coverage for rain, snow, extreme temperatures, high winds
- **Player Availability**: Protection against key player injuries or absences
- **Venue Issues**: Coverage for facility problems, safety concerns, or capacity restrictions

### Smart Risk Management
- **Dynamic Pricing**: Premiums adjust based on real-time risk factors
- **Graduated Coverage**: Different payout levels for different severity of conditions
- **Pool-Based Funding**: Distributed risk across multiple events and participants

## Use Cases

### Event Organizers
- **Revenue Protection**: Guaranteed compensation for weather-cancelled outdoor events
- **Budget Planning**: Predictable insurance costs with parametric triggers
- **Risk Mitigation**: Reduced financial exposure to uncontrollable factors

### Ticket Holders
- **Automatic Refunds**: Instant compensation without manual claims process
- **Peace of Mind**: Coverage for travel and accommodation costs
- **Transparent Process**: Clear understanding of coverage conditions

### Venues
- **Operational Protection**: Coverage for facility-related cancellations
- **Maintenance Planning**: Insurance for unexpected maintenance issues
- **Capacity Management**: Protection against reduced capacity scenarios

## Technical Implementation

### Blockchain Benefits
- **Immutable Records**: Transparent and tamper-proof insurance contracts
- **Automated Execution**: Smart contracts eliminate manual processing
- **Global Access**: Accessible to events and participants worldwide
- **Lower Costs**: Reduced overhead compared to traditional insurance

### Data Integration
- **Weather APIs**: Real-time weather data from trusted meteorological sources
- **Sports Databases**: Integration with major sports leagues and injury reporting systems
- **Venue Management**: Direct feeds from stadium and facility management systems

### Security Features
- **Multi-Signature Controls**: Enhanced security for high-value payouts
- **Oracle Verification**: Multiple data sources for critical decisions
- **Audit Trails**: Complete transaction history for regulatory compliance

## Getting Started

### For Developers
1. Clone this repository
2. Install Clarinet: `npm install -g @hirosystems/clarinet-cli`
3. Run tests: `clarinet test`
4. Deploy to testnet: `clarinet deploy --testnet`

### For Users
1. Connect your Stacks wallet
2. Browse available events and coverage options
3. Purchase insurance by sending premium to contract
4. Receive automatic payouts when conditions are met

## Contract Interactions

### Premium Payment
```clarity
(contract-call? .event-cancellation-processor purchase-coverage event-id coverage-amount)
```

### Weather Data Update
```clarity
(contract-call? .weather-venue-oracle update-weather-data event-id weather-conditions)
```

### Injury Report Submission
```clarity
(contract-call? .player-injury-tracker report-injury event-id player-id injury-severity)
```

### Claim Processing
```clarity
(contract-call? .event-cancellation-processor process-automatic-claim event-id)
```

## Roadmap

### Phase 1: Core Platform (Current)
- Basic weather and venue monitoring
- Simple player injury tracking
- Automated payout processing
- Testnet deployment

### Phase 2: Enhanced Features
- Advanced weather modeling
- Integration with major sports leagues
- Mobile application interface
- Mainnet deployment

### Phase 3: Platform Expansion
- International venue support
- Multi-sport coverage expansion
- Third-party integrations
- Advanced analytics dashboard

## Contributing

We welcome contributions from developers, actuaries, and sports industry professionals. Please see our [Contributing Guidelines](CONTRIBUTING.md) for details on how to submit pull requests, report issues, and suggest enhancements.

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## Disclaimer

This platform is experimental software. Users should thoroughly understand the risks involved in blockchain-based insurance products. This is not financial advice, and users should consult with qualified professionals before making insurance decisions.

## Support

For technical support, please open an issue on GitHub or contact our development team through the official channels listed in the repository.