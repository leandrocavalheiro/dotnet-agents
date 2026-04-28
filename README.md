# dotnet-agents

Agent repository for use with Claude Code, OpenCode, Gemini CLI and Qwen Code.

## Structure

```
dotnet-agents/
├── agents/
│   └── blake.md        <- Frontend · Blazor
├── install.sh          <- Global installer
├── CHANGELOG.md
└── README.md
```

## Quick Install (single file)

You only need `install.sh`. If the `agents/` folder is not found locally,
it will clone the repository automatically.

```bash
# Download the installer
curl -fsSL https://raw.githubusercontent.com/leandrocavalheiro/dotnet-agents/main/install.sh -o install.sh

# Run it
chmod +x install.sh
./install.sh
```

## Global Installation

The installer copies all agents from `agents/` to each tool's global config:

```
~/.claude/agents/       -> Claude Code
~/.opencode/agents/     -> OpenCode
~/.gemini/agents/       -> Gemini CLI
~/.qwen/agents/         -> Qwen Code
```

And generates/updates each tool's root file:

```
~/.claude/CLAUDE.md
~/.opencode/CLAUDE.md
~/.gemini/GEMINI.md
~/.qwen/CLAUDE.md
```

## Version Management

The installer compares the available version against the installed one:

| Situation | Prompt |
|-----------|--------|
| New version available | "Update from vX to vY? [Y/n]" |
| Same version installed | "Reinstall vX? [y/N]" |
| Older version available | "Downgrade from vX to vY? [y/N]" |
| Not installed | Installs silently |

## Using Agents in a Project

**Single agent:**
```bash
echo '@~/.claude/agents/blake.md' > CLAUDE.md
```

**Multiple agents:**
```bash
cat > CLAUDE.md <<EOF
@~/.claude/agents/blake.md
@~/.claude/agents/riley.md
@~/.claude/agents/morgan.md
EOF
```

Then call them by name in chat:
> "Blake, create a paginated table component"
> "Riley, create the endpoint that feeds that table"

## Adding a New Agent

1. Create `agents/<name>.md` following the `blake.md` template
2. Run `./install.sh` again — it only acts on what changed, no existing config is overwritten without confirmation