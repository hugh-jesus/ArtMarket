# ArtMarket

ArtMarket is an escrow system smart contract for digital art and NFT marketplace transactions built on the Stacks blockchain. It facilitates secure peer-to-peer transactions by holding funds in escrow until both parties fulfill their obligations.

## Features

- **Secure Escrow System**: Holds STX tokens in escrow until transaction completion
- **Time-based Deadlines**: Automatic refund capability after specified deadline
- **Multi-party Authorization**: Buyers, sellers, and contract owner have different permission levels
- **Dispute Resolution**: Contract owner can resolve disputes between parties
- **Art Hash Verification**: Stores cryptographic hash of digital art for verification
- **Comprehensive Status Tracking**: Tracks escrow states (pending, completed, refunded, resolved)
- **Balance Management**: Separate balance tracking for security and transparency

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity 2.0
- **Epoch**: 2.5
- **Token**: STX (native Stacks token)
- **Contract Owner**: Deploying address becomes the contract owner

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Stacks smart contract development toolchain
- [Node.js](https://nodejs.org/) (v16 or higher) - For running tests
- [Git](https://git-scm.com/) - Version control

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd ArtMarket
```

2. Navigate to the contract directory:
```bash
cd ArtMarket_contract
```

3. Install dependencies:
```bash
npm install
```

4. Verify installation:
```bash
clarinet check
```

## Usage Examples

### Creating an Escrow

```clarity
;; Create an escrow for 1000 microSTX with a deadline of 1000 blocks from now
(contract-call? .ArtMarket create-escrow
    'ST1HTBVD3JG9C05J7HBJTHGR0GGW7KXW28M5JS8QE  ;; seller address
    u1000                                          ;; amount in microSTX
    "a1b2c3d4e5f6..."                             ;; art hash (64 char ASCII)
    (+ block-height u1000)                        ;; deadline
)
```

### Releasing Funds (Buyer)

```clarity
;; Release funds to seller after receiving the art
(contract-call? .ArtMarket release-funds u1) ;; escrow-id
```

### Requesting Refund

```clarity
;; Seller can refund anytime, buyer only after deadline
(contract-call? .ArtMarket refund-escrow u1) ;; escrow-id
```

### Checking Escrow Status

```clarity
;; Get escrow details
(contract-call? .ArtMarket get-escrow u1)

;; Check if escrow is expired
(contract-call? .ArtMarket is-escrow-expired u1)
```

## Contract Functions Documentation

### Public Functions

#### `create-escrow`
Creates a new escrow transaction.

**Parameters:**
- `seller` (principal): Address of the art seller
- `amount` (uint): Amount in microSTX to hold in escrow
- `art-hash` (string-ascii 64): Cryptographic hash of the digital art
- `deadline` (uint): Block height when escrow expires

**Returns:** `(response uint uint)` - Escrow ID on success

**Errors:**
- `ERR_INVALID_AMOUNT` (100): Amount must be greater than 0 or deadline in past
- `ERR_ESCROW_ALREADY_EXISTS` (102): Escrow ID already exists

#### `release-funds`
Releases escrowed funds to the seller (called by buyer).

**Parameters:**
- `escrow-id` (uint): ID of the escrow to release

**Returns:** `(response bool uint)`

**Errors:**
- `ERR_UNAUTHORIZED` (100): Only buyer can release funds
- `ERR_ESCROW_NOT_FOUND` (101): Escrow doesn't exist
- `ERR_ESCROW_NOT_PENDING` (104): Escrow not in pending state
- `ERR_ALREADY_RELEASED` (106): Funds already released

#### `refund-escrow`
Refunds escrowed funds to the buyer.

**Parameters:**
- `escrow-id` (uint): ID of the escrow to refund

**Returns:** `(response bool uint)`

**Authorization:**
- Seller: Can refund anytime
- Buyer: Can refund only after deadline

**Errors:**
- `ERR_UNAUTHORIZED` (100): Invalid caller or before deadline
- `ERR_ESCROW_NOT_FOUND` (101): Escrow doesn't exist
- `ERR_ESCROW_NOT_PENDING` (104): Escrow not in pending state
- `ERR_ALREADY_REFUNDED` (107): Already refunded

#### `resolve-dispute`
Emergency function for contract owner to resolve disputes.

**Parameters:**
- `escrow-id` (uint): ID of the escrow to resolve
- `award-to-seller` (bool): true to award to seller, false to refund buyer

**Returns:** `(response bool uint)`

**Authorization:** Contract owner only

### Read-Only Functions

#### `get-escrow`
Returns escrow details for a given ID.

**Parameters:**
- `escrow-id` (uint): Escrow identifier

**Returns:** `(optional {...})` - Escrow data or none

#### `get-escrow-balance`
Returns the current balance for an escrow.

**Parameters:**
- `escrow-id` (uint): Escrow identifier

**Returns:** `(optional {balance: uint})` - Balance data or none

#### `get-next-escrow-id`
Returns the next escrow ID that will be assigned.

**Returns:** `uint` - Next escrow ID

#### `is-escrow-expired`
Checks if an escrow has passed its deadline.

**Parameters:**
- `escrow-id` (uint): Escrow identifier

**Returns:** `bool` - true if expired, false otherwise

## Deployment Guide

### Local Development

1. Start Clarinet console:
```bash
clarinet console
```

2. Deploy contract:
```clarity
::deploy_contracts
```

3. Test functions:
```clarity
(contract-call? .ArtMarket get-next-escrow-id)
```

### Testnet Deployment

1. Configure testnet settings in `settings/Testnet.toml`

2. Deploy to testnet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Configure mainnet settings in `settings/Mainnet.toml`

2. Deploy to mainnet:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply --mainnet
```

## Testing

Run the test suite:

```bash
npm test
```

Run tests with coverage and cost analysis:

```bash
npm run test:report
```

Watch mode for continuous testing:

```bash
npm run test:watch
```

## Security Notes

### Important Considerations

1. **Fund Safety**: Funds are held in the contract address and can only be released through authorized functions
2. **Access Control**: Different permission levels for buyers, sellers, and contract owner
3. **Deadline Protection**: Buyers can recover funds after deadline expiration
4. **Dispute Resolution**: Contract owner has emergency powers to resolve disputes
5. **Reentrancy Protection**: Uses Clarity's built-in protection against reentrancy attacks

### Best Practices

1. **Verify Art Hash**: Always verify the art hash matches the received digital art
2. **Set Reasonable Deadlines**: Allow sufficient time for art delivery and verification
3. **Test on Testnet**: Thoroughly test all interactions before mainnet deployment
4. **Monitor Escrows**: Keep track of active escrows and their deadlines
5. **Backup Private Keys**: Secure your private keys used for contract interactions

### Known Limitations

1. **No Automated Escrow Listing**: Helper functions for listing buyer/seller escrows are placeholder implementations
2. **Manual Dispute Resolution**: Requires contract owner intervention for disputes
3. **Fixed STX Token**: Only supports STX, not other Stacks tokens
4. **No Partial Releases**: Funds must be released in full

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| 100 | ERR_UNAUTHORIZED | Caller not authorized for this action |
| 101 | ERR_ESCROW_NOT_FOUND | Escrow ID does not exist |
| 102 | ERR_ESCROW_ALREADY_EXISTS | Escrow ID already in use |
| 103 | ERR_INVALID_AMOUNT | Invalid amount or deadline |
| 104 | ERR_ESCROW_NOT_PENDING | Escrow not in pending state |
| 105 | ERR_INSUFFICIENT_FUNDS | Insufficient funds in escrow |
| 106 | ERR_ALREADY_RELEASED | Funds already released |
| 107 | ERR_ALREADY_REFUNDED | Funds already refunded |
| 108 | ERR_INVALID_PARTICIPANT | Invalid buyer or seller |

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests for new functionality
5. Ensure all tests pass
6. Submit a pull request

## License

This project is licensed under the ISC License.

## Version

Current version: 1.0.0

## Support

For questions, issues, or support, please open an issue in the repository.