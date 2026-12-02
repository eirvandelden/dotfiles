# Git Worktree Tools

Generic, reusable tooling for opt-in git worktree setup across Rails, Node, and generic projects.

## Overview

This toolkit configures git worktrees on demand by:

1. **Symlinking shared files** from `.worktree-local/` using GNU Stow
2. **Configuring puma-dev** for Rails projects (enables `https://<name>.localhost` access)
3. **Integrating with Conductor** for seamless workspace creation
4. **Running explicitly** via `git worktree-init`

**Key benefit:** Run `git worktree add feature-branch`, then opt into setup only for the worktrees that need it.

## Quick Start

### Prerequisites

```bash
# Required
brew install stow

# Optional (for Rails projects)
brew install puma-dev
```

### Basic Usage

1. **Install the dotfiles** (if not already done):
   ```bash
   cd ~/dotfiles
   stow git
   ```

2. **Create a worktree**:
   ```bash
   cd ~/Developer/myproject
   git worktree add feature-branch
   cd feature-branch
   git worktree-init
   ```

3. **Access your app** (Rails with puma-dev):
   ```bash
   # Every worktree of a project shares the same URL
   https://myproject.localhost
   ```

### Manual Usage

You can also run the tools manually:

```bash
# Setup current directory
git worktree-init

# Setup specific worktree
git worktree-init /path/to/worktree

# Setup all worktrees in current repo
worktree-setup-all

# Cleanup before removing worktree
worktree-remove /path/to/worktree
git worktree remove /path/to/worktree
```

## Configuration

### `.worktree.yml`

Create `.worktree.yml` in your repository root to customize behavior:

```yaml
project:
  name: myproject      # Required for puma-dev naming
  type: rails          # Optional: auto-detected (rails, node, generic)

stow:
  enabled: true
  packages:
    - ruby             # Stow packages to symlink
    - neovim
  target: ~            # Where to create symlinks (default: current directory)
  source_dir: ~/.worktree-local  # Where packages are stored

puma_dev:
  enabled: true
  name: myproject-feature  # Defaults to worktree directory name
  domain: test             # TLD for puma-dev (default: test)
  dir: ~/.puma-dev         # Puma-dev symlink directory
```

**Note:** Configuration is optional. Sensible defaults work for most Rails projects.

### `.worktree-local/` Directory

Create a `.worktree-local/` directory in your repository root (or in `CONDUCTOR_ROOT_PATH` for Conductor) to store files that should be shared across all worktrees.

Example structure:

```
.worktree-local/
├── rails/              # Package name (used with stow)
│   ├── .env           # Shared environment variables
│   ├── config/
│   │   └── master.key # Shared Rails credentials key
│   └── storage/       # Shared Active Storage files
└── node/
    └── .env.local     # Shared Node environment
```

Then enable stow in `.worktree.yml`:

```yaml
stow:
  enabled: true
  packages:
    - rails  # or 'node' for Node projects
```

## Architecture

### Three-Layer Design

1. **Ruby Library Modules** (`lib/*.rb`)
   - `common.rb` - Base functionality (logging, git helpers, Conductor detection)
   - `detect.rb` - Project type detection (Rails/Node/generic)
   - `config.rb` - Configuration loading and validation
   - `symlinker.rb` - GNU Stow integration
   - `puma_dev.rb` - Puma-dev symlink management
   - `repository.rb` - Main working tree, default branch and the per-repository sweep lock
   - `sweep.rb` - Removal of merged worktrees, shared by `worktree-create` and `worktree-sweep`
   - `removal.rb` - The removal steps of one worktree (panes, helper, `git worktree remove`, branch), used by `sweep.rb`

