# Legal Document Timestamping Smart Contract

## Overview

A robust Clarity smart contract that provides immutable, blockchain-based proof of document existence and ownership. This contract enables users to timestamp legal documents, manage access permissions, and verify document authenticity on the Stacks blockchain.

## Features

### Core Functionality
- **Document Registration**: Register documents with SHA-256 hash, description, metadata, and optional expiry
- **Immutable Timestamps**: Proof of existence at specific block height
- **Ownership Tracking**: Permanent record of document ownership
- **Access Control**: Grant/revoke read permissions to specific users
- **Verification System**: Request and approve document verification status
- **Metadata Management**: Update document metadata while preserving timestamp integrity
- **Ownership Transfer**: Transfer document ownership to another principal

### Security Features
- ✅ Comprehensive input validation for all untrusted data
- ✅ Authorization checks on all sensitive operations
- ✅ Protection against duplicate registrations
- ✅ Self-transaction prevention (access grants, transfers)
- ✅ Contract pause mechanism for emergencies
- ✅ Admin-only functions with owner verification

## Contract Structure

### Data Storage

**Documents Map**
```clarity
{
  owner: principal,
  timestamp: uint,
  block-height: uint,
  description: string-ascii 256,
  verified: bool,
  expiry: optional uint,
  metadata: string-ascii 512
}
```

**Document Access Map**
```clarity
{
  granted: bool,
  granted-at: uint
}
```

### Error Codes

| Code | Error | Description |
|------|-------|-------------|
| u100 | `err-owner-only` | Caller is not contract owner |
| u101 | `err-not-found` | Document not found |
| u102 | `err-already-exists` | Document hash already registered |
| u103 | `err-unauthorized` | Caller not authorized for action |
| u104 | `err-invalid-hash` | Invalid document hash format |
| u105 | `err-expired` | Document has expired |
| u106 | `err-not-verified` | Document not verified |
| u107 | `err-contract-paused` | Contract is paused |
| u108 | `err-self-access` | Cannot grant access to self |
| u109 | `err-self-transfer` | Cannot transfer to self |
| u110 | `err-invalid-input` | Invalid input parameters |
| u111 | `err-invalid-fee` | Invalid fee amount |

## Public Functions

### User Functions

#### `register-document`
Register a new document with timestamp proof.

**Parameters:**
- `doc-hash` (buff 32): SHA-256 hash of document
- `description` (string-ascii 256): Document description
- `metadata` (string-ascii 512): Additional metadata
- `expiry-blocks` (optional uint): Expiry in blocks from current height

**Fee:** Configurable STX amount (default: 1 STX)

**Returns:** Document hash

**Example:**
```clarity
(contract-call? .legal-timestamp register-document 
  0x1234567890abcdef... 
  "Employment Contract - John Doe"
  "{\"department\":\"Engineering\",\"date\":\"2025-01-15\"}"
  (some u52560)) ;; ~1 year expiry
```

#### `grant-access`
Grant read access to another user.

**Parameters:**
- `doc-hash` (buff 32): Document hash
- `accessor` (principal): User to grant access

**Authorization:** Document owner only

#### `revoke-access`
Revoke previously granted access.

**Parameters:**
- `doc-hash` (buff 32): Document hash
- `accessor` (principal): User to revoke access from

**Authorization:** Document owner only

#### `request-verification`
Request official verification of document.

**Parameters:**
- `doc-hash` (buff 32): Document hash

**Authorization:** Document owner only

#### `update-metadata`
Update document metadata.

**Parameters:**
- `doc-hash` (buff 32): Document hash
- `new-metadata` (string-ascii 512): Updated metadata

**Authorization:** Document owner only

**Note:** Timestamp and hash remain immutable

#### `transfer-ownership`
Transfer document ownership.

**Parameters:**
- `doc-hash` (buff 32): Document hash
- `new-owner` (principal): New owner principal

**Authorization:** Current document owner only

### Admin Functions

#### `verify-document-status`
Mark document as officially verified.

**Parameters:**
- `doc-hash` (buff 32): Document hash

**Authorization:** Contract owner only

#### `set-registration-fee`
Update registration fee.

**Parameters:**
- `new-fee` (uint): New fee in microSTX

