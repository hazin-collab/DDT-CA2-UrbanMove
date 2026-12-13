from web3 import Web3

# Local Ganache blockchain endpoint
RPC_URL = "http://127.0.0.1:7545"

# Establish a connection to Ganache
web3 = Web3(Web3.HTTPProvider(RPC_URL))

# Verify the blockchain connection
if not web3.is_connected():
    raise SystemExit("ERROR: Unable to connect to Ganache.")

print("UrbanMove - Blockchain Connection")
print("Connection successful")
print("Chain ID:", web3.eth.chain_id)
print("Current block:", web3.eth.block_number)

# Retrieve available local blockchain accounts
accounts = web3.eth.accounts

print("Available accounts:", len(accounts))

# Display balances for the first three test accounts
for index, account in enumerate(accounts[:3]):
    balance_wei = web3.eth.get_balance(account)
    balance_eth = web3.from_wei(balance_wei, "ether")

    print(f"\nAccount {index + 1}")
    print("Address:", account)
    print("Balance:", balance_eth, "ETH")