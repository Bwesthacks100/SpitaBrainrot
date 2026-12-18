# 1. Foundation

Inspect the repository and available Studio, Rojo, Luau, Blender and testing tools. Preserve existing files and user edits. Establish version control if appropriate, a source-to-Studio mapping, typed shared contracts, configurable settings, isolated development saves and a repeatable test command. Document setup in README.md and module ownership in docs/ARCHITECTURE.md. Use one developer sequentially unless a team is available. PAM owns integration and assigns disjoint files to gameplay, world, art, UI, economy, backend and QA contributors as needed.

## Acceptance checks

Build a minimal place and check server and client bootstrap exactly once. Record the actual command and output. Studio unavailable means runtime verification stays pending.
