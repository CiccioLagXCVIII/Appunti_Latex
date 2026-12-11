#!/usr/bin/env bash
set -e

# Usa la cartella corrente se contiene main.tex, altrimenti la cartella dello script
if [ ! -f "main.tex" ]; then
  cd "$(dirname "$0")"
fi
if [ ! -f "main.tex" ]; then
  echo "ERRORE: main.tex non trovato nella cartella corrente." >&2
  exit 1
fi

# Opzionale: pagine da forzare in B/N anche se contengono immagini JPEG RGB
# Esempio: FORCE_BN_PAGES="65,66"  (lascia vuoto "" per rilevamento 100% automatico)
FORCE_BN_PAGES="65,66"

BUILD_LOG=$(mktemp)
trap 'rm -f "$BUILD_LOG"' EXIT

echo "==> Compilazione di main.tex con XeLaTeX..."
if ! latexmk -xelatex -interaction=nonstopmode main.tex >"$BUILD_LOG" 2>&1; then
  echo "" >&2
  echo "ERRORE durante la compilazione di main.tex!" >&2
  echo "----------------------------------------------------------------------" >&2
  if [ -f "main.log" ]; then
    grep -n -A 4 "^!" main.log | head -n 40 >&2 || true
  fi
  echo "----------------------------------------------------------------------" >&2
  tail -n 20 "$BUILD_LOG" >&2
  exit 1
fi

TOTAL_PAGES=$(pdfinfo main.pdf | awk -F: '/^Pages:/ {gsub(/ /,"",$2); print $2}')
TOTAL_SHEETS=$(( (TOTAL_PAGES + 1) / 2 ))
echo "==> OK! main.pdf: $TOTAL_PAGES pagine ($TOTAL_SHEETS fogli fronte-retro)"

if ! command -v gs >/dev/null 2>&1; then
  echo "ERRORE: Ghostscript ('gs') non installato, impossibile analizzare/dividere il PDF." >&2
  exit 1
fi

echo "==> Analisi inchiostro CMYK..."
COLOR_PAGES=$(gs -o - -sDEVICE=inkcov main.pdf 2>&1 | LC_ALL=C awk -v skip="$FORCE_BN_PAGES" '
  BEGIN {
    n = split(skip, arr, /[, ]+/)
    for (i = 1; i <= n; i++) if (arr[i] != "") forced_bn[arr[i]+0] = 1
  }
  /CMYK OK/ {
    p++
    if (!forced_bn[p] && (($1+0) > 0.00001 || ($2+0) > 0.00001 || ($3+0) > 0.00001)) {
      printf "%s%d", (c++ ? "," : ""), p
    }
  }
')

# Calcolo automatico intervalli compatti (coppie dispari-pari) per COLORI e B/N
read -r COLOR_LIST BN_LIST < <(
  LC_ALL=C awk -v tot="$TOTAL_PAGES" -v pages="$COLOR_PAGES" '
    function build_ranges(want,   s, in_run, r_start, r_end, out) {
      in_run = 0; out = ""
      for (s = 1; s <= num_sheets; s++) {
        if ((is_color[s] ? 1 : 0) == want) {
          if (!in_run) { r_start = 2*s - 1; in_run = 1 }
          r_end = 2*s
          if (r_end > tot) r_end = tot
        } else if (in_run) {
          out = out (out == "" ? "" : ",") (r_start == r_end ? r_start : r_start "-" r_end)
          in_run = 0
        }
      }
      if (in_run) {
        out = out (out == "" ? "" : ",") (r_start == r_end ? r_start : r_start "-" r_end)
      }
      return (out == "" ? "-" : out)
    }
    BEGIN {
      num_sheets = int((tot + 1) / 2)
      n = split(pages, arr, ",")
      for (i = 1; i <= n; i++) {
        if (arr[i] != "") is_color[int((arr[i] - 1) / 2) + 1] = 1
      }
      printf "%s %s\n", build_ranges(1), build_ranges(0)
    }
  '
)

echo "==> Estrazione PDF per la copisteria..."
rm -f pagineColori.pdf pagineBiancoNero.pdf
COL_P=0
BN_P=0

if [ "$COLOR_LIST" != "-" ]; then
  gs -q -dBATCH -dNOPAUSE -sDEVICE=pdfwrite -dPDFSETTINGS=/prepress -dDOPDFMARKS=false \
    -sPageList="$COLOR_LIST" -sOutputFile=pagineColori.pdf main.pdf
  COL_P=$(pdfinfo pagineColori.pdf | awk -F: '/^Pages:/ {gsub(/ /,"",$2); print $2}')
fi

if [ "$BN_LIST" != "-" ]; then
  gs -q -dBATCH -dNOPAUSE -sDEVICE=pdfwrite -dPDFSETTINGS=/prepress -dDOPDFMARKS=false \
    -sPageList="$BN_LIST" -sOutputFile=pagineBiancoNero.pdf main.pdf
  BN_P=$(pdfinfo pagineBiancoNero.pdf | awk -F: '/^Pages:/ {gsub(/ /,"",$2); print $2}')
fi

echo "----------------------------------------------------------------------"
echo " Pagine singole a COLORI (per stampa mista da file unico main.pdf):"
echo "   ${COLOR_PAGES:-nessuna}"
echo ""
if [ "$COL_P" -gt 0 ]; then
  echo " pagineColori.pdf     -> $COL_P pagine ($(( (COL_P + 1) / 2 )) fogli)  | intervalli: $COLOR_LIST"
else
  echo " pagineColori.pdf     -> non creato (nessuna pagina a colori)"
fi
if [ "$BN_P" -gt 0 ]; then
  echo " pagineBiancoNero.pdf -> $BN_P pagine ($(( (BN_P + 1) / 2 )) fogli) | intervalli: $BN_LIST"
else
  echo " pagineBiancoNero.pdf -> non creato (nessuna pagina in B/N)"
fi
echo ""
echo " Verifica totale: $((COL_P + BN_P)) / $TOTAL_PAGES pagine"
echo "----------------------------------------------------------------------"