2. **Executable Scripts**
   - `worktree-setup` - Main orchestration (detect → config → stow → puma-dev)
   - `worktree-setup-all` - Bulk setup for all worktrees
   - `worktree-remove` - Cleanup (remove puma-dev, unstow packages)
   - `worktree-create [--no-pane | --no-space] <name>` - Sweep merged/gone worktrees, then create `.worktrees/<name>` off `origin`'s default branch; prints its path. In herdr-app `--no-pane` opens no pane beside the caller but makes the change space (a login shell, no focus; a warning and nothing when herdr-app makes none); `--no-space` makes nothing on any backend; `--no-space` wins when both are given
   - `worktree-sweep [--detach]` - Sweep merged worktrees of the current repository; the lefthook pull hooks run it with `--detach`
   - `worktree-pane open|space|close <path>` / `worktree-pane label <path> <pane-id>` - Open, close, or rename the herdr pane rooted in a worktree
   - In a herdr-app terminal (`HC_TERMINAL_ID` set, `HERDR_ENV` not `1`), `worktree-pane` runs `herdr-app-pane` from the `herdr-app` package instead: `open` runs `herdr-app-pane open <path> --worktree` (a change space named after the worktree with a login shell, none when the change space exists), `close` runs `herdr-app-pane close-at <path>` (closes the change space and waits for its terminals, and exits 1 when it stays open, holds the coordinator or the caller, or holds another working agent, so the sweep keeps that worktree; `close <path> --including-own` passes `--including-own` through, which lets the space of the caller close, and herdr ignores it), `space` runs `herdr-app-pane open <path> --change-space` (the same space, but nothing beside the caller when herdr-app makes none; outside herdr-app it does nothing), and `label` does nothing, since herdr-app has no pane rename. `HERDR_APP_PANE` names another `herdr-app-pane`. The order is herdr, then herdr-app.

3. **Explicit Git Command**
   - `git worktree-init` - Runs `worktree-setup` for the current worktree or a provided path

### Sweep on pull

A pull that moves the checked-out branch fires `post-merge` (fast-forward) or `post-rewrite` (rebase). The shared `lefthook.yml` runs `worktree-sweep --detach` from both hooks. The pull returns at once; the sweep finishes in the background.

The sweep fetches `origin`'s default branch, then removes each clean worktree (untracked files under `docs/changes/` count as clean: they are local change artefacts) under `.worktrees/` whose PR is `MERGED`, or whose branch was pushed under its own name and is now in `origin/<default>`. A MERGED worktree whose HEAD is not the PR's head commit stays, with a warning, unless `origin/<default>` already holds its branch. A branch that was never pushed stays. The worktree that ran the pull stays too. `worktree-create` takes the same lock, so a sweep and a create never overlap in one repository. When a sweep holds it, `worktree-create` says so and waits. The sweep's fetch and each of its `gh` calls give up after `WORKTREE_TOOLS_TIME_LIMIT` seconds (default 30), so a sweep cannot keep the lock forever. `worktree-create`'s own calls have no limit, so Ctrl-C and terminal prompts still reach them.

A pull whose new commits change no files does not sweep. The hooks list the changed files for `migrations`; when that list is empty, lefthook skips every command of the hook, `sweep-worktrees` included. Only empty commits cause this, so the next pull or `worktree-create` sweeps instead.

### Rollout after the merge

The `git` package no longer ships global hooks. Run these on each machine, by hand:

- Restow the `git` package: `cd ~/Developer/dotfiles && stow -t "$HOME" -R git`.
- Check `ls -l ~/.config/git/hooks`. Trash the dangling links, `lefthook-wrapper` and the six hook scripts, with `trash`.
- Run `lefthook install` in `~/Developer/dotfiles`. It clones nothing there, since dotfiles holds the shared config itself, and writes the hooks it lists.

Follow-ups, one per repository, outside this repository:

- Each personal repository gets a `lefthook.yml` with the Starter config from the `new-repo-setup` skill, then `lefthook install`.
- Each work repository runs `lefthook install` for its own lefthook config.

Until a repository runs `lefthook install`, it runs no hooks: no branch guard, no linters.

### How It Works

1. **New worktree creation:**
   ```bash
   git worktree add feature-branch
   ```

2. **Run `git worktree-init`:**
   - Calls `worktree-setup` for the current worktree
   - Leaves unrelated repositories and branches untouched until you opt in

3. **`worktree-setup` orchestrates:**
   - Detects project type (Rails/Node/generic)
   - Loads `.worktree.yml` or uses defaults
   - Symlinks packages via GNU Stow
   - Configures puma-dev (Rails only)

4. **Result:**
   - Shared files available (`.env`, `master.key`, etc.)
   - Development server accessible at `https://<name>.<project>.localhost`
   - Ready for immediate development!

