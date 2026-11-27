#!/usr/bin/env bash
# Rend docs/rapport.md en PDF A4 (rendu proche de GitHub) : docs/rapport.pdf. Outils : pandoc, google-chrome, pdfinfo.
set -euo pipefail
cd "$(dirname "$0")/.."
OUT=$(mktemp -d)
cat > "$OUT/style.css" <<'C'
@page { size: A4; margin: 15mm 14mm; }
body { font-family: -apple-system, "Segoe UI", Helvetica, Arial, sans-serif; font-size: 10.5pt; line-height: 1.4; color: #1f2328; }
h1 { font-size: 17pt; border-bottom: 1px solid #d0d7de; padding-bottom: 4px; margin: 0 0 8px; }
h2 { font-size: 13pt; border-bottom: 1px solid #d0d7de; padding-bottom: 3px; margin: 14px 0 6px; }
table { border-collapse: collapse; width: 100%; margin: 6px 0; font-size: 9pt; }
th, td { border: 1px solid #d0d7de; padding: 3px 6px; vertical-align: top; }
th { background: #f6f8fa; }
code { background: #eff1f3; padding: 0 3px; border-radius: 3px; font-size: 88%; }
img { max-width: 100%; }
ul { margin: 4px 0; padding-left: 20px; } p { margin: 5px 0; }
blockquote { margin: 4px 0; padding: 0 10px; color: #59636e; border-left: 3px solid #d0d7de; }
C
pandoc docs/rapport.md -f gfm -t html5 -s --metadata title=" " -c "$OUT/style.css" -o docs/_rapport.html
sed -i 's#<header id="title-block-header">.*</header>##' docs/_rapport.html
google-chrome --headless --no-sandbox --disable-gpu --no-pdf-header-footer --print-to-pdf="$OUT/rapport.pdf" "file://$PWD/docs/_rapport.html" 2>/dev/null
rm -f docs/_rapport.html
cp "$OUT/rapport.pdf" docs/rapport.pdf
pdfinfo docs/rapport.pdf | grep Pages
