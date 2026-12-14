# Style Guides and Implementation Patterns

This directory contains style guides and implementation patterns for this NixOS infrastructure project. Unlike Architecture Decision Records (which document *what* we chose and *why*), these documents explain *how* we implement things consistently.

## What Goes Here?

**Style guides**: Coding conventions, patterns, and idioms specific to this repository
**Implementation patterns**: Reusable code structures and abstractions
**Tactical guidelines**: "How to write X" rather than "Why we use X"

## Format

Each guide follows this structure:

```markdown
# Pattern: Title

**Category**: Abstraction | Convention | Workflow | Integration

**Status**: Active | Deprecated | Superseded by X

## Problem

What repetitive task or complexity does this pattern solve?

## Pattern

The code structure or convention.

## Example

Concrete example showing the pattern in use.

## Rules

Guidelines for when and how to use this pattern.

## Pitfalls

Common mistakes to avoid.
```

## Index

### Abstractions
- [Pattern: Service Option Helpers](service-option-helpers.md) - mkServiceOptionSet for homelab services
- [Pattern: Nix Wrapper Modules](nix-wrapper-modules.md) - Package apps with config baked in

### Conventions
- [Pattern: specialArgs Usage](specialargs-usage.md) - What goes in specialArgs vs options
- [Pattern: keys.nix Single Source](keys-single-source.md) - Public keys management

### Workflows
- [Pattern: Deployment Progression](deployment-progression.md) - From nixos-rebuild to deploy-rs
- [Pattern: Distributed Builds Setup](distributed-builds.md) - Central builder configuration

### Integrations
- [Pattern: Homepage Dashboard Generation](homepage-dashboard.md) - Auto-generate dashboard from services

## Relationship to ADRs

**ADRs** (`docs/arch/`): "We chose agenix over sops-nix because..."
**Style guides** (`docs/style/`): "Here's how we write agenix secrets in modules..."

ADRs are about decisions. Style guides are about implementation.

## Contributing

When you find yourself:
- Writing the same code pattern 3+ times
- Explaining "how we do X" to someone (including AI assistants)
- Wishing there was a standard way to do something

That's a signal to document the pattern here.

## References

- [Architecture Decision Records](../arch/README.md) - For architectural decisions
- [ARCHITECTURE.md](../../ARCHITECTURE.md) - Overall technical design
- [CLAUDE.md](../../CLAUDE.md) - AI assistant guidance
