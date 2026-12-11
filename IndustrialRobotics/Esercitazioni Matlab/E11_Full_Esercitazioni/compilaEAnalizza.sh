#!/usr/bin/env bash
set -e
cd "$(dirname "$0")"

echo "==> Compilazione di main.tex con XeLaTeX..."
latexmk -xelatex -quiet -interaction=nonstopmode main.tex

TOTAL_PAGES=$(pdfinfo main.pdf | awk -F: '/^Pages:/ {gsub(/ /,"",$2); print $2}')
TOTAL_SHEETS=$(( (TOTAL_PAGES + 1) / 2 ))
echo "==> OK! Generato main.pdf: $TOTAL_PAGES pagine ($TOTAL_SHEETS fogli fronte-retro)"

if command -v gs >/dev/null 2>&1; then
  echo "==> Analisi inchiostro CMYK per la copisteria..."
  COLOR_PAGES=$(gs -o - -sDEVICE=inkcov main.pdf 2>&1 | LC_ALL=C awk '
    /CMYK OK/ {
      p++
      if (($1+0) > 0.00001 || ($2+0) > 0.00001 || ($3+0) > 0.00001) {
        printf "%s%d", (c++ ? "," : ""), p
      }
    }
  ')

  COLOR_SHEETS=$(echo "$COLOR_PAGES" | tr ',' '\n' | awk -v tot="$TOTAL_PAGES" '
    NF > 0 { seen[int(($1 - 1) / 2) + 1] = 1 }
    END {
      first = 1
      for (s = 1; s <= int((tot + 1) / 2); s++) {
        if (seen[s]) {
          p1 = 2*s - 1; p2 = 2*s
          if (!first) printf ", "
          first = 0
          if (p2 <= tot) printf "%d-%d", p1, p2
          else printf "%d", p1
        }
      }
    }
  ')

  echo "----------------------------------------------------------------------"
  echo " Pagine singole a COLORI (file unico in copisteria):"
  echo "   ${COLOR_PAGES:-nessuna}"
  echo ""
  echo " Fogli fronte-retro con colore (se devi creare 2 file separati):"
  echo "   ${COLOR_SHEETS:-nessuno}"
  echo "----------------------------------------------------------------------"
else
  echo "(Ghostscript 'gs' non installato: salta l'analisi colori)"
fi
