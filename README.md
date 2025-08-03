# 🏫 PTA DAO - Parent-Teacher Association Decentralized Autonomous Organization

A blockchain-based governance system for school communities to make transparent decisions about budgets and policies through democratic voting.

## 🌟 Features

- 👨‍👩‍👧‍👦 **Multi-role Membership**: Parents, teachers, and administrators
- 💰 **Treasury Management**: Community-funded budget with transparent allocation
- 🗳️ **Democratic Voting**: On-chain proposals and voting system
- 📊 **Budget Proposals**: Request funding for school initiatives
- 📋 **Policy Proposals**: Vote on school policies and decisions
- 🔍 **Transparent Tracking**: All votes and decisions recorded on blockchain

## 🚀 Getting Started

### Prerequisites

- Clarinet CLI installed
- Stacks wallet for testing

### Installation

```bash
clarinet new pta-dao-project
cd pta-dao-project
```

Copy the contract code into `contracts/pta-dao.clar`

### Testing

```bash
clarinet console
```

## 📖 Usage Guide

### 🔐 Joining the DAO

**As a Parent:**
```clarity
(contract-call? .pta-dao join-as-parent)
```

**As a Teacher:**
```clarity
(contract-call? .pta-dao join-as-teacher)
```

### 💵 Contributing to Treasury

```clarity
(contract-call? .pta-dao contribute-to-treasury u1000000)
```

### 📝 Creating Proposals

**Budget Proposal:**
```clarity
(contract-call? .pta-dao create-budget-proposal 
  "New Playground Equipment" 
  "Purchase slides and swings for elementary playground" 
  u5000000 
  'ST1RECIPIENT 
  "playground")
```

**Policy Proposal:**
```clarity
(contract-call? .pta-dao create-policy-proposal 
  "Extended Library Hours" 
  "Proposal to keep library open until 6 PM on weekdays")
```

### 🗳️ Voting on Proposals

```clarity
(contract-call? .pta-dao vote-on-proposal u1 true)
```

### ✅ Executing Approved Proposals

**Budget Execution:**
```clarity
(contract-call? .pta-dao execute-budget-proposal u1)
```

**Policy Execution:**
```clarity
(contract-call? .pta-dao execute-policy-proposal u2)
```

### 📊 Checking Information

**View Proposal:**
```clarity
(contract-call? .pta-dao get-proposal u1)
```

**Check Treasury:**
```clarity
(contract-call? .pta-dao get-treasury-balance)
```

**Member Status:**
```clarity
(contract-call? .pta-dao get-member-info 'ST1MEMBER)
```

## 🏗️ Contract Structure

### Member Types
- **Parents**: Can vote and create proposals
- **Teachers**: Can vote and create proposals  
- **Admins**: Can manage budget categories and add other admins

### Proposal Types
- **Budget**: Requests funding from treasury
- **Policy**: Non-financial governance decisions

### Voting Mechanism
- ⏰ 144 blocks voting period (~24 hours)
- 🎯 Simple majority wins
- 🚫 One vote per member per proposal
- ✅ Automatic execution after voting ends

## 🔧 Configuration

### Budget Categories
Admins can set budget allocations:
```clarity
(contract-call? .pta-dao set-budget-category "sports" u10000000)
```

### Treasury Management
- Community-funded through member contributions
- Transparent balance tracking
- Secure fund distribution to approved proposals

## 🛡️ Security Features

- Role-based access control
- Duplicate vote prevention
- Treasury balance validation
- Proposal execution safeguards

## 📈 Future Enhancements

- 📱 Web interface integration
- 📧 Notification system
- 📊 Advanced analytics dashboard
- 🏆 Reputation system for active members

## 🤝 Contributing

1. Fork the repository
2. Create feature branch
3. Submit pull request with tests

## 📄 License

MIT License - Built for educational communities worldwide! 🌍
```

**Git Commit Message:**
```
feat: implement PTA DAO MVP with voting, treasury, and proposal system
```

**GitHub Pull Request Title:**
```
🏫 Add PTA DAO MVP - Decentralized School Governance System
```

**GitHub Pull Request Description:**
```
## 🎯 Summary
Implements a complete Parent-Teacher Association DAO for decentralized school governance and budget management.

## ✨ Features Added
- Multi-role membership system (parents, teachers, admins)
- Community treasury with contribution tracking
- Democratic proposal and voting system
- Budget and policy proposal types
- Transparent execution of approved proposals
- Comprehensive read-only functions for data access

## 🔧 Technical Details
- 150+ lines of clean Clarity code
- Role-based access control with security checks
- Time-based voting periods (144 blocks)
- Treasury management with STX transfers
- Complete error handling and validation

## 📚 Documentation
- Comprehensive README with usage examples
- Clear API documentation for all functions
- Setup and testing instructions included

Ready for deployment and community testing! 🚀
