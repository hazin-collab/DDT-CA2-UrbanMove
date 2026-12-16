"""Read-only UrbanMove lab check. Run from the repository root with Python 3."""
import json
import urllib.request
from datetime import datetime, timezone

URL = "http://127.0.0.1:7545"
CONTRACT = "0x466578c45d10d403b3233c3b30315fe22696517b"
ACCEPT = "0xa5a51597"  # acceptBooking(uint256)
STATES = ["Requested", "Accepted", "InProgress", "AwaitingReview", "Disputed", "Settled"]
ERRORS = {"45a8e346": "NotAssignedDriver", "bc3088ef": "DeadlineExpired",
          "300ea605": "InvalidBookingStatus", "792d304a": "UnknownBooking"}

def rpc(method, *params):
    body = json.dumps(dict(jsonrpc="2.0", id=1, method=method, params=params)).encode()
    request = urllib.request.Request(URL, body, {"Content-Type": "application/json"})
    with urllib.request.urlopen(request, timeout=6) as response:
        answer = json.load(response)
    if "error" in answer:
        raise ValueError(json.dumps(answer["error"]))
    return answer["result"]

def utc(seconds):
    return datetime.fromtimestamp(seconds, timezone.utc).isoformat()

def booking(number, block):
    # getBooking returns seven static 32-byte ABI words.
    data = "0x6a5c841a" + format(number, "064x")
    result = rpc("eth_call", {"to": CONTRACT, "data": data}, block)[2:]
    if len(result) != 7 * 64:
        raise ValueError("Unexpected getBooking result. Check the deployment address.")
    fields = [int(result[i:i+64], 16) for i in range(0, len(result), 64)]
    return f"0x{fields[1]:040x}", STATES[fields[3]], fields[4]

def check(tx, block):
    number = int(tx["input"][10:74], 16)
    receipt = rpc("eth_getTransactionReceipt", tx["hash"])
    used, limit = int(receipt["gasUsed"], 16), int(tx["gas"], 16)
    passed = int(receipt["status"], 16) == 1
    print("\nBooking", number, "| Block", int(block["number"], 16),
          "|", "SUCCESS" if passed else "FAILED")
    print("Transaction:", tx["hash"])
    print("Sender:", tx["from"], "| Value (Wei):", int(tx["value"], 16))
    print("Gas used / limit:", used, "/", limit)
    if passed:
        return
    if len(block["transactions"]) == 1:
        # A reverted transaction leaves the booking unchanged in this block.
        try:
            driver, state, deadline = booking(number, block["number"])
            timestamp = int(block["timestamp"], 16)
            print("Assigned driver:", driver, "| Matches:", driver == tx["from"].lower())
            print("Status:", state, "| Block time:", utc(timestamp))
            if deadline:
                print("Deadline:", utc(deadline), "| Seconds left at attempt:", deadline - timestamp)
        except ValueError as error:
            print("Booking lookup:", str(error)[:160])
    # eth_call simulates without sending a transaction or changing any balance.
    call = {"to": CONTRACT, "from": tx["from"], "data": tx["input"],
            "value": tx["value"], "gas": hex(500000)}
    try:
        rpc("eth_call", call, block["number"])
        print("Simulation with more gas passed. Check original gas limit.")
    except ValueError as error:
        reason = next((name for key, name in ERRORS.items()
                       if "0x" + key in str(error).lower()), str(error)[:220])
        print("Simulation result:", reason)
    if used == limit:
        print("Full gas limit consumed. Possible out-of-gas failure.")

def main():
    if int(rpc("eth_chainId"), 16) != 1337 or rpc("eth_getCode", CONTRACT, "latest") == "0x":
        raise ValueError("Expected local chain 1337 and deployed UrbanMove contract. Check Ganache.")
    count = int(rpc("eth_call", {"to": CONTRACT, "data": "0x6d759172"}, "latest"), 16)
    print("Booking count:", count)
    if count:
        driver, state, deadline = booking(count, "latest")
        print("Latest booking:", count, state, "| Driver:", driver)
        if deadline:
            print("Deadline:", utc(deadline), "| Computer UTC:", datetime.now(timezone.utc).isoformat())
    head = int(rpc("eth_blockNumber"), 16)
    found = 0
    for height in range(head, max(-1, head - 100), -1):
        block = rpc("eth_getBlockByNumber", hex(height), True)
        for tx in reversed(block["transactions"]):
            if (tx.get("to") or "").lower() == CONTRACT and tx["input"].startswith(ACCEPT):
                check(tx, block)
                found += 1
                if found == 3:
                    return
    if not found:
        print("No mined acceptBooking in the last 100 blocks. Check Remix and MetaMask errors.")

if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError, KeyError, IndexError, TypeError) as error:
        raise SystemExit("Check failed: " + str(error)[:260])
