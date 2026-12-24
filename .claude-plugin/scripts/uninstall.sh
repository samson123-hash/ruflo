#!/usr/bin/env bash
# Ruflo uninstaller (safe by default).
#
# Dry run is the default: it prints everything it would change and changes nothing.
#   bash uninstall.sh            # dry run
#   bash uninstall.sh --yes      # actually remove
#
# What it removes:
#   1. The "ruflo" MCP server entry (via `claude mcp remove`).
#   2. The global npm package `ruflo` (only if installed globally).
#   3. Files in ~/.claude/commands and ~/.claude/agents whose name matches a
#      Ruflo pattern AND whose content mentions ruflo or claude-flow. Files that
#      don't mention either are never touched, even if the name looks similar.
#
# Read the dry-run list before using --yes. A file you wrote yourself is
# removed if it mentions ruflo or claude-flow.
set -u

DRY_RUN=1
for arg in "$@"; do
  case "$arg" in
    --yes|-y) DRY_RUN=0 ;;
    --dry-run) DRY_RUN=1 ;;
    -h|--help)
      sed -n '2,12p' "$0"; exit 0 ;;
    *) echo "Unknown option: $arg" >&2; exit 2 ;;
  esac
done

CLAUDE_DIR="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
PATTERNS=("*coordination*" "*sparc*" "*github*" "*hive-mind*" "*coordinator*" "*swarm*")

run() {
  if [ "$DRY_RUN" -eq 1 ]; then
    echo "  [dry run] $*"
  else
    "$@"
  fi
}

echo "Ruflo uninstall $( [ "$DRY_RUN" -eq 1 ] && echo '(dry run, nothing will be changed)' )"
echo ""

# 1. MCP server entry
echo "1. MCP server entry"
if command -v claude >/dev/null 2>&1; then
  if claude mcp list 2>/dev/null | grep -q "^ruflo"; then
    run claude mcp remove ruflo
  else
    echo "  no 'ruflo' MCP entry found"
  fi
else
  echo "  Claude CLI not found; remove any 'ruflo' entry from your Claude settings by hand"
fi
echo ""

# 2. Global npm package
echo "2. Global npm package"
if command -v npm >/dev/null 2>&1 && npm ls -g ruflo --depth=0 >/dev/null 2>&1; then
  run npm uninstall -g ruflo
else
  echo "  ruflo is not installed globally (npx cache is left alone; it is safe to ignore)"
fi
echo ""

# 3. Command and agent files created by Ruflo
echo "3. Command and agent files in $CLAUDE_DIR"
found=0
for dir in "$CLAUDE_DIR/commands" "$CLAUDE_DIR/agents"; do
  [ -d "$dir" ] || continue
  for pattern in "${PATTERNS[@]}"; do
    while IFS= read -r -d '' file; do
      if grep -qiE "ruflo|claude-flow" "$file" 2>/dev/null; then
        found=1
        run rm -f -- "$file"
      else
        echo "  skipped (does not mention ruflo): $file"
      fi
    done < <(find "$dir" -type f -name "$pattern" -print0 2>/dev/null)
  done
done
[ "$found" -eq 0 ] && echo "  no Ruflo files found"
echo ""

if [ "$DRY_RUN" -eq 1 ]; then
  echo "This was a dry run. Run again with --yes to make these changes."
else
  echo "Done. Project files created by 'ruflo init' are not removed; delete those folders yourself if you want them gone."
fi
