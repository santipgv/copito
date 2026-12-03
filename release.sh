#!/bin/bash
# Publishes a new version of Copito.
#   ./release.sh 1.2.0          explicit version
#   ./release.sh patch|minor|major
# Updates VERSION, moves "Unreleased" in CHANGELOG.md under the new version,
# commits, tags vX.Y.Z and builds dist/Copito-X.Y.Z.zip. Pushing is up to you.
set -euo pipefail
cd "$(dirname "$0")"

[ $# -eq 1 ] || { echo "Usage: $0 <x.y.z | patch | minor | major>"; exit 1; }
if [ -n "$(git status --porcelain)" ]; then
  echo "There are uncommitted changes. Commit or stash them first."; exit 1
fi

CURRENT="$(tr -d '[:space:]' < VERSION)"
IFS=. read -r MA MI PA <<< "$CURRENT"
case "$1" in
  patch) NEW="$MA.$MI.$((PA + 1))" ;;
  minor) NEW="$MA.$((MI + 1)).0" ;;
  major) NEW="$((MA + 1)).0.0" ;;
  *)     NEW="$1" ;;
esac
[[ "$NEW" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Not a version: $NEW"; exit 1; }
if git rev-parse "v$NEW" >/dev/null 2>&1; then echo "Tag v$NEW already exists."; exit 1; fi
echo "Copito $CURRENT -> $NEW"

# Changelog: "## [Unreleased]" becomes "## [NEW] - date", with a fresh empty Unreleased on top.
TODAY="$(date +%Y-%m-%d)"
python3 - "$NEW" "$CURRENT" "$TODAY" <<'PY'
import sys, re
new, cur, today = sys.argv[1:]
p = "CHANGELOG.md"
s = open(p).read()
if "## [Unreleased]" not in s:
    sys.exit("CHANGELOG.md has no '## [Unreleased]' section")
body = s.split("## [Unreleased]", 1)[1].split("\n## [", 1)[0].strip()
if not body:
    print("warning: the Unreleased section is empty")
s = s.replace("## [Unreleased]", f"## [Unreleased]\n\n## [{new}] - {today}", 1)
repo = "https://github.com/santipgv/copito"
s = re.sub(r"\[Unreleased\]: .*", f"[Unreleased]: {repo}/compare/v{new}...HEAD\n[{new}]: {repo}/compare/v{cur}...v{new}", s, count=1)
open(p, "w").write(s)
PY

echo "$NEW" > VERSION
git add VERSION CHANGELOG.md
git commit -m "Release $NEW"
git tag -a "v$NEW" -m "Copito $NEW"
bash build.sh

echo ""
echo "Tagged v$NEW. Push it with:"
echo "  git push origin main --tags"
if command -v gh >/dev/null 2>&1; then
  read -r -p "Create the GitHub release now with dist/Copito-$NEW.zip? [y/N] " ans
  if [[ "$ans" =~ ^[yY] ]]; then
    git push origin HEAD --tags
    NOTES="$(python3 -c "import sys;s=open('CHANGELOG.md').read();print(s.split('## [$NEW]',1)[1].split('\n## [',1)[0].split('\n',1)[1].strip())")"
    gh release create "v$NEW" "dist/Copito-$NEW.zip" --title "Copito $NEW" --notes "$NOTES"
  fi
fi
