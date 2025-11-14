
A blockchain-based attendance verification system for security personnel that records immutable, time-stamped, and GPS-verified check-ins on the Stacks blockchain using Clarity smart contracts.

## Overview

This system provides an unalterable record of security guard attendance, capturing precise timestamps and geographical coordinates at each checkpoint. Organizations can establish designated patrol points, track personnel movements, generate comprehensive shift reports, and maintain absolute transparency in attendance records.

## Core Capabilities

### Checkpoint Management
- Register official patrol locations with GPS boundaries
- Define acceptable radius tolerance for each checkpoint
- Enable or disable checkpoints dynamically
- Track total check-ins per location

### Attendance Recording
- Log guard check-ins with block height timestamps
- Capture GPS coordinates (latitude/longitude)
- Link attendance to specific shifts and guards
- Prevent duplicate entries within time windows

### Shift Administration
- Create and manage guard duty periods
- Assign personnel to specific shifts
- Monitor shift status and completion
- Calculate shift durations automatically

### Reporting & Analytics
- Query individual guard attendance history
- Retrieve checkpoint-specific activity logs
- Generate shift-based attendance summaries
- Export verifiable blockchain records

## Technical Architecture

### Data Structures

**Checkpoints**: Physical locations where guards must verify presence
- Unique identifier
- GPS coordinates (latitude/longitude precision to 6 decimals)
- Acceptable check-in radius in meters
- Location name and description
- Active status flag

**Attendance Records**: Immutable check-in entries
- Guard principal (wallet address)
- Checkpoint reference
- Block height timestamp
- Recorded GPS coordinates
- Associated shift identifier

**Shifts**: Duty period assignments
- Shift identifier
- Assigned guard principal
- Start and end block heights
- Current status
- Total check-ins during period

### Security Features

- Principal-based authentication
- Contract owner administrative controls
- Read-only public data access
- Write restrictions to authorized users
- GPS validation against checkpoint boundaries

## Deployment Requirements

- Stacks blockchain network access
- Clarinet development environment
- Clarity contract deployment tools

## Smart Contract Functions

### Administrative Operations
- `initialize-checkpoint`: Register new patrol location
- `update-checkpoint-status`: Activate/deactivate locations
- `create-shift`: Establish new duty period
- `end-shift`: Close active duty period

### Guard Operations
- `record-attendance`: Log check-in at checkpoint
- `verify-location`: Confirm GPS within acceptable range

### Query Functions
- `get-checkpoint-details`: Retrieve location information
- `get-attendance-record`: Fetch specific check-in data
- `get-guard-history`: List all check-ins for personnel
- `get-shift-details`: Access shift information
- `calculate-distance`: Compute GPS coordinate separation

## Use Cases

1. **Security Patrol Verification**: Ensure guards complete designated rounds
2. **Compliance Documentation**: Maintain regulatory attendance records
3. **Payroll Validation**: Verify actual work hours and locations
4. **Incident Investigation**: Establish guard presence at specific times
5. **Performance Monitoring**: Track patrol frequency and consistency

## Benefits

- **Immutability**: Records cannot be altered or deleted
- **Transparency**: All stakeholders can verify attendance
- **Accuracy**: Blockchain timestamps eliminate time fraud
- **Accountability**: GPS data confirms physical presence
- **Automation**: Reduces manual tracking overhead
- **Cost-Efficiency**: Eliminates paper-based systems

## Development

Built with Clarity smart contract language on Stacks blockchain. Leverages blockchain's inherent properties for trustless attendance verification without intermediaries.

## License

MIT License
