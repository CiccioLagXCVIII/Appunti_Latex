#!/usr/bin/env bash
set -euo pipefail

SECONDS=0

# --- Configurazione ---
TEX_BASE="Full_Esercitazioni"
TEX_FILE="${TEX_BASE}.tex"
PDF_FILE="${TEX_BASE}.pdf"

# Opzionale: pagine da forzare in B/N (es. "82,125,139" per risparmiare su pagine con poco colore).
# Le immagini RGB in scala di grigi (es. pagg. 63-64) vengono già filtrate automaticamente.
FORCE_BN_PAGES=""

# Soglie verifica cromatica pixel (fase 2, 72 DPI)
CHROMA_TOL=18        # scarto minimo tra canali R,G,B (0..255) per considerare un pixel colorato
MIN_COLOR_PIXELS=30  # numero minimo di pixel colorati per classificare la pagina a colori

# Tariffe copisteria (€ / facciata) per stima costi finale
COST_COLOR="0.20"
COST_BN_FIRST="0.10"
BN_THRESHOLD=20
COST_BN_AFTER="0.04"

# --- Posizionamento nella cartella del documento ---
if [ ! -f "$TEX_FILE" ]; then
  cd "$(dirname "$0")"
fi
if [ ! -f "$TEX_FILE" ]; then
  echo "ERRORE: $TEX_FILE non trovato nella cartella corrente." >&2
  exit 1
fi

TMP_DIR=$(mktemp -d)
BUILD_LOG="$TMP_DIR/build.log"
INK_LOG="$TMP_DIR/inkcov.log"
GS_COL_LOG="$TMP_DIR/gs_col.log"
GS_BN_LOG="$TMP_DIR/gs_bn.log"
trap 'rm -rf "$TMP_DIR" "${TEX_BASE}.xdv"' EXIT

# --- Menu di scelta ---
# La scelta si può passare anche come argomento (es. ./compilaEAnalizza.sh 2)
SCELTA="${1:-}"
if [ -z "$SCELTA" ]; then
  echo ""
  echo "Cosa vuoi fare?"
  echo "  1) Solo compilare $TEX_BASE"
  echo "  2) Compilare e creare i PDF colori e B/N"
  echo "  3) Solo analizzare e creare i PDF (senza ricompilare)"
  echo "  q) Esci"
  read -rp "Scelta: " SCELTA
fi

case "$SCELTA" in
  1|2|3) ;;
  q|Q) exit 0 ;;
  *) echo "ERRORE: scelta non valida: '$SCELTA'" >&2; exit 1 ;;
esac

# --- Compilazione XeLaTeX ottimizzata ---
run_xelatex() {
  local label="$1"
  shift
  echo "==> Compilazione di $TEX_FILE ($label)..."
  if ! xelatex -interaction=nonstopmode -halt-on-error "$@" "$TEX_FILE" >"$BUILD_LOG" 2>&1; then
    echo "ERRORE durante la compilazione di $TEX_FILE!" >&2
    if [ -f "${TEX_BASE}.log" ]; then
      grep -n -A 4 "^!" "${TEX_BASE}.log" | head -n 40 >&2 || true
    fi
    tail -n 20 "$BUILD_LOG" >&2
    exit 1
  fi
}

if [ "$SCELTA" = "1" ] || [ "$SCELTA" = "2" ]; then
  if ! command -v xelatex >/dev/null 2>&1; then
    echo "ERRORE: 'xelatex' non installato." >&2
    exit 1
  fi

  # Passata 1 veloce: -no-pdf evita la generazione intermedia del PDF (xdvipdfmx)
  run_xelatex "passata 1/2 - aux/toc veloce" -no-pdf

  # Passata 2: genera il PDF finale con indice e riferimenti aggiornati
  run_xelatex "passata 2/2 - generazione PDF"

  # Passata 3 automatica solo se LaTeX segnala riferimenti/indice non ancora stabili
  if [ -f "${TEX_BASE}.log" ] && grep -Eq "Rerun to get|Label\(s\) may have changed|Please rerun LaTeX" "${TEX_BASE}.log"; then
    run_xelatex "passata 3/3 - stabilizzazione riferimenti"
  fi
  rm -f "${TEX_BASE}.xdv"
fi

