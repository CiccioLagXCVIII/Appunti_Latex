#!/usr/bin/env bash
set -e

# Usa la cartella corrente se contiene Full_Esercitazioni.tex, altrimenti la cartella dello script
if [ ! -f "Full_Esercitazioni.tex" ]; then
  cd "$(dirname "$0")"
fi
if [ ! -f "Full_Esercitazioni.tex" ]; then
  echo "ERRORE: Full_Esercitazioni.tex non trovato nella cartella corrente." >&2
  exit 1
fi

# Opzionale: pagine da forzare in B/N anche se contengono immagini JPEG RGB
# Esempio: FORCE_BN_PAGES="65,66"  (lascia vuoto "" per rilevamento 100% automatico)
FORCE_BN_PAGES="65,66"

BUILD_LOG=$(mktemp)
GS_LOG=$(mktemp)
trap 'rm -f "$BUILD_LOG" "$GS_LOG"' EXIT

#AA Menu di scelta
#BB La scelta si può passare anche come argomento (es. ./compilaEAnalizza.sh 1)
SCELTA="${1:-}"
if [ -z "$SCELTA" ]; then
  echo ""
  echo "Cosa vuoi fare?"
  echo "  1) Solo compilare Full_Esercitazioni"
  echo "  2) Compilare e creare i PDF colori e B/N"
  echo "  q) Esci"
  read -rp "Scelta: " SCELTA
fi

case "$SCELTA" in
  1|2) ;;
  q|Q) exit 0 ;;
  *) echo "ERRORE: scelta non valida: '$SCELTA'" >&2; exit 1 ;;
esac

#AA Compilazione
#BB Due passate esplicite di XeLaTeX (indice e riferimenti incrociati)
for PASSATA in 1 2; do
  echo "==> Compilazione di Full_Esercitazioni.tex (passata $PASSATA/2)..."
  if ! xelatex -interaction=nonstopmode -halt-on-error Full_Esercitazioni.tex >"$BUILD_LOG" 2>&1; then
    echo "ERRORE durante la compilazione di Full_Esercitazioni.tex!" >&2
    if [ -f "Full_Esercitazioni.log" ]; then
      grep -n -A 4 "^!" Full_Esercitazioni.log | head -n 40 >&2 || true
    fi
    tail -n 20 "$BUILD_LOG" >&2
    exit 1
  fi
done

TOTAL_PAGES=$(pdfinfo Full_Esercitazioni.pdf | awk -F: '/^Pages:/ {gsub(/ /,"",$2); print $2}')
TOTAL_SHEETS=$(( (TOTAL_PAGES + 1) / 2 ))
echo "==> OK! Full_Esercitazioni.pdf: $TOTAL_PAGES pagine ($TOTAL_SHEETS fogli fronte-retro)"

#BB Con la scelta 1 lo script termina qui
if [ "$SCELTA" = "1" ]; then
  exit 0
fi

if ! command -v gs >/dev/null 2>&1; then
  echo "ERRORE: Ghostscript ('gs') non installato, impossibile analizzare/dividere il PDF." >&2
  exit 1
fi

echo "==> Analisi inchiostro CMYK..."
COLOR_PAGES=$(gs -o - -sDEVICE=inkcov Full_Esercitazioni.pdf 2>&1 | LC_ALL=C awk -v skip="$FORCE_BN_PAGES" '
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
  if ! gs -q -dBATCH -dNOPAUSE -sDEVICE=pdfwrite -dPDFSETTINGS=/prepress -dPreserveAnnots=false -dNOOUTLINES \
      -sPageList="$COLOR_LIST" -sOutputFile=pagineColori.pdf Full_Esercitazioni.pdf >"$GS_LOG" 2>&1; then
    echo "ERRORE durante la creazione di pagineColori.pdf:" >&2
    cat "$GS_LOG" >&2
    exit 1
  fi
  COL_P=$(pdfinfo pagineColori.pdf | awk -F: '/^Pages:/ {gsub(/ /,"",$2); print $2}')
fi

if [ "$BN_LIST" != "-" ]; then
  if ! gs -q -dBATCH -dNOPAUSE -sDEVICE=pdfwrite -dPDFSETTINGS=/prepress -dPreserveAnnots=false -dNOOUTLINES \
      -sPageList="$BN_LIST" -sOutputFile=pagineBiancoNero.pdf Full_Esercitazioni.pdf >"$GS_LOG" 2>&1; then
    echo "ERRORE durante la creazione di pagineBiancoNero.pdf:" >&2
    cat "$GS_LOG" >&2
    exit 1
  fi
  BN_P=$(pdfinfo pagineBiancoNero.pdf | awk -F: '/^Pages:/ {gsub(/ /,"",$2); print $2}')
fi

echo "----------------------------------------------------------------------"
echo " Pagine singole a COLORI (per stampa mista da file unico Full_Esercitazioni.pdf):"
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
