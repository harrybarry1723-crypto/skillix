
A decentralized system for stackable proof of learning credentials built on the Stacks blockchain using Clarity smart contracts.

## Overview

Skillix enables institutions, organizations, and individual educators to issue verifiable micro-credentials that represent specific skills or learning achievements. These credentials are stackable, meaning learners can accumulate multiple related credentials to demonstrate comprehensive expertise in a field.

## Core Features

### 🎯 Skill Registry System
- **Skill Definition**: Create and manage skill categories with detailed metadata
- **Hierarchical Organization**: Skills can be organized into categories and subcategories  
- **Prerequisite Management**: Define skill prerequisites and learning pathways
- **Authority Control**: Only authorized entities can define new skills

### 🏆 Credential Management
- **Micro-Credential Issuance**: Issue verifiable credentials for specific skills
- **Stackable Credentials**: Combine multiple credentials to show comprehensive expertise
- **Verification System**: Anyone can verify the authenticity of issued credentials
- **Expiration Handling**: Support for credentials with expiration dates
- **Revocation Capability**: Ability to revoke credentials when necessary

### 🔐 Security & Trust
- **Immutable Records**: All credentials are permanently recorded on the blockchain
- **Cryptographic Verification**: Each credential is cryptographically signed
- **Authority Validation**: Only authorized issuers can grant specific credentials
- **Transparent History**: Complete audit trail of all credential activities

## Architecture

### Smart Contracts

#### 1. Skill Registry (`skill-registry.clar`)
Manages the definition and organization of skills:
- Skill creation and metadata management
- Category and hierarchy organization
- Prerequisite relationship tracking
- Authority management for skill definitions

#### 2. Credential Manager (`credential-manager.clar`)
Handles the issuance and verification of credentials:
- Micro-credential issuance and tracking
- Verification and validation logic
- Expiration and revocation management
- Learner credential portfolio management

## Data Structures

### Skills
```clarity
{
  skill-id: uint,
  name: (string-ascii 100),
  description: (string-ascii 500),
  category: (string-ascii 50),
  difficulty-level: uint,
  prerequisites: (list 10 uint),
  created-by: principal,
  created-at: uint
}
```

### Credentials
```clarity
{
  credential-id: uint,
  skill-id: uint,
  recipient: principal,
  issuer: principal,
  issued-at: uint,
  expires-at: (optional uint),
  evidence-uri: (optional (string-ascii 200)),
  revoked: bool
}
```

## Usage Examples

### For Skill Definers
1. Register as an authorized skill definer
2. Create skill categories and individual skills
3. Set prerequisites and difficulty levels
4. Maintain skill metadata and updates

### For Credential Issuers
1. Register as an authorized issuer for specific skills
2. Verify learner achievements
3. Issue micro-credentials with evidence links
4. Manage credential lifecycle (expiration, revocation)

### For Learners
1. Earn credentials by completing learning activities
2. Stack related credentials to show expertise
3. Share verifiable credential portfolios
4. Track learning progress and achievements

### For Verifiers
1. Look up any credential by ID
2. Verify credential authenticity and current status
3. Check issuer authorization for specific skills
4. Validate prerequisite completion chains

## Installation & Setup

### Prerequisites
- [Clarinet](https://docs.hiro.so/clarinet) installed
- Node.js and npm for testing
- Stacks wallet for deployment

### Local Development
```bash
# Clone and setup
git clone <repository-url>
cd skillix
npm install

# Check contracts
clarinet check

# Run tests
clarinet test

# Console interaction
clarinet console
```

### Contract Deployment
```bash
# Deploy to testnet
clarinet deploy --testnet

# Deploy to mainnet
clarinet deploy --mainnet
```

## Testing

The project includes comprehensive test suites for:
- Skill creation and management
- Credential issuance workflows
- Verification processes
- Edge cases and error conditions
- Authority and permission controls

## Security Considerations

- **Authority Management**: Careful control over who can define skills and issue credentials
- **Verification Integrity**: Robust verification that prevents unauthorized credential creation
- **Data Immutability**: Once issued, credentials cannot be altered (only revoked)
- **Privacy Balance**: Public verification while protecting sensitive learner information

## Future Enhancements

- **Cross-Chain Compatibility**: Integration with other blockchain networks
- **Advanced Analytics**: Skill trend analysis and learning pathway optimization
- **API Integration**: REST APIs for external system integration
- **Mobile App**: Native mobile application for credential management
- **AI Recommendations**: Smart learning pathway suggestions

## Contributing

1. Fork the repository
2. Create your feature branch
3. Write comprehensive tests
4. Ensure all contracts pass `clarinet check`
5. Submit a pull request

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Support

For questions, issues, or feature requests:
- Open an issue in the GitHub repository
- Join our community Discord
- Check the documentation wiki

---

**Skillix** - Empowering verifiable, stackable learning in the decentralized future.