**Authorization:** Contract owner only

#### `toggle-pause`
Pause/unpause contract operations.

**Authorization:** Contract owner only

#### `emergency-withdraw`
Withdraw STX from contract.

**Parameters:**
- `amount` (uint): Amount in microSTX
- `recipient` (principal): Recipient address

**Authorization:** Contract owner only

## Read-Only Functions

### `verify-document`
Check if document exists and retrieve details.

**Parameters:**
- `doc-hash` (buff 32): Document hash

**Returns:**
```clarity
{
  exists: bool,
  owner: principal,
  timestamp: uint,
  verified: bool,
  block-height: uint
}
```

### `get-document`
Retrieve complete document information.

**Parameters:**
- `doc-hash` (buff 32): Document hash

**Returns:** Full document record or none

### `get-document-owner`
Get document owner.

**Parameters:**
- `doc-hash` (buff 32): Document hash

**Returns:** Owner principal

### `has-access`
Check if user has document access.

**Parameters:**
- `doc-hash` (buff 32): Document hash
- `accessor` (principal): User to check

**Returns:** Boolean

### `is-document-expired`
Check if document has expired.

**Parameters:**
- `doc-hash` (buff 32): Document hash

**Returns:** Boolean

### `get-user-document-count`
Get total documents registered by user.

**Parameters:**
- `user` (principal): User principal

**Returns:** Document count

### `get-user-document-by-index`
Get user's document by index.

**Parameters:**
- `user` (principal): User principal
- `index` (uint): Document index

**Returns:** Document hash or none

### `get-contract-info`
Get contract state information.

**Returns:**
```clarity
{
  paused: bool,
  total-documents: uint,
  registration-fee: uint,
  owner: principal
}
```

## Usage Examples

### Register a Legal Document
```clarity
;; Generate SHA-256 hash of your document
;; Hash: 0xabcd1234...

(contract-call? .legal-timestamp register-document
  0xabcd1234...
  "Lease Agreement - 123 Main St"
  "{\"parties\":[\"Alice\",\"Bob\"],\"term\":\"12 months\"}"
  none) ;; No expiry
```

### Grant Access to Legal Team
```clarity
(contract-call? .legal-timestamp grant-access
  0xabcd1234...
  'ST1LEGAL456...PRIN) ;; Legal team member
```

### Verify Document Existence
```clarity
(contract-call? .legal-timestamp verify-document
  0xabcd1234...)

;; Returns: { exists: true, owner: ST1..., timestamp: 12345, verified: true, block-height: 12345 }
```

### Transfer Document Ownership
```clarity
(contract-call? .legal-timestamp transfer-ownership
  0xabcd1234...
  'ST1NEWOWNER789...PRIN)
```

## Best Practices

1. **Hash Generation**: Always use SHA-256 for document hashing
2. **Off-Chain Storage**: Store actual documents off-chain; only hash on-chain
3. **Metadata**: Use JSON format for structured metadata
4. **Access Control**: Regularly audit granted access permissions
5. **Expiry**: Set appropriate expiry for temporary documents
6. **Verification**: Request verification for critical legal documents

## Security Considerations

- ✅ All inputs validated before processing
- ✅ Document hashes must be exactly 32 bytes (SHA-256)
- ✅ Description limited to 256 characters
- ✅ Metadata limited to 512 characters
- ✅ Registration fees capped at 100 STX maximum
- ✅ Expiry blocks limited to prevent overflow
- ✅ Owner-only functions protected with authorization checks

## Gas Optimization

- Efficient data structures with minimal storage overhead
- Indexed user documents for fast lookup
- Read-only functions for zero-cost queries
- Batch operations not required due to low per-operation cost

## Deployment

1. Deploy contract to Stacks blockchain
2. Set initial registration fee (default: 1 STX)
3. Configure contract parameters as needed
4. Test with testnet before mainnet deployment

## Testing Checklist

- [ ] Register document with valid hash
- [ ] Attempt duplicate registration (should fail)
- [ ] Grant and revoke access
- [ ] Transfer ownership
- [ ] Update metadata
- [ ] Check expiry functionality
- [ ] Test admin functions
- [ ] Verify input validation
- [ ] Test pause mechanism

