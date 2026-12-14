#!/usr/bin/env bash
# Install the Deep Research skills and web-search subagents for Google Antigravity.
#
#   ./install.sh                      global: ~/.gemini/config/{skills,agents}
#   ./install.sh --workspace <dir>    one project: <dir>/.agents/{skills,agents}
#   ./install.sh --legacy-ide         global, plus skills in ~/.gemini/antigravity/skills (older IDE builds)
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
skills_dst="$HOME/.gemini/config/skills"
agents_dst="$HOME/.gemini/config/agents"
legacy=0

while [ $# -gt 0 ]; do
  case "$1" in
    --workspace)
      [ $# -ge 2 ] || { echo "--workspace needs a directory" >&2; exit 2; }
      ws="$(cd "$2" && pwd)"
      skills_dst="$ws/.agents/skills"
      agents_dst="$ws/.agents/agents"
      shift 2 ;;
    --legacy-ide) legacy=1; shift ;;
    -h|--help) sed -n '2,7p' "$0"; exit 0 ;;
    *) echo "unknown option: $1" >&2; exit 2 ;;
  esac
done

copy_dirs() {  # copy_dirs <src-parent> <dst-parent>: replace each named folder wholesale
  local src="$1" dst="$2" d
  mkdir -p "$dst"
  for d in "$src"/*/; do
    d="$(basename "$d")"
    rm -rf "${dst:?}/$d"
    cp -R "$src/$d" "$dst/$d"
    echo "  $dst/$d"
  done
}

echo "Skills:"
copy_dirs "$here/skills" "$skills_dst"
if [ "$legacy" = 1 ]; then
  copy_dirs "$here/skills" "$HOME/.gemini/antigravity/skills"
fi
echo "Subagents:"
copy_dirs "$here/agents" "$agents_dst"

py="$(command -v python3 || command -v python || true)"
if [ -z "$py" ]; then
  echo "Warning: Python not found; the JSON validator needs Python 3 with pyyaml." >&2
elif ! "$py" -c "import yaml" 2>/dev/null; then
  echo "Warning: pyyaml is missing. Install it with: $py -m pip install pyyaml" >&2
fi

echo "Done. In Antigravity run /skills reload (CLI) or start a new conversation, then type /research <topic>."