if [ ! -f "$PDF_FILE" ]; then
  echo "ERRORE: $PDF_FILE non trovato. Esegui prima la compilazione (scelta 1 o 2)." >&2
  exit 1
fi

if ! command -v pdfinfo >/dev/null 2>&1; then
  echo "ERRORE: 'pdfinfo' (poppler-utils) non installato." >&2
  exit 1
fi

TOTAL_PAGES=$(pdfinfo "$PDF_FILE" | awk -F: '/^Pages:/ {gsub(/ /,"",$2); print $2}')
TOTAL_SHEETS=$(( (TOTAL_PAGES + 1) / 2 ))
echo "==> OK! $PDF_FILE: $TOTAL_PAGES pagine ($TOTAL_SHEETS fogli fronte-retro)"

if [ "$SCELTA" = "1" ]; then
  echo "==> Completato in ${SECONDS}s."
  exit 0
fi

if ! command -v gs >/dev/null 2>&1; then
  echo "ERRORE: Ghostscript ('gs') non installato, impossibile analizzare/dividere il PDF." >&2
  exit 1
fi

# --- Fase 1: Analisi CMYK inkcov (scarta subito B/N puri e individua pagine bianche) ---
echo "==> Analisi inchiostro CMYK (fase 1/2)..."
gs -q -o - -sDEVICE=inkcov "$PDF_FILE" >"$INK_LOG"

INK_SUMMARY=$(
  LC_ALL=C awk -v skip="$FORCE_BN_PAGES" '
    BEGIN {
      n = split(skip, arr, /[, ]+/)
      for (i = 1; i <= n; i++) if (arr[i] != "") forced_bn[arr[i]+0] = 1
      cand = ""; blank = ""
    }
    /CMYK OK/ {
      p++
      c = $1+0; m = $2+0; y = $3+0; k = $4+0
      if (c <= 0.000001 && m <= 0.000001 && y <= 0.000001 && k <= 0.000001) {
        blank = blank (blank == "" ? "" : ",") p
      } else if (!forced_bn[p] && (c > 0.00001 || m > 0.00001 || y > 0.00001)) {
        cand = cand (cand == "" ? "" : ",") p
      }
    }
    END {
      printf "%s %s\n", (cand == "" ? "-" : cand), (blank == "" ? "-" : blank)
    }
  ' "$INK_LOG"
)
read -r CANDIDATE_PAGES BLANK_PAGES <<< "$INK_SUMMARY"

# --- Fase 2: Verifica cromatica reale sui pixel delle sole pagine candidate ---
COLOR_PAGES=""
FALSE_POS_PAGES=""

if [ "$CANDIDATE_PAGES" != "-" ]; then
  if command -v python3 >/dev/null 2>&1; then
    echo "==> Verifica cromatica pixel sulle pagine candidate (fase 2/2)..."
    cat <<'PYEOF' >"$TMP_DIR/check_chroma.py"
import sys

cand_pages = [int(x) for x in sys.argv[1].split(",") if x]
tol = int(sys.argv[2])
min_px = int(sys.argv[3])
stream = sys.stdin.buffer

def read_ppm(s):
    tokens = []
    while len(tokens) < 4:
        ch = s.read(1)
        if not ch:
            return None
        if ch in b" \t\r\n":
            continue
        if ch == b"#":
            s.readline()
            continue
        tok = bytearray(ch)
        while True:
            c = s.read(1)
            if not c or c in b" \t\r\n":
                break
            tok += c
        tokens.append(bytes(tok))
    if tokens[0] != b"P6":
        raise ValueError(f"Header PPM inatteso: {tokens[0]!r}")
    w, h, maxval = int(tokens[1]), int(tokens[2]), int(tokens[3])
    nbytes = w * h * 3 * (2 if maxval > 255 else 1)
    data = s.read(nbytes)
    if len(data) != nbytes:
        raise ValueError("Stream PPM troncato")
    return data

real_color = []
false_pos = []

for p in cand_pages:
    data = read_ppm(stream)
    if data is None:
        break
    r = data[0::3]
    g = data[1::3]
    b = data[2::3]
    # Controllo veloce a livello C: se R == G == B ovunque è grigio puro al 100%
    if r == g == b:
        false_pos.append(str(p))
        continue
    cnt = 0
    for rv, gv, bv in zip(r, g, b):
        if abs(rv - gv) > tol or abs(gv - bv) > tol or abs(rv - bv) > tol:
            cnt += 1
            if cnt >= min_px:
                break
    if cnt >= min_px:
        real_color.append(str(p))
    else:
        false_pos.append(str(p))

