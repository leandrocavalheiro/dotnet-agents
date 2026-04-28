#!/usr/bin/env bash
# =============================================================================
# install.sh — dotnet-agents Global Installer
#
# Usage:
#   ./install.sh              Install all agents from local ./agents/ folder
#                             (or clone repo automatically if not found)
#
# What it does:
#   1. Locates agent .md files (local or via git clone)
#   2. For each AI tool (Claude Code, OpenCode, Gemini CLI, Qwen Code):
#      - Creates ~/.{tool}/agents/ if needed
#      - Compares installed version vs available version
#      - Asks user whether to install / update / reinstall / downgrade
#      - Updates the tool's root file with @imports
#   3. Cleans up temp clone if used
#
# Repo: https://github.com/leandrocavalheiro/dotnet-agents
# =============================================================================

set -euo pipefail

# =============================================================================
# Config
# =============================================================================

REPO_URL="https://github.com/leandrocavalheiro/dotnet-agents.git"
REPO_BRANCH="main"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
AGENTS_SUBDIR="agents"
TEMP_DIR=""

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
RED='\033[0;31m'
BLUE='\033[0;34m'
BOLD='\033[1m'
DIM='\033[2m'
RESET='\033[0m'

info()    { echo -e "${CYAN}i${RESET}  $*"; }
success() { echo -e "${GREEN}ok${RESET} $*"; }
warn()    { echo -e "${YELLOW}!${RESET}  $*"; }
error()   { echo -e "${RED}x${RESET}  $*" >&2; }
header()  { echo -e "\n${BOLD}── $* ${RESET}"; }
dim()     { echo -e "${DIM}$*${RESET}"; }

# =============================================================================
# Cleanup trap
# =============================================================================

cleanup() {
  if [[ -n "$TEMP_DIR" && -d "$TEMP_DIR" ]]; then
    dim "   Cleaning up temp directory..."
    rm -rf "$TEMP_DIR"
  fi
}
trap cleanup EXIT

# =============================================================================
# Version helpers
# =============================================================================

# Extract agent-version from a .md file
get_version() {
  local file="$1"
  grep -m1 'agent-version:' "$file" 2>/dev/null | sed 's/.*agent-version:[[:space:]]*//' | tr -d '`' | xargs
}

# Compare semver: returns "gt" "eq" "lt"
compare_versions() {
  local v1="$1" v2="$2"
  if [[ "$v1" == "$v2" ]]; then echo "eq"; return; fi
  local winner
  winner=$(printf '%s\n%s\n' "$v1" "$v2" | sort -V | tail -1)
  [[ "$winner" == "$v1" ]] && echo "gt" || echo "lt"
}

# =============================================================================
# Banner
# =============================================================================

echo -e "${CYAN}"
cat <<'EOF'
    ██████╗  ██████╗ ████████╗███╗  ██╗███████╗████████╗
    ██╔══██╗██╔═══██╗╚══██╔══╝████╗ ██║██╔════╝╚══██╔══╝
    ██║  ██║██║   ██║   ██║   ██╔██╗██║█████╗     ██║
    ██║  ██║██║   ██║   ██║   ██║╚████║██╔══╝     ██║
    ██████╔╝╚██████╔╝   ██║   ██║ ╚███║███████╗   ██║
    ╚═════╝  ╚═════╝    ╚═╝   ╚═╝  ╚══╝╚══════╝   ╚═╝
              A G E N T S  ·  G L O B A L  I N S T A L L E R
EOF
echo -e "${RESET}"
echo -e "  Repo: ${DIM}${REPO_URL}${RESET}"
echo ""

# =============================================================================
# Step 1 — Locate agent files (local or clone)
# =============================================================================

header "Step 1 · Locating agent files"

AGENTS_DIR="$SCRIPT_DIR/$AGENTS_SUBDIR"

if [[ -d "$AGENTS_DIR" ]] && compgen -G "$AGENTS_DIR/*.md" > /dev/null 2>&1; then
  success "Local agents folder found: $AGENTS_DIR"
