# 🔐 On-Chain Identity Revocation Registry

A secure smart contract for institutions to publicly manage and revoke compromised digital identities and credentials on the Stacks blockchain.

## 🌟 Features

- 🏢 **Institution Registration** - Verified institutions can register to issue credentials
- 📜 **Credential Issuance** - Issue digital credentials with unique identifiers
- ⚠️ **Public Revocation** - Instantly revoke compromised credentials with reasons
- 🔍 **Status Verification** - Anyone can verify credential validity and revocation status
- 📊 **Bulk Operations** - Revoke multiple credentials simultaneously
- 🛡️ **Access Control** - Only authorized institutions can manage their credentials

## 🚀 Quick Start

### Prerequisites
- Clarinet CLI installed
- Stacks wallet for testing

### Installation
```bash
git clone <your-repo>
cd On-Chain-Identity-Revocation-Registry
clarinet check
```

## 📋 Usage

### 1. Register as Institution 🏛️
```clarity
(contract-call? .On-Chain-Identity-Revocation-Registry register-institution "University of Example")
```

### 2. Issue Credential 📄
```clarity
(contract-call? .On-Chain-Identity-Revocation-Registry issue-credential "DEGREE-2024-001" "john.doe@email.com")
```

### 3. Revoke Credential ❌
```clarity
(contract-call? .On-Chain-Identity-Revocation-Registry revoke-credential "DEGREE-2024-001" "Security breach detected")
```

### 4. Verify Credential Status ✅
```clarity
(contract-call? .On-Chain-Identity-Revocation-Registry verify-credential-status "DEGREE-2024-001")
```

### 5. Bulk Revoke Credentials 🗂️
```clarity
(contract-call? .On-Chain-Identity-Revocation-Registry bulk-revoke-credentials (list "CERT-001" "CERT-002") "System compromise")
```

## 🔧 Contract Functions

### Read-Only Functions
- `get-contract-owner` - Get contract owner address
- `is-institution` - Check if address is registered institution
- `get-institution-info` - Get institution details
- `get-credential` - Get credential information
- `is-credential-revoked` - Check revocation status
- `get-institution-credentials` - List institution's credentials

### Public Functions
- `register-institution` - Register as credential issuer
- `issue-credential` - Create new credential
- `revoke-credential` - Revoke single credential
- `bulk-revoke-credentials` - Revoke multiple credentials
- `verify-credential-status` - Get complete credential status
- `deactivate-institution` - Admin: deactivate institution
- `update-contract-owner` - Admin: change contract owner

## 🎯 Use Cases

- 🎓 **Educational Institutions** - Revoke compromised diplomas and certificates
- 🏥 **Healthcare** - Manage medical credentials and licenses
- 💼 **Professional Bodies** - Handle certification revocations
- 🏛️ **Government** - Manage official document validity
- 🔒 **Corporate** - Employee credential management

## 🧪 Testing

```bash
clarinet test
```

## 📊 Error Codes

| Code | Description |
|------|-------------|
| 100 | Unauthorized access |
| 101 | Resource not found |
| 102 | Resource already exists |
| 103 | Invalid input parameters |
| 104 | Credential already revoked |

## 🔒 Security Features

- ✅ Access control for institution operations
- ✅ Immutable revocation records
- ✅ Public verification without privacy breach
- ✅ Bulk operation safety checks
- ✅ Input validation and sanitization

## 📈 Contract Limits

- Maximum 1000 credentials per institution
- Maximum 50 credentials in bulk operations
- Credential ID: 64 characters max
- Institution name: 64 characters max  
- Revocation reason: 128 characters max

## 🤝 Contributing

1. Fork the repository
2. Create feature branch
3. Make changes
4. Test thoroughly
5. Submit pull request

## 📝 License

This project is open source and available under the MIT License.

---

*Built with ❤️ for secure digital identity management on Stacks blockchain*
