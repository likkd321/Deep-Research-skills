#!/usr/bin/env bash
# Checks the Google Antigravity bundle in antigravity/ and its installer.
# Runs the installer against a throwaway HOME; never touches the real ~/.gemini.
# Run:  bash tests/test_antigravity_bundle.sh   (exit 0 = all pass)

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
AG="$ROOT_DIR/antigravity"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

fail() { echo "FAIL: $*" >&2; exit 1; }

SKILLS="research research-add-items research-add-fields research-deep research-report"

# 1. The bundled validator and search modules stay in sync with the Claude Code copies.
diff -q "$ROOT_DIR/skills/research-zh/research/validate_json.py" "$AG/skills/research/scripts/validate_json.py" >/dev/null \
  || fail "antigravity validate_json.py differs from skills/research-zh/research/validate_json.py"
for m in "$ROOT_DIR"/agents/web-search-modules/*.md; do
  diff -q "$m" "$AG/agents/web-search-agent/modules/$(basename "$m")" >/dev/null \
    || fail "module $(basename "$m") differs from agents/web-search-modules"
done

# 2. Frontmatter parses, names match folders, Antigravity limits hold, no model is pinned.
python3 - "$AG" $SKILLS <<'EOF'
import pathlib, sys, yaml
ag = pathlib.Path(sys.argv[1]); skills = sys.argv[2:]
def fm(path):
    text = path.read_text(encoding="utf-8")
    assert text.startswith("---\n"), f"{path}: no frontmatter"
    head, body = text.split("---", 2)[1:]
    return yaml.safe_load(head), body
for s in skills:
    p = ag / "skills" / s / "SKILL.md"
    meta, body = fm(p)
    assert meta.get("name") == s, f"{p}: name {meta.get('name')!r} != folder {s!r}"
    assert 0 < len(meta.get("description", "")) <= 1024, f"{p}: description missing or over 1024 chars"
    assert len(p.read_bytes()) < 24000, f"{p}: over Antigravity's 24,000-byte skill body limit"
    assert "model" not in meta, f"{p}: skills must not pin a model"
bodies = {}
for a in ("web-search-agent", "web-search-agent-deep"):
    p = ag / "agents" / a / "agent.md"
    meta, body = fm(p)
    assert meta.get("name") == a and meta.get("description"), f"{p}: bad name/description"
    assert meta.get("model") == "inherit", f"{p}: model must stay 'inherit' (the user picks models at run time)"
    assert "tools" not in meta, f"{p}: a mistyped tools list can hang Antigravity subagents; leave it out"
    for bad in ("~/.claude", "WebSearch", "WebFetch"):
        assert bad not in body, f"{p}: Claude-specific {bad!r} left in body"
    bodies[a] = body
base = bodies["web-search-agent"].rstrip()
assert bodies["web-search-agent-deep"].startswith(base), "deep agent must share the base methodology verbatim"
assert "Deep-Judgment Requirements" in bodies["web-search-agent-deep"][len(base):], "deep agent lost its judgment section"
EOF

# 3. Global install, then workspace install; both are idempotent.
for _ in 1 2; do HOME="$TMP/home" bash "$AG/install.sh" >/dev/null 2>&1; done
mkdir -p "$TMP/ws"
HOME="$TMP/home" bash "$AG/install.sh" --workspace "$TMP/ws" >/dev/null 2>&1
for base in "$TMP/home/.gemini/config" "$TMP/ws/.agents"; do
  for s in $SKILLS; do
    diff -q "$AG/skills/$s/SKILL.md" "$base/skills/$s/SKILL.md" >/dev/null || fail "$base: skill $s not installed"
  done
  [[ -f "$base/skills/research/scripts/validate_json.py" ]] || fail "$base: validator not installed"
  for a in web-search-agent web-search-agent-deep; do
    [[ -f "$base/agents/$a/agent.md" ]] || fail "$base: agent $a not installed"
  done
  [[ -f "$base/agents/web-search-agent/modules/general-web.md" ]] || fail "$base: modules not installed"
done
[[ ! -e "$TMP/home/.gemini/antigravity" ]] || fail "legacy IDE path must only be written with --legacy-ide"

echo "PASS: antigravity bundle"
