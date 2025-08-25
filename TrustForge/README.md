# Trust Forge

A decentralized service agreement platform built with Clarity smart contracts that enables secure contract management between clients and service providers with escrow protection and milestone tracking.

## Overview

Trust Forge solves the trust problem in freelance and service-based work by providing a transparent, blockchain-based platform where clients can securely hire providers with built-in payment protection, milestone tracking, and dispute resolution mechanisms.

## Features

- **Secure Service Agreements**: Create detailed contracts with terms, deadlines, and payment amounts
- **Escrow Protection**: Client funds are held securely until milestones are completed
- **Milestone-Based Payments**: Break projects into trackable deliverables with percentage-based releases
- **Reputation System**: Build user profiles with completion history and earnings tracking
- **Dispute Resolution**: Built-in mediation system for contract conflicts
- **Platform Sustainability**: 2.5% platform fee structure for ongoing development

## Quick Start

### Creating a Service Agreement

```clarity
;; Client creates agreement with provider
(contract-call? .trust-forge create-agreement 
  'SP-PROVIDER-ADDRESS
  "Website Development"
  "Build responsive website with 5 pages and contact form"
  u10000
  u2016) ;; deadline in blocks
```

### Provider Workflow

```clarity
;; Provider accepts the agreement
(contract-call? .trust-forge accept-agreement u1)

;; Add project milestones
(contract-call? .trust-forge add-milestone u1 u1 "Design mockups" u30)
(contract-call? .trust-forge add-milestone u1 u2 "Frontend development" u50)
(contract-call? .trust-forge add-milestone u1 u3 "Testing and deployment" u20)

;; Mark milestones complete
(contract-call? .trust-forge complete-milestone u1 u1)
```

### Client Workflow

```clarity
;; Fund the escrow after provider acceptance
(contract-call? .trust-forge fund-escrow u1 u10000)

;; Approve completed milestones to release payment
(contract-call? .trust-forge approve-milestone u1 u1)
```

## Core Functions

| Function | Access | Description |
|----------|--------|-------------|
| `create-agreement` | Client | Create new service contract |
| `accept-agreement` | Provider | Accept proposed work |
| `fund-escrow` | Client | Deposit payment into escrow |
| `add-milestone` | Both Parties | Define project milestones |
| `complete-milestone` | Provider | Mark work as completed |
| `approve-milestone` | Client | Release milestone payment |
| `complete-agreement` | Provider | Mark entire project complete |
| `initiate-dispute` | Either Party | Start dispute process |
| `resolve-dispute` | Owner | Administrative resolution |

## Contract States

### Agreement Status Flow
1. **pending** → Provider hasn't accepted yet
2. **accepted** → Provider accepted, awaiting funding
3. **active** → Funded and work in progress
4. **completed** → All milestones finished
5. **disputed** → Under dispute resolution

### Milestone Flow
1. **created** → Milestone defined with payment percentage
2. **completed** → Provider marks as done
3. **approved** → Client approves and payment releases

## Security Features

- **Input Validation**: All user inputs validated for security
- **Escrow Protection**: Funds locked until milestone approval
- **Dual Authorization**: Key actions require both parties
- **Anti-Self-Contracting**: Prevents users from contracting themselves
- **Deadline Enforcement**: Time-based contract validity
- **Dispute Mediation**: Owner-controlled conflict resolution

## Error Codes

- `u401` - Unauthorized access
- `u404` - Agreement/milestone not found
- `u400` - Invalid input data
- `u402` - Insufficient funds
- `u403` - Deadline passed
- `u405` - Already completed
- `u406` - Dispute already exists

## Use Cases

### Freelance Services
- **Web Development**: Frontend/backend development projects
- **Design Work**: Logo, UI/UX, graphic design projects
- **Content Creation**: Writing, video production, marketing content
- **Consulting**: Business, technical, or strategic consulting

### Professional Services
- **Legal Services**: Contract review, legal research
- **Accounting**: Bookkeeping, tax preparation, financial analysis
- **Marketing**: Campaign management, SEO, social media
- **Technical Support**: IT services, software maintenance

### Creative Projects
- **Art Commissions**: Custom artwork, illustrations
- **Music Production**: Composition, mixing, mastering
- **Photography**: Event, product, portrait photography
- **Video Production**: Commercials, documentaries, tutorials

## Payment Structure

- **Platform Fee**: 2.5% of milestone payments
- **Payment Method**: Percentage-based milestone releases
- **Escrow Security**: Funds held until client approval
- **Automatic Distribution**: Fees and payments distributed on approval

## Best Practices

### For Clients
- Define clear project requirements and deliverables
- Set realistic deadlines and payment amounts
- Break large projects into logical milestones
- Review and approve milestones promptly

### For Providers
- Accept only projects you can complete
- Communicate progress regularly
- Deliver quality work on time
- Mark milestones complete accurately

## Testing

The contract includes comprehensive validation and error handling. Test scenarios should cover:
- Invalid input data handling
- Unauthorized access attempts
- Deadline and payment edge cases
- Dispute resolution workflows
- Milestone approval sequences

## Contributing

This project is designed for blockchain competitions and real-world freelance platforms. Contributions welcome for:
- Enhanced milestone tracking
- Advanced dispute resolution
- Integration with external services
- Gas optimization improvements