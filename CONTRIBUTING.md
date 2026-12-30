# Contributing to Bash-RMF

Thank you for considering contributing to Bash-RMF! This project automates NIST Risk Management Framework (RMF) tasks using Bash scripts.

## Getting Started

1. Fork the repository and clone your fork
2. Create a new branch for your feature or bug fix
3. Make your changes
4. Run the test suite and shellcheck
5. Submit a pull request

## Script Conventions

All scripts in this project follow these conventions:

- **Shebang**: `#!/bin/bash`
- **Safety**: `set -euo pipefail` at the top
- **Shared library**: Source `lib/common.sh` for shared functions
- **Argument parsing**: Support `--help`, `--system`, and `--help` / `-h`
- **Output**: Write to `systems/<name>/` directory, never to CWD
- **Logging**: Use `rmf_info`, `rmf_warn`, `rmf_error` from common.sh
- **Atomic writes**: Use `rmf_atomic_write` for file output
- **Validation**: Validate all user input before use

### Adding a new RMF step script

1. Place the script in the appropriate directory:
   - `rmf/prepare/` - Prepare step
   - `rmf/categorize/` - Categorize step
   - `rmf/select/` - Select step
   - `rmf/authorize/` - Authorize step
   - `rmf/assess/` - Assess step
   - Top-level: document generators (SSP, SOP, SAP)

2. Source `lib/common.sh` using a relative path from the script location:
   ```bash
   source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)/lib/common.sh"
   ```

3. Add `--help` / `-h` support with a usage string

4. Make the script executable: `chmod +x path/to/script.sh`

## Testing

- Run `bash -n` on all scripts for syntax checking
- Install `shellcheck` and run it on all scripts
- Run smoke tests: source `lib/common.sh` and call `rmf_prepare_system`

## Commit Convention

Use conventional commit prefixes:
- `fix:` - Bug fixes
- `feat:` - New features
- `docs:` - Documentation changes
- `refactor:` - Code refactoring
- `test:` - Adding or updating tests
