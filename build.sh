#!/usr/bin/env bash
# Rebuild index.html and the web PDF from the one-column EU CV (cv/md/cv-viktor-ganin-main-eu.md) and copy the photo.
set -euo pipefail
SRC=$(cd "${CV_SRC:-$(dirname "$0")/../cv}" && pwd)
CV=${CV_MD:-$SRC/cv/md/cv-viktor-ganin-main-eu.md}
[[ -f $CV ]] || { echo "error: no CV at $CV" >&2; exit 1; }
cd "$(dirname "$0")"
cp "$SRC/viktor-ganin-photo.jpg" .

# Public copy of the CV: no lines marked <!-- private --> (contacts), and no city.
# The CV marks the city as <span data-city>City, </span>; drop the span and every keyword containing the city.
CITY=$(grep -o '<span data-city>[^<]*</span>' "$CV" | head -1 | sed -e 's/<[^>]*>//g' -e 's/, *$//')
[[ -n $CITY ]] || { echo "error: no <span data-city> in the CV" >&2; exit 1; }
PUB=$(mktemp --suffix=.md)
TMP=$(mktemp --suffix=.html)
trap 'rm -f "$TMP" "$PUB"' EXIT
grep -v -e '<!-- private -->' "$CV" \
  | sed -e 's|<span data-city>[^<]*</span>||g' \
        -e "/^<!-- pdf-keywords:/s/ [^,]*$CITY[^,]*,//g" > "$PUB"

# Web PDF: same print settings as scripts/cv-to-pdf.sh
{
  echo '<!doctype html><html><head><meta charset="utf-8"><title>Viktor Ganin — CV</title>'
  echo "<base href=\"file://$PWD/\">"
  echo '<style>@page{size:A4;margin:8mm 9mm} html,body{margin:0;background:#fff;-webkit-print-color-adjust:exact;print-color-adjust:exact} body{zoom:0.77} li{break-inside:avoid} a{color:#2f6db5}</style>'
  echo '</head><body>'
  cat "$PUB"
  echo '</body></html>'
} > "$TMP"
chromium-browser --headless --disable-gpu --no-sandbox --allow-file-access-from-files --no-pdf-header-footer \
  --print-to-pdf="$PWD/viktor-ganin-cv.pdf" "$TMP" >/dev/null 2>&1
# Copy <!-- pdf-author/subject/keywords: ... --> comments from the CV into the PDF metadata for ATS
/usr/bin/python3 - "$PUB" viktor-ganin-cv.pdf <<'PY'
import re, sys, pikepdf
src, out = sys.argv[1], sys.argv[2]
text = open(src, encoding="utf-8").read()
meta = dict(re.findall(r"^<!-- pdf-(author|subject|keywords): (.*?) -->$", text, re.M))
with pikepdf.open(out, allow_overwriting_input=True) as pdf:
    for key, value in meta.items():
        pdf.docinfo["/" + key.capitalize()] = value
    pdf.save(out)
PY
# Link-preview image (1200x630) for og:image
chromium-browser --headless --disable-gpu --no-sandbox --hide-scrollbars --allow-file-access-from-files \
  --window-size=1200,630 --screenshot="$PWD/og-image.png" "file://$PWD/og-image.html" >/dev/null 2>&1
