# Architecture Decision Records

This directory contains Architecture Decision Records (ADRs) documenting significant architectural decisions made in this infrastructure project.

## What is an ADR?

An Architecture Decision Record captures an important architectural decision along with its context and consequences. Each ADR describes:
- The context and problem
- The decision made
- Options considered
- Rationale for the decision
- Consequences (positive and negative)

## Format

Each ADR follows this structure:

```markdown
# ADR-NNN: Title

**Status**: Accepted | Proposed | Deprecated | Superseded by ADR-XXX

**Date**: YYYY-MM-DD

**Context**
What is the issue or problem we're addressing?

**Decision**
What decision did we make?

**Options Considered**
What alternatives did we evaluate?

**Rationale**
Why did we choose this option?

**Consequences**
What are the positive and negative consequences?
```

## Index

- [ADR-001: Flake-Parts and Import-Tree for Repository Structure](001-flake-parts-import-tree.md)
- [ADR-002: Roles and Features Pattern](002-roles-and-features.md)
- [ADR-003: Hardware Abstraction Layer](003-hardware-abstraction.md)
- [ADR-004: Agenix for Secrets Management](004-agenix-secrets.md)
- [ADR-005: Per-Host Update Strategies](005-per-host-updates.md)
- [ADR-006: NixOS Router vs Consumer Router](006-nixos-router.md)

## Decision Log

When a decision is superseded or changed, update the original ADR's status and create a new ADR explaining the change.

### Active Decisions

All ADRs listed above are currently active unless marked as Deprecated or Superseded.

### Pending Decisions

See [TODO.md](../../TODO.md) for open questions that may become ADRs once decided:
- Source of Truth: GitHub vs Forgejo first
- Backups: S3 Deep Archive vs Backblaze B2
- Router Hardware: 4-port vs 2-port + switch

## How to Add an ADR

1. Create a new file: `NNN-short-title.md` (use next available number)
2. Follow the ADR template above
3. Add to the index in this README
4. Commit with message: `docs(adr): add ADR-NNN for <topic>`

## References

- [ADR GitHub Org](https://adr.github.io/) - ADR best practices and examples
- [Documenting Architecture Decisions](https://cognitect.com/blog/2011/11/15/documenting-architecture-decisions) - Original blog post by Michael Nygard
