# 🌟 Karma Reputation Token

A Clarity smart contract that rewards community members with karma tokens for verified helpful actions, building reputation through positive community contributions.

## 📋 Overview

The Karma Reputation Token system enables communities to:
- 🎯 **Reward** members for helpful actions (code reviews, bug reports, mentoring, etc.)
- 🔍 **Verify** contributions through a trusted verifier system
- 📊 **Track** reputation scores based on karma earned and actions completed
- 💫 **Transfer** karma tokens between community members
- 🏆 **Build** leaderboards and community recognition systems

## 🚀 Features

### Core Functionality
- **Karma Token System**: Fungible token representing community value
- **Action Verification**: Submit actions for verification by trusted verifiers
- **Reputation Scoring**: Dynamic reputation calculation based on karma and activity
- **User Profiles**: Track karma balance, total earned, and activity metrics
- **Verifier Network**: Trusted community members who validate contributions

### Supported Action Types
- 📝 **Code Review** (50 karma)
- 🐛 **Bug Report** (30 karma) 
- 📚 **Documentation** (40 karma)
- 👥 **Mentoring** (80 karma)
- 🤝 **Community Help** (25 karma)

## 🛠️ Usage

### For Community Members

#### Submit an Action for Verification
```clarity
(contract-call? .karma-reputation-token submit-action "code-review" "Reviewed PR #123 for security vulnerabilities")
```

#### Check Your Profile
```clarity
(contract-call? .karma-reputation-token get-user-profile 'SP1HTBVD3JG9C05J7HBJTHGR0GGW7KXW28M5JS8QE)
```

#### Transfer Karma to Another User
```clarity
(contract-call? .karma-reputation-token spend-karma u50 'SP2RECIPIENT...)
```

### For Verifiers

#### Verify a Submitted Action
```clarity
(contract-call? .karma-reputation-token verify-action u1)
```

#### Check Pending Actions
```clarity
(contract-call? .karma-reputation-token get-action-details u1)
```

### For Contract Owners

#### Initialize Default Action Types
```clarity
(contract-call? .karma-reputation-token initialize-action-types)
```

#### Add New Verifier
```clarity
(contract-call? .karma-reputation-token add-verifier 'SP1NEWVERIFIER...)
```

#### Remove Verifier
```clarity
(contract-call? .karma-reputation-token remove-verifier 'SP1OLDVERIFIER...)
```

## 📊 Read-Only Functions

### Get User Information
```clarity
;; Get complete user profile
(get-user-profile 'SP1USER...)

;; Get karma balance only
(get-karma-balance 'SP1USER...)

;; Get reputation score
(calculate-reputation-score 'SP1USER...)

;; Get leaderboard data
(get-leaderboard-data 'SP1USER...)
```

### Get Contract Information
```clarity
;; Get total karma supply
(get-total-supply)

;; Get contract statistics
(get-contract-stats)

;; Get all verifiers
(get-verifiers)

;; Check if user is verifier
(is-verifier 'SP1USER...)
```

### Get Action Information
```clarity
;; Get action details
(get-action-details u1)

;; Get action type reward info
(get-action-type-reward "code-review")
```

## 🎯 Reputation System

Reputation scores are calculated using the formula:
```
Reputation = (Karma Balance × 100) / (Actions Verified + 1)
```

This encourages both earning karma and completing multiple verified actions.

## 🔧 Deployment

1. **Deploy the contract** using Clarinet
2. **Initialize action types** by calling `initialize-action-types`
3. **Add verifiers** using `add-verifier` 
4. **Start submitting actions** and building community karma!

## 📈 Error Codes

| Code | Description |
|------|-------------|
| u100 | Owner only function |
| u101 | Not a verifier |
| u102 | Action already verified |
| u103 | Invalid action type |
| u104 | Insufficient karma |
| u105 | User not found |
| u106 | Too many verifiers |
| u107 | Failed to add verifier |
| u108 | Cannot verify own action |

## 🤝 Contributing

This contract is designed to grow with your community. Add new action types, adjust rewards, and customize the verification process to fit your needs!

---

**Built with ❤️ using Clarity on Stacks**
