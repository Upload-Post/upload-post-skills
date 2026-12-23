#!/usr/bin/env bash
# Refresh the reference files of skills/upload-post from Upload-Post/upload-post-skill,
# the full API skill that is updated with every API change. Run it before publishing.
set -euo pipefail
cd "$(dirname "$0")/.."
src=$(mktemp -d); trap 'rm -rf "$src"' EXIT
git clone -q --depth 1 https://github.com/Upload-Post/upload-post-skill "$src/s"
out=skills/upload-post/references
{
  echo "# Upload-Post API: full reference"
  echo
  echo "Every endpoint group in one file. Read only the section you need: list them with \`grep -n '^## ' api.md\`."
  echo "\`YOUR_KEY\` below is the value of \`\$UPLOAD_POST_API_KEY\`; never print it."
  echo
  # Drop the frontmatter, the title and the setup sections that SKILL.md already has.
  awk 'NR==1&&/^---$/{f=1;next} f&&/^---$/{f=0;next} f{next} /^## Endpoints Reference/{p=1} p' "$src/s/SKILL.md" \
    | sed 's#](references/#](#g'
} > "$out/api.md"
cp "$src/s"/references/*.md "$out/"
echo "Synced from upload-post-skill $(git -C "$src/s" rev-parse --short HEAD)"