else
  warn "Local agents folder not found or empty."
  info  "Cloning repository..."

  if ! command -v git &>/dev/null; then
    error "git is not installed. Please install git and try again."
    exit 1
  fi

  TEMP_DIR="$(mktemp -d)"
  info "Temp dir: $TEMP_DIR"

  git clone --depth 1 --branch "$REPO_BRANCH" "$REPO_URL" "$TEMP_DIR" 2>&1 \
    | sed 's/^/   /'

  AGENTS_DIR="$TEMP_DIR/$AGENTS_SUBDIR"

  if [[ ! -d "$AGENTS_DIR" ]]; then
    error "agents/ folder not found in repository."
    exit 1
  fi

  success "Repository cloned successfully."
fi

# Collect agent files
AGENT_FILES=()
while IFS= read -r -d '' f; do
  AGENT_FILES+=("$f")
done < <(find "$AGENTS_DIR" -maxdepth 1 -name "*.md" -print0 2>/dev/null | sort -z)

if [[ ${#AGENT_FILES[@]} -eq 0 ]]; then
  error "No agent .md files found in: $AGENTS_DIR"
  exit 1
fi

echo ""
echo -e "  ${BOLD}Available agents:${RESET}"
for f in "${AGENT_FILES[@]}"; do
  name="$(basename "$f" .md)"
  role="$(sed -n '2p' "$f" | tr -d '*')"
  ver="$(get_version "$f")"
  echo -e "    ${GREEN}*${RESET} ${BOLD}${name}${RESET}  ${DIM}v${ver}${RESET}  —  ${role}"
done

# =============================================================================
# Step 2 — Detect AI tools
# =============================================================================

header "Step 2 · Detecting AI tools"

declare -A TOOL_CONFIG_DIR
declare -A TOOL_ROOT_FILE

TOOL_CONFIG_DIR["claude"]="$HOME/.claude"
TOOL_ROOT_FILE["claude"]="CLAUDE.md"

TOOL_CONFIG_DIR["opencode"]="$HOME/.opencode"
TOOL_ROOT_FILE["opencode"]="CLAUDE.md"

TOOL_CONFIG_DIR["gemini"]="$HOME/.gemini"
TOOL_ROOT_FILE["gemini"]="GEMINI.md"

TOOL_CONFIG_DIR["qwen"]="$HOME/.qwen"
TOOL_ROOT_FILE["qwen"]="CLAUDE.md"

TOOLS_ALL=(claude opencode gemini qwen)

for tool in "${TOOLS_ALL[@]}"; do
  if command -v "$tool" &>/dev/null; then
    success "Found: $tool"
  else
    info "Not found in PATH: $tool (will install anyway)"
  fi
done

# =============================================================================
# Step 3 — Install agents per tool
# =============================================================================

header "Step 3 · Installing agents"

for tool in "${TOOLS_ALL[@]}"; do
  CONFIG_DIR="${TOOL_CONFIG_DIR[$tool]}"
  ROOT_FILE="${TOOL_ROOT_FILE[$tool]}"
  DEST_AGENTS_DIR="$CONFIG_DIR/agents"
  DEST_ROOT="$CONFIG_DIR/$ROOT_FILE"

  echo ""
  echo -e "  ${BOLD}[${tool}]${RESET}  ${DIM}${CONFIG_DIR}${RESET}"

  mkdir -p "$DEST_AGENTS_DIR"

  IMPORT_LINES=""

  for agent_file in "${AGENT_FILES[@]}"; do
    agent_name="$(basename "$agent_file")"
    agent_id="$(basename "$agent_file" .md)"
    dest="$DEST_AGENTS_DIR/$agent_name"

    available_ver="$(get_version "$agent_file")"

    # ── Determine action based on installed version ──────────────────────────
    ACTION="install"   # default
    installed_ver=""

    if [[ -f "$dest" ]]; then
      installed_ver="$(get_version "$dest")"
      cmp="$(compare_versions "$available_ver" "$installed_ver")"

      echo ""
      echo -e "    Agent : ${BOLD}${agent_id}${RESET}"
      echo -e "    Installed : ${DIM}v${installed_ver}${RESET}   Available : ${CYAN}v${available_ver}${RESET}"

      case "$cmp" in
        gt)
          echo -e "    ${GREEN}New version available.${RESET}"
          read -rp "    Update from v${installed_ver} to v${available_ver}? [Y/n] " ans
          ans="${ans:-Y}"
          [[ "$ans" =~ ^[Yy]$ ]] && ACTION="update" || ACTION="skip"
          ;;
        eq)
          echo -e "    ${YELLOW}Same version already installed.${RESET}"
          read -rp "    Reinstall v${available_ver}? [y/N] " ans
          ans="${ans:-N}"
          [[ "$ans" =~ ^[Yy]$ ]] && ACTION="reinstall" || ACTION="skip"
          ;;
        lt)
          echo -e "    ${RED}Available version is older than installed.${RESET}"
          read -rp "    Downgrade from v${installed_ver} to v${available_ver}? [y/N] " ans
          ans="${ans:-N}"
          [[ "$ans" =~ ^[Yy]$ ]] && ACTION="downgrade" || ACTION="skip"
          ;;
      esac
    else
      echo ""
      echo -e "    Agent : ${BOLD}${agent_id}${RESET}  ${DIM}v${available_ver}${RESET}  ${CYAN}(new)${RESET}"
      ACTION="install"
    fi

    # ── Execute action ────────────────────────────────────────────────────────
    case "$ACTION" in
      install)
        cp "$agent_file" "$dest"
        success "    ${agent_id} installed (v${available_ver})"
        ;;
      update)
        BACKUP="${dest}.bak.$(date +%Y%m%d_%H%M%S)"
        cp "$dest" "$BACKUP"
        dim "    Backup saved: $(basename "$BACKUP")"
        cp "$agent_file" "$dest"
        success "    ${agent_id} updated (v${installed_ver} -> v${available_ver})"
        ;;
      reinstall)
        cp "$agent_file" "$dest"
        success "    ${agent_id} reinstalled (v${available_ver})"
        ;;
      downgrade)
        BACKUP="${dest}.bak.$(date +%Y%m%d_%H%M%S)"
        cp "$dest" "$BACKUP"
        dim "    Backup saved: $(basename "$BACKUP")"
        cp "$agent_file" "$dest"
        warn "    ${agent_id} downgraded (v${installed_ver} -> v${available_ver})"
        ;;
      skip)
        dim "    ${agent_id} skipped."
        # Still include in imports even if skipped
        ;;
    esac

    IMPORT_LINES+="@agents/${agent_name}"$'\n'
  done

  # ── Update root file ────────────────────────────────────────────────────────
  echo ""
  if [[ -f "$DEST_ROOT" ]]; then
    if grep -q "<!-- ai-agents -->" "$DEST_ROOT" 2>/dev/null; then
      perl -i -0pe \
        's/<!-- ai-agents -->.*?<!-- \/ai-agents -->/<!-- ai-agents -->\n'"$(echo "$IMPORT_LINES" | sed 's/\//\\\//g')"'<!-- \/ai-agents -->/s' \
        "$DEST_ROOT"
      success "  $ROOT_FILE updated"
    else
      printf '\n<!-- ai-agents -->\n%s<!-- /ai-agents -->\n' "$IMPORT_LINES" >> "$DEST_ROOT"
      success "  $ROOT_FILE updated (section appended)"
    fi
  else
    cat > "$DEST_ROOT" <<EOF