### Setting up new worktrees automatically

The shared `post-checkout` job runs `worktree-init-on-create` for a new linked worktree when the repository opts in:

```bash
git config worktree-tools.initOnCreate true
```

The job runs `worktree-init` during the new worktree's first `post-checkout`. Lefthook has already loaded its config by then, so the stowed `lefthook-local.yml` counts from the next hook run, not the first one. A failing `worktree-init` prints a warning and the checkout goes on. Without the opt-in, nothing runs and you set the worktree up with `git worktree-init`. The script skips a branch switch and a fresh clone.

## Conductor Integration

### Overview

Conductor is a Mac app for managing multiple coding agents in parallel. Each workspace is essentially a git worktree, so this tooling integrates seamlessly.

### Setup

1. **Copy the scripts into your project:**

   ```bash
   cd ~/Developer/myproject

   # Copy scripts from dotfiles
   cp ~/.config/conductor/scripts/{setup,run,archive} bin/
   chmod +x bin/{setup,run,archive}
   ```

2. **Create conductor.json:**

   ```json
   {
     "name": "myproject",
     "setup": "./bin/setup",
     "server": "./bin/run",
     "archive": "./bin/archive"
   }
   ```

   ```bash
   cat > conductor.json <<'JSON'
   {
     "name": "myproject",
     "setup": "./bin/setup",
     "server": "./bin/run",
     "archive": "./bin/archive"
   }
   JSON
   ```

**Note:** The scripts are static and reusable. After copying them to your project, you can customize them as needed.

#### Next Steps

1. **Setup shared files in .worktree-local:**
   ```bash
   # Copy Rails credentials key (needed by all worktrees)
   cp config/master.key .worktree-local/rails/config/

   # Edit shared environment variables
   $EDITOR .worktree-local/rails/.env
   ```

2. **Create `.worktree.yml`** (optional but recommended):
   ```yaml
   project:
     name: myproject

   stow:
     enabled: true
     packages:
       - rails

   puma_dev:
     enabled: true
   ```

3. **Create workspace in Conductor:**
   - Conductor will call `bin/setup`
   - `bin/setup` will call `worktree-setup`
   - Workspace is ready for development!

### Environment Variables

When running in Conductor, these variables are available:

- `CONDUCTOR_ROOT_PATH` - Path to the main repository (one level above workspace)
- `CONDUCTOR_WORKSPACE_PATH` - Path to the current workspace
- `CONDUCTOR_WORKSPACE_NAME` - Name of the workspace
- `CONDUCTOR_PORT` - First port in a range of 10 consecutive ports allocated to workspace

The generic worktree tooling automatically detects Conductor and adjusts behavior:
- Uses `CONDUCTOR_ROOT_PATH/.worktree-local/` for shared files
- Uses `CONDUCTOR_WORKSPACE_NAME` for puma-dev naming

The personal Conductor scripts in `~/.config/conductor/scripts/` intentionally use a fixed server port instead:
- `bin/run` always starts the app on port `3010`
- Personal AI workspaces are routed through `https://ai.<project>.localhost`

### Workspace Scripts

The scripts you copy from `~/.config/conductor/scripts/` provide Conductor integration:

#### `bin/setup`

Called when creating a new workspace. This script:

1. **Runs worktree-setup** - Sets up Stow symlinks and proxy configuration
2. **Does not** install dependencies, load secrets, create databases, or write `.env.local`

Add those steps in your project-specific copy if your app needs them.

#### `bin/run`

Starts the development server. Intelligently detects project type:

**Rails projects:**
1. Prefers `bin/dev` (Rails 7+ convention)
2. Falls back to `Procfile.dev` with foreman
3. Falls back to `bundle exec rails server`

**Node projects:**
1. Looks for `npm run dev`
2. Falls back to `npm run start:dev`
3. Falls back to `npm start`

This personal script always binds port `3010`. That matches the Caddy route for `ai.<project>.localhost`.

#### `bin/archive`

Called before removing a workspace. This script:

- Removes the workspace `.context/` directory
- Runs `worktree-remove` to clean up puma-dev, Caddy config, and Stow symlinks
- Does not drop databases or remove other app-specific resources unless you add that yourself

### Manual Worktree Setup

If you're creating worktrees manually (not using Conductor):