print(",".join(real_color) if real_color else "-", ",".join(false_pos) if false_pos else "-")
PYEOF

    CHROMA_OUT=$(
      gs -q -dBATCH -dNOPAUSE -sDEVICE=ppmraw -r72 -sPageList="$CANDIDATE_PAGES" -o - "$PDF_FILE" \
        | python3 "$TMP_DIR/check_chroma.py" "$CANDIDATE_PAGES" "$CHROMA_TOL" "$MIN_COLOR_PIXELS"
    )
    read -r COLOR_PAGES FALSE_POS_PAGES <<< "$CHROMA_OUT"
    [ "$COLOR_PAGES" = "-" ] && COLOR_PAGES=""
    [ "$FALSE_POS_PAGES" = "-" ] && FALSE_POS_PAGES=""
  else
    echo "ATTENZIONE: 'python3' non trovato, salto verifica pixel (possibili falsi positivi RGB)." >&2
    COLOR_PAGES="$CANDIDATE_PAGES"
  fi
fi

# --- Calcolo intervalli fronte-retro (dispari-pari) e stima costi ---
RANGE_STATS=$(
  LC_ALL=C awk \
    -v tot="$TOTAL_PAGES" \
    -v pages="$COLOR_PAGES" \
    -v blanks="$BLANK_PAGES" \
    -v c_col="$COST_COLOR" \
    -v c_bn1="$COST_BN_FIRST" \
    -v bn_thr="$BN_THRESHOLD" \
    -v c_bn2="$COST_BN_AFTER" '
    function build_ranges(want,   s, in_run, r_start, r_end, out) {
      in_run = 0; out = ""
      for (s = 1; s <= num_sheets; s++) {
        if ((is_color_sheet[s] ? 1 : 0) == want) {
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
    function calc_cost(n_col, n_bn,   cost_bn) {
      if (n_bn <= bn_thr) cost_bn = n_bn * c_bn1
      else cost_bn = bn_thr * c_bn1 + (n_bn - bn_thr) * c_bn2
      return n_col * c_col + cost_bn
    }
    BEGIN {
      num_sheets = int((tot + 1) / 2)
      if (pages != "" && pages != "-") {
        n = split(pages, arr, ",")
        for (i = 1; i <= n; i++) if (arr[i] != "") {
          p = arr[i] + 0
          is_color_page[p] = 1
          is_color_sheet[int((p - 1) / 2) + 1] = 1
        }
      }
      n_blanks = 0
      if (blanks != "" && blanks != "-") {
        nb = split(blanks, barr, ",")
        for (i = 1; i <= nb; i++) if (barr[i] != "") {
          is_blank[barr[i] + 0] = 1
          n_blanks++
        }
      }
      single_col = 0; single_bn = 0; sep_col = 0; sep_bn = 0
      for (p = 1; p <= tot; p++) {
        if (is_blank[p]) continue
        s = int((p - 1) / 2) + 1
        if (is_color_page[p]) single_col++; else single_bn++
        if (is_color_sheet[s]) sep_col++; else sep_bn++
      }
      printf "%s %s %d %d %d %d %d %.2f %.2f\n", \
        build_ranges(1), build_ranges(0), n_blanks, \
        single_col, single_bn, sep_col, sep_bn, \
        calc_cost(single_col, single_bn), calc_cost(sep_col, sep_bn)
    }
  '
)
read -r COLOR_LIST BN_LIST N_BLANKS SINGLE_COL SINGLE_BN SEP_COL SEP_BN COST_SINGLE COST_SEP <<< "$RANGE_STATS"

# --- Estrazione PDF in parallelo ---
echo "==> Estrazione PDF per la copisteria (in parallelo)..."
rm -f esercitazioniColori.pdf esercitazioniBiancoNero.pdf
COL_P=0
BN_P=0
PID_COL=""
PID_BN=""

if [ "$COLOR_LIST" != "-" ]; then
  if command -v qpdf >/dev/null 2>&1; then
    qpdf "$PDF_FILE" --pages . "$COLOR_LIST" -- esercitazioniColori.pdf >"$GS_COL_LOG" 2>&1 &
  else
    gs -q -dBATCH -dNOPAUSE -sDEVICE=pdfwrite -dPDFSETTINGS=/prepress \
      -dAutoRotatePages=/None -dPreserveAnnots=false -dNOOUTLINES \
      -sPageList="$COLOR_LIST" -sOutputFile=esercitazioniColori.pdf "$PDF_FILE" >"$GS_COL_LOG" 2>&1 &
  fi
  PID_COL=$!
fi

if [ "$BN_LIST" != "-" ]; then
  # Forza DeviceGray su esercitazioniBiancoNero.pdf: garantisce 0 inchiostro CMY in copisteria
  gs -q -dBATCH -dNOPAUSE -sDEVICE=pdfwrite -dPDFSETTINGS=/prepress \
    -sColorConversionStrategy=Gray -dProcessColorModel=/DeviceGray \
    -dAutoRotatePages=/None -dPreserveAnnots=false -dNOOUTLINES \
    -sPageList="$BN_LIST" -sOutputFile=esercitazioniBiancoNero.pdf "$PDF_FILE" >"$GS_BN_LOG" 2>&1 &
  PID_BN=$!
fi

if [ -n "$PID_COL" ]; then
  if ! wait "$PID_COL"; then
    echo "ERRORE durante la creazione di esercitazioniColori.pdf:" >&2
    cat "$GS_COL_LOG" >&2
    exit 1
  fi
  COL_P=$(pdfinfo esercitazioniColori.pdf | awk -F: '/^Pages:/ {gsub(/ /,"",$2); print $2}')
fi

if [ -n "$PID_BN" ]; then
  if ! wait "$PID_BN"; then
    echo "ERRORE durante la creazione di esercitazioniBiancoNero.pdf:" >&2
    cat "$GS_BN_LOG" >&2
    exit 1
  fi
  BN_P=$(pdfinfo esercitazioniBiancoNero.pdf | awk -F: '/^Pages:/ {gsub(/ /,"",$2); print $2}')
fi

# --- Riepilogo ---
echo "----------------------------------------------------------------------"
echo " Pagine singole a COLORI (per stampa mista da file unico $PDF_FILE):"
echo "   ${COLOR_PAGES:-nessuna}"
if [ -n "$FALSE_POS_PAGES" ]; then
  echo " Falsi positivi RGB grigi riclassificati automaticamente in B/N:"
  echo "   $FALSE_POS_PAGES"
fi
if [ -n "$FORCE_BN_PAGES" ]; then
  echo " Pagine forzate manualmente in B/N (FORCE_BN_PAGES): $FORCE_BN_PAGES"
fi
if [ "$N_BLANKS" -gt 0 ]; then
  echo " Pagine bianche rilevate ($N_BLANKS): $BLANK_PAGES"
fi
echo ""
if [ "$COL_P" -gt 0 ]; then
  echo " esercitazioniColori.pdf     -> $COL_P pagine ($(( (COL_P + 1) / 2 )) fogli)  | intervalli: $COLOR_LIST"
else
  echo " esercitazioniColori.pdf     -> non creato (nessuna pagina a colori)"
fi
if [ "$BN_P" -gt 0 ]; then
  echo " esercitazioniBiancoNero.pdf -> $BN_P pagine ($(( (BN_P + 1) / 2 )) fogli) | intervalli: $BN_LIST"
else
  echo " esercitazioniBiancoNero.pdf -> non creato (nessuna pagina in B/N)"
fi
echo ""
echo " Stima costo stampa (escluse $N_BLANKS facciate bianche):"
echo "   File unico (mista): ${SINGLE_COL} col + ${SINGLE_BN} B/N = € ${COST_SINGLE}"
echo "   Due file separati:  ${SEP_COL} col + ${SEP_BN} B/N = € ${COST_SEP}"
echo ""
echo " Verifica totale: $((COL_P + BN_P)) / $TOTAL_PAGES pagine | Tempo: ${SECONDS}s"
echo "----------------------------------------------------------------------"

if [ $((COL_P + BN_P)) -ne "$TOTAL_PAGES" ]; then
  echo "ERRORE: il totale delle pagine estratte non corrisponde al PDF originale!" >&2
  exit 1
fi
