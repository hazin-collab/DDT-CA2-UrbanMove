# UrbanMove Development Environment

## Project Information

- Module: Distributed Digital Transactions
- Assignment: CA2
- Project: UrbanMove Taxi Services
- Operating System: Windows 11

## Development Technologies

| Technology | Version or configuration |
|---|---|
| Python | 3.14.6 |
| Web3.py | 8.0.0 |
| pip | 26.2.1 (base installation) |
| Remix IDE | 2.6.20 |
| Ganache | Desktop Quickstart |
| MetaMask | Browser extension |
| Shell | Git Bash |
| Code editor | Visual Studio Code |
| Version control | GitHub Desktop |

## Local Blockchain Configuration

| Parameter | Value |
|---|---|
| RPC URL | http://127.0.0.1:7545 |
| Chain ID | 1337 |
| Network ID | 5777 |
| Network name | UrbanMove Ganache |
| Hardfork | Merge |
| Gas price | 20 Gwei |
| Gas limit | 6721975 |
| Mining mode | Automining |
| Available accounts | 10 |

## Test Account Allocation

| Ganache account | Role | Initial balance |
|---|---|---|
| 1 | Deployer | 100 ETH |
| 2 | Passenger | 100 ETH |
| 3 | Driver | 100 ETH |
| 4 | Unauthorised User | 100 ETH |

## Environment Verification

The Python connectivity script retrieves blockchain
information and account balances using Web3.py.

The Bash automation script verifies the Python environment,
checks package dependencies and executes the blockchain
connection script.

## Running Environment Checks

From the repository root using Git Bash:

    bash scripts/run_checks.sh

## Security

The project uses a local Ganache blockchain and test ETH.
Private keys and recovery phrases must remain outside
the repository.

No real cryptocurrency or personal passenger information
is required for testing.