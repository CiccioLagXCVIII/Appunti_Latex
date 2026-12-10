#!/usr/bin/env bash
# AA Copia in Scrivania i PDF compilati di "4) Full Industrial" e "5) Laboratorio"
# AA Va messo nella radice di 02_Appunti_Latex (accanto a moveAndMerge.sh)

set -uo pipefail

# BB Percorsi di base
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROBOTICS_DIR="$SCRIPT_DIR/IndustrialRobotics"

# CC Scrivania: xdg-user-dir gestisce la localizzazione (Scrivania/Desktop)
# CC Se non configurato restituisce $HOME, quindi in quel caso uso il fallback
DESKTOP_DIR=""
if command -v xdg-user-dir >/dev/null 2>&1; then
    DESKTOP_DIR="$(xdg-user-dir DESKTOP)"
fi
if [[ -z "$DESKTOP_DIR" || "$DESKTOP_DIR" == "$HOME" ]]; then
    DESKTOP_DIR="$HOME/Scrivania"
fi

# BB Controlli preliminari
if [[ ! -d "$ROBOTICS_DIR" ]]; then
    echo "[ERRORE] Cartella non trovata: $ROBOTICS_DIR" >&2
    exit 1
fi
if [[ ! -d "$DESKTOP_DIR" ]]; then
    echo "[ERRORE] Scrivania non trovata: $DESKTOP_DIR" >&2
    exit 1
fi

# BB Documenti da cercare (nome senza estensione)
TARGETS=("4) Full Industrial" "5) Laboratorio")

copiati=0

for name in "${TARGETS[@]}"; do
    # CC Cerca ricorsivamente il PDF: se ce ne sono più copie prende la più recente
    pdf="$(find "$ROBOTICS_DIR" -type f -name "$name.pdf" -printf '%T@\t%p\n' 2>/dev/null \
        | sort -n | tail -n 1 | cut -f2-)"

    if [[ -z "$pdf" ]]; then
        echo "[--] Non compilato: $name.pdf"
        continue
    fi

    # CC Avvisa se il .tex è stato modificato dopo l'ultima compilazione
    tex="$(find "$ROBOTICS_DIR" -type f -name "$name.tex" 2>/dev/null | head -n 1)"
    if [[ -n "$tex" && "$tex" -nt "$pdf" ]]; then
        echo "[!!] Attenzione: $name.pdf è più vecchio del .tex (PDF non aggiornato)"
    fi

    # CC Copia preservando la data di modifica, sovrascrivendo l'eventuale vecchia copia
    if cp -p -- "$pdf" "$DESKTOP_DIR/"; then
        echo "[OK] Copiato: $name.pdf -> $DESKTOP_DIR"
        copiati=$((copiati + 1))
    else
        echo "[ERRORE] Copia fallita: $pdf" >&2
    fi
done

# BB Esito finale
if (( copiati == 0 )); then
    echo "Nessun PDF trovato in $ROBOTICS_DIR."
    exit 1
fi

echo "Fatto: $copiati/${#TARGETS[@]} PDF copiati."
