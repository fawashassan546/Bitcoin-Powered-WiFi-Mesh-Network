# Bitcoin-Powered WiFi Mesh Network Smart Contract

## Overview

A robust Clarity smart contract that manages a decentralized WiFi mesh network on the Stacks blockchain. This contract enables node operators to register, maintain uptime, route packets, and earn STX rewards based on network participation and performance metrics.

## Features

- **Node Registration & Staking**: Operators deposit STX tokens to join the mesh network with a minimum stake of 1 STX (1,000,000 microSTX)
- **Heartbeat Tracking**: Nodes report activity through heartbeat signals that track uptime periods and packets routed
- **Multi-Factor Reward System**: Rewards calculated from block participation (100 microSTX/block) + uptime bonuses + packet routing bonuses + active node bonuses
- **Automatic Deactivation**: Inactive nodes (no heartbeat for 14,400+ blocks) can be removed by contract owner
- **Stake Recovery**: Nodes can unregister and withdraw their staked STX tokens
- **Performance Metrics**: Real-time performance scoring based on uptime, packet routing, and active status
- **Batch Reward Distribution**: Admin capability to process rewards for multiple nodes efficiently

## Architecture

### Data Structures

| Map | Purpose | Key | Value |
|-----|---------|-----|-------|
| `nodes` | Core node registry | `node-id` (principal) | Owner, IP hash, stake, uptime, packets, timestamps |
| `node-rewards` | Reward tracking | `node-id` (principal) | Total earned, last claim block |
| `network-stats` | Network metrics | `network-id` (uint) | Node count, packet count, locked stake |

### Constants

| Constant | Value | Purpose |
|----------|-------|---------|
| `MIN-STAKE` | 1,000,000 µSTX | Minimum required deposit |
| `REWARD-PER-BLOCK` | 100 µSTX | Base block reward |
| `MAX-NODES` | 1,000 | Network capacity limit |
| `HEARTBEAT-TIMEOUT` | 14,400 blocks | Inactivity threshold (~100 days) |

## Core Functions

### Public Functions

#### `register-node(ip-hash, stake)`
Register a new mesh node with IP hash and STX stake.
- Validates IP hash is 32 bytes
- Checks stake meets minimum requirement
- Prevents duplicate registrations
- Transfers stake to contract

#### `send-heartbeat(packets-count)`
Update node activity and packet routing metrics.
- Increments uptime counter
- Records packets routed
- Updates last heartbeat timestamp
- Keeps node marked as active

#### `claim-rewards()`
Withdraw accumulated rewards to node owner.
- Calculates rewards from block participation + bonuses
- Transfers STX to node owner
- Updates reward tracking
- Resets claim timer

#### `deactivate-node(node-id)`
Remove inactive nodes from network (admin only).
- Requires 14,400+ blocks since last heartbeat
- Only callable by contract owner
- Prevents further reward accumulation

#### `unregister-node()`
Exit network and recover staked tokens.
- Returns full stake amount
- Removes node from registry
- Decrements active node counter
- Cannot rejoin same STX address

#### `distribute-rewards-safe(node-id)`
Manual reward distribution to specific node (admin only).
- Transfers calculated rewards to node owner
- Validates node exists and is active
- Updates reward history

### Read-Only Functions

- `get-node-info(node-id)` - Retrieve complete node data
- `get-node-rewards(node-id)` - Check accumulated rewards
- `get-network-stats()` - View total nodes and network ID
- `is-node-active(node-id)` - Check active status
- `calculate-node-rewards(node-id)` - Preview reward amount
- `get-node-performance(node-id)` - Get performance score

## Deployment

### Prerequisites
- Stacks blockchain testnet/mainnet access
- Clarity CLI or web IDE
- STX tokens for contract deployment

### Installation
\`\`\`bash
# Deploy contract to testnet
clarinet contract publish bitcoin-wifi-mesh.clar --testnet

# Or use Stacks web IDE: https://claritylab.io
\`\`\`

## Usage Example

```clarity
;; Register node with 10 STX stake
(contract-call? .bitcoin-wifi-mesh register-node 0x1234...5678 u10000000)

;; Send heartbeat with 1000 packets
(contract-call? .bitcoin-wifi-mesh send-heartbeat u1000)

;; Claim earned rewards
(contract-call? .bitcoin-wifi-mesh claim-rewards)

;; Check node info
(contract-call? .bitcoin-wifi-mesh get-node-info tx-sender)
