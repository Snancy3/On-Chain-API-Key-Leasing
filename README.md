# 🔑 On-Chain API Key Leasing

[![Stacks](https://img.shields.io/badge/Stacks-Blockchain-5546FF?style=flat-square)](https://stacks.co/)
[![Clarity](https://img.shields.io/badge/Clarity-Smart%20Contract-FF6B35?style=flat-square)](https://clarity-lang.org/)

> 🚀 **Sell temporary access to APIs via NFTs on the Stacks blockchain**

## 🌟 Overview

This smart contract enables API providers to lease temporary access to their APIs through NFT-based contracts. API keys are represented as NFTs that can be leased for specific durations, creating a decentralized marketplace for API access.

## ✨ Features

- 🎫 **NFT-Based Leasing**: Each API lease is represented as an NFT
- ⏰ **Time-Based Access**: Lease APIs for specific block durations
- 💰 **Flexible Pricing**: Set price per block for API usage
- 🔒 **Secure Access**: Hash-based API key protection
- 📊 **Usage Tracking**: Monitor API request counts and patterns
- 🔄 **Transfer Ownership**: NFT holders can transfer lease rights

## 🛠️ Contract Functions

### 📝 Creating Leases

```clarity
(create-lease api-key-hash price-per-block max-duration)
```
Creates a new API lease NFT with specified parameters.

### 🎯 Leasing API Keys

```clarity
(lease-api-key lease-id duration)
```
Lease an API key for the specified duration in blocks.

### 🔓 Using API Access

```clarity
(use-api lease-id)
```
Use your leased API access and increment usage counter.

### ⚙️ Management Functions

```clarity
(end-lease lease-id)           ; End an active lease
(update-lease-price lease-id new-price) ; Update pricing
(transfer-lease-ownership lease-id new-owner) ; Transfer NFT
```

## 📚 Usage Example

### 1. 🏗️ Deploy Contract
Deploy the contract to Stacks testnet or mainnet using Clarinet.

### 2. 🎪 Create API Lease
```clarity
;; Create a lease for your API
(contract-call? .api-lease-contract create-lease 
  0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef
  u100  ; 100 microSTX per block
  u1440 ; Max 1440 blocks (~1 day)
)
```

### 3. 💸 Lease API Access
```clarity
;; Lease API for 720 blocks (~12 hours)
(contract-call? .api-lease-contract lease-api-key u1 u720)
```

### 4. 🔑 Use API Access
```clarity
;; Use your leased API
(contract-call? .api-lease-contract use-api u1)
```

## 🎮 Testing with Clarinet

```bash
# Run tests
clarinet test

# Check contract
clarinet check

# Console interaction
clarinet console
```

## 🔍 Query Functions

### 📋 Get Lease Information
```clarity
(get-lease-info lease-id)
```

### 👤 Check User's Active Lease
```clarity
(get-user-active-lease user-principal)
```

### 📈 View API Usage Stats
```clarity
(get-api-usage lease-id)
```

### ✅ Validate Lease Status
```clarity
(is-lease-valid lease-id)
```

## 💡 Use Cases

- 🤖 **AI API Access**: Lease OpenAI, Claude, or custom AI model APIs
- 📡 **Data APIs**: Weather, financial, or social media data access
- 🎯 **Premium Features**: Unlock advanced API endpoints temporarily
- 🔄 **API Marketplace**: Create a decentralized marketplace for API access

## 🏗️ Technical Details

- **Language**: Clarity Smart Contract
- **Blockchain**: Stacks
- **Token Standard**: Non-Fungible Token (NFT)
- **Pricing Model**: Per-block pricing in microSTX
- **Duration**: Block-based time measurement

## 🛡️ Security Features

- ✅ Owner-only functions for contract management
- ✅ Lease expiration validation
- ✅ Payment verification before access
- ✅ API key hash protection
- ✅ Usage tracking and rate limiting

## 📄 License

This project is open source and available under the MIT License.

---

**Built with ❤️ for the Stacks ecosystem**