[[ $(file -b og-image.png) == *"1200 x 630"* ]] || { echo "error: og-image.png not rendered at 1200x630" >&2; exit 1; }
{
  echo '<!doctype html><html lang="en"><head><meta charset="utf-8">'
  echo '<meta name="viewport" content="width=device-width, initial-scale=1">'
  echo '<meta name="robots" content="noindex">'
  echo '<title>Viktor Ganin — DevOps Engineer</title>'
  # Link preview (og-image.png, rendered from og-image.html above)
  echo '<meta name="description" content="Viktor Ganin, DevOps / Platform Engineer / SRE with 7 years running production AWS infrastructure, 5 of them on Kubernetes. Terraform, GitLab CI, Argo CD. CV and PDF download.">'
  echo '<meta property="og:type" content="profile"><meta property="og:url" content="https://v1k-t0r.github.io/">'
  echo '<meta property="og:title" content="Viktor Ganin — DevOps Engineer"><meta property="og:description" content="DevOps / Platform Engineer / SRE with 7 years running production AWS infrastructure, 5 of them on Kubernetes. Terraform, GitLab CI, Argo CD. CV and PDF download.">'
  echo '<meta property="og:image" content="https://v1k-t0r.github.io/og-image.png"><meta property="og:image:width" content="1200"><meta property="og:image:height" content="630"><meta property="og:image:alt" content="Viktor Ganin, DevOps Engineer | Platform Engineer | SRE">'
  echo '<meta name="twitter:card" content="summary_large_image">'
  echo '<script>try{var t=localStorage.getItem("theme");if(t)document.documentElement.className=t}catch(e){}</script>'
  # Same author/keywords as the PDF metadata
  sed -n 's/^<!-- pdf-\(author\|keywords\): \(.*\) -->$/<meta name="\1" content="\2">/p' "$PUB"
  echo '<style>body{margin:24px auto;max-width:960px;background:#fff}'
  echo '.pdf-btn{display:inline-block;margin-top:6px;background:#4F46E5;color:#fff !important;text-decoration:none;padding:5px 12px;border-radius:4px;font-size:13px;line-height:1.6}'
  echo '.pdf-btn:hover{background:#3730a3}'
  # Phones: stack the header cells (photo first), let the date rows wrap, narrow the indents; inline styles need !important
  echo '@media screen and (max-width:720px){'
  echo ' body{margin:12px}'
  echo ' body>div{font-size:14px !important}'
  echo ' body>div>table,body>div>table tbody,body>div>table td{display:block;width:100% !important;box-sizing:border-box}'
  echo ' body>div>table tr{display:flex;flex-direction:column}'
  echo ' body>div>table td{padding:0 0 12px 0 !important;text-align:left !important;white-space:normal !important}'
  echo ' body>div>table td:nth-child(2){order:-1;text-align:center !important}'
  echo ' body>div>table td:nth-child(3){line-height:1.9 !important}'
  echo ' body>div ul[style*="padding-left: 42px"]{padding-left:22px !important}'
  echo ' body>div [style*="justify-content: space-between"]{flex-wrap:wrap;column-gap:10px}'
  echo ' body>div>div[style*="gap: 24px"]{flex-direction:column;gap:10px !important}'
  echo ' img{width:110px !important;height:110px !important}'
  echo '}'
  # Dark theme: the CV colours are inline styles, so override them by their values; screen only, PDF and print stay light
  dark_rules() {
    local p=$1
    echo "$p{color-scheme:dark}"
    echo "$p body,$p body>div{background:#16181d !important;color:#e2e4e9 !important}"
    echo "$p [style*=\"color: #1a1a1a\"]{color:#e2e4e9 !important}"
    echo "$p [style*=\"color: #333\"]{color:#d2d5db !important}"
    echo "$p [style*=\"color: #444\"]{color:#b9bdc5 !important}"
    echo "$p [style*=\"color: #555\"]{color:#a9aeb7 !important}"
    echo "$p [style*=\"color: #777\"]{color:#939aa4 !important}"
    echo "$p [style*=\"color: #2d3a45\"]{color:#c3c8d0 !important}"
    echo "$p [style*=\"color: #4F46E5\"]{color:#8f96ff !important}"
    echo "$p [style*=\"solid #2d3a45\"]{border-color:#56687a !important}"
    echo "$p [style*=\"border-bottom: 2px solid #4F46E5\"]{border-bottom-color:#7b7ff7 !important}"
    echo "$p [style*=\"border-left: 5px solid #4F46E5\"],$p [style*=\"border-left: 2px solid #4F46E5\"]{border-left-color:#7b7ff7 !important}"
    echo "$p [style*=\"background: #E2E8F0\"]{background:#242a33 !important}"
    echo "$p [style*=\"background: #EEF2FF\"]{background:#20234a !important}"
    echo "$p [style*=\"solid #C7D2FE\"]{border-color:#3b3f73 !important}"
    echo "$p [style*=\"border: 1.5px solid #4F46E5\"]{border-color:#8f96ff !important}"
    echo "$p a{color:#8ab4f8}"
    echo "$p svg [fill=\"#4F46E5\"]{fill:#8f96ff}"
    echo "$p svg [stroke=\"#fff\"]{stroke:#16181d}"
    echo "$p .theme-btn{color:#e2e4e9;border-color:#8f96ff}"
  }
  echo '.theme-btn{display:inline-block;margin:6px 0 0 6px;background:transparent;color:#4F46E5;border:1px solid #4F46E5;border-radius:4px;padding:4px 9px;font-size:13px;line-height:1.6;cursor:pointer;vertical-align:top}'
  echo '.theme-btn:hover{background:rgba(79,70,229,.12)}'
  echo '@media screen{'
  dark_rules 'html.dark'
  echo '}'
  echo '@media screen and (prefers-color-scheme:dark){'
  dark_rules 'html:not(.light)'
  echo '}'
  echo '@media print{.pdf-btn,.theme-btn{display:none} @page{size:A4;margin:8mm 9mm} body{zoom:.77;margin:0} li{break-inside:avoid}}</style>'
  echo '</head><body>'
  # Leave the email address off the public page; put the download button under the last contact line (location)
  grep -v -e '^<!-- pdf-' "$PUB" \
    | sed '/Montenegro (CET)<\/span>/s|$|<br><br>\n<a class="pdf-btn" href="viktor-ganin-cv.pdf" download="Viktor_Ganin_CV.pdf">⤓ Download PDF</a> <button class="theme-btn" type="button" aria-label="Switch light or dark theme" title="Switch light or dark theme"><svg width="14" height="14" viewBox="0 0 24 24" style="vertical-align:-2px"><circle cx="12" cy="12" r="9" fill="none" stroke="currentColor" stroke-width="2.2"/><path d="M12 3a9 9 0 0 1 0 18z" fill="currentColor"/></svg></button>|'
  # Theme toggle: remembers the choice; without one the page follows the system setting
  echo '<script>(function(){var h=document.documentElement,b=document.querySelector(".theme-btn");'
  echo 'function dark(){return h.classList.contains("dark")||(!h.classList.contains("light")&&matchMedia("(prefers-color-scheme: dark)").matches)}'
  echo 'b.addEventListener("click",function(){var t=dark()?"light":"dark";h.className=t;try{localStorage.setItem("theme",t)}catch(e){}})})()</script>'
  echo '</body></html>'
} > index.html
if grep -qi -e 'mailto:' -e '@gmail\.com' -e 't\.me/' index.html; then echo "error: private contact still in index.html" >&2; exit 1; fi
if pdftotext viktor-ganin-cv.pdf - | grep -qi -e '@gmail\.com' -e 't\.me/'; then echo "error: private contact still in viktor-ganin-cv.pdf" >&2; exit 1; fi
INFO=$(pdfinfo viktor-ganin-cv.pdf)
grep -q '^Keywords:' <<<"$INFO" || { echo "error: PDF metadata missing" >&2; exit 1; }
grep -q 'class="pdf-btn"' index.html || { echo "error: download button missing" >&2; exit 1; }
grep -q 'class="theme-btn"' index.html || { echo "error: theme button missing" >&2; exit 1; }
if grep -q 'data-city' index.html || grep -qi "$CITY" og-image.html; then echo "error: city still in the public header" >&2; exit 1; fi
if grep -q "^Keywords:.*$CITY" <<<"$INFO" || grep -q "<meta name=\"keywords\"[^>]*$CITY" index.html; then echo "error: city still in the public keywords" >&2; exit 1; fi
echo "index.html and viktor-ganin-cv.pdf rebuilt"