# AI Agents

<!-- ai-agents -->
${IMPORT_LINES}<!-- /ai-agents -->
EOF
    success "  $ROOT_FILE created"
  fi

done

# =============================================================================
# Summary
# =============================================================================

echo ""
echo -e "${GREEN}${BOLD}+------------------------------------------------+${RESET}"
echo -e "${GREEN}${BOLD}|   dotnet-agents installation complete!         |${RESET}"
echo -e "${GREEN}${BOLD}+------------------------------------------------+${RESET}"
echo ""
echo -e "  ${YELLOW}To activate agents in a project, create a local CLAUDE.md:${RESET}"
echo ""
echo -e "    ${CYAN}# Single agent:${RESET}"
echo -e "    echo '@~/.claude/agents/blake.md' > CLAUDE.md"
echo ""
echo -e "    ${CYAN}# Multiple agents:${RESET}"
echo -e "    printf '@~/.claude/agents/blake.md\\n@~/.claude/agents/riley.md\\n' > CLAUDE.md"
echo ""
echo -e "  ${YELLOW}Then call them by name in chat:${RESET}"
echo -e "    ${DIM}\"Blake, create a paginated table component\"${RESET}"
echo -e "    ${DIM}\"Riley, create the endpoint that feeds that table\"${RESET}"
echo ""