```bash
git worktree add feature-auth
cd feature-auth
./bin/setup  # Runs worktree-setup and any project-specific setup you add
```

To remove:

```bash
./bin/archive
cd ..
git worktree remove feature-auth
```

## Routing and Puma-dev Integration

### URL Naming Pattern

- **Every worktree of a project:** `https://myproject.localhost` — one URL per project, shared by the main worktree and every linked worktree. Whichever worktree's puma-dev entry was written most recently is what the URL proxies to.
- **Conductor personal AI workspace:** `https://ai.myproject.localhost`

### Port Assignment

- **Conductor personal AI scripts:** Fixed port `3010`
- **Main worktree:** Uses base port from config (default: 3000)
- **Feature worktrees:** Uses hash-based stable port offset (base + hash % 1000) — this stays per-worktree even though the URL doesn't, so multiple worktrees' dev servers can still run concurrently on distinct ports without clashing.

### How It Works

For standard worktrees:
1. Creates a symlink in `~/.puma-dev/` pointing to the worktree directory
2. Creates a `.pumadev` file in the worktree root with the assigned port
3. Puma-dev proxies `https://<name>.<domain>` to the specified port

For personal Conductor AI workspaces:
1. `bin/run` starts the app on port `3010`
2. Caddy routes `https://ai.<project>.localhost` to `127.0.0.1:3010`

## Troubleshooting

### Stow conflicts

**Problem:** Stow reports conflicts when symlinking files.

**Solution:**
- Remove conflicting files from the worktree
- Or adjust `.worktree.yml` to use a different target directory
- Or disable stow and manage symlinks manually

### Puma-dev not working

**Problem:** Can't access `https://<name>.localhost`

**Checklist:**
1. Is puma-dev installed? `brew install puma-dev`
2. Is puma-dev running? `puma-dev -V`
3. Is the symlink created? `ls -la ~/.puma-dev/`
4. Is the `.pumadev` file present? `cat .pumadev`
5. Check puma-dev logs: `tail -f ~/Library/Logs/puma-dev.log`

### Running setup explicitly

**Problem:** A worktree is missing symlinks or proxy setup.

**Solution:**
1. Run `git worktree-init` from inside the worktree
2. Or target a path directly: `git worktree-init /path/to/worktree`
3. For all worktrees in the repo, use `worktree-setup-all`

### Configuration errors

**Problem:** `worktree-setup` fails with a config error.

**Solution:**
- Check `.worktree.yml` syntax (valid YAML)
- Ensure source directories exist
- Validate project name (lowercase, no spaces)
- Enable `DEBUG=1` for detailed output: `DEBUG=1 worktree-setup`

### GNU Stow not found

**Problem:** `error: GNU Stow is required but not installed`

**Solution:**
```bash
brew install stow
```


## Advanced Usage

### Custom Configuration Per Worktree

You can override configuration by creating `.worktree.yml` in individual worktrees (though this is rarely needed).

### Using the Tools Directly

You can use the tools directly without the git alias:

```bash
git worktree add feature-branch
cd feature-branch
worktree-setup
```

## Development

### Running Tests

```bash
# Test common.rb
ruby -I. -r lib/common -e "include WorktreeTools::Helpers; log 'test'"

# Test detect.rb
ruby -I. -r lib/detect -e "puts WorktreeTools::ProjectDetector.new('.').detect!.project_type"

# Test config.rb
ruby -I. -r lib/config -e "puts WorktreeTools::WorktreeConfig.new('.').load!.inspect"
```

### Debugging

Enable verbose output:

```bash
DEBUG=1 worktree-setup
```

## Related Files

- `~/.config/git/config` - Git aliases including `git worktree-init`
- `~/.config/git/worktree-tools/worktree-init` - Explicit entrypoint for worktree setup
- `~/.config/git/worktree-tools/` - This toolkit
- `~/.puma-dev/` - Puma-dev symlinks directory
- `.worktree.yml` - Per-project configuration (in repo root)
- `.worktree-local/` - Shared files directory (in repo root or Conductor root)

## Credits

Built for managing worktrees across:
- Personal development environments
- Conductor workspaces
- CI/CD environments

Replaces project-specific scripts with a generic, reusable solution.
