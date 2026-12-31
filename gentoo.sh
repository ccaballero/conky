#!/bin/bash
# Días desde la última sincronización y avisos GLSA que afectan al sistema.
# glsa-check tarda 2 o 3 segundos: corre en segundo plano y aquí se lee su
# último resultado, para no congelar el panel.
DIAS_MAX=30
HORAS_GLSA=6
MARCA=/var/db/repos/gentoo/metadata/timestamp.chk
CACHE=${XDG_CACHE_HOME:-$HOME/.cache}/conky-glsa
ROJO='${color ff5555}'

fila() { # nombre, valor, alerta
    local texto="$1\${alignr 0}$2"
    [ "$3" = 1 ] && texto="$ROJO$texto\${color}"
    echo "\${voffset 4}$texto"
}

actualizar() {
    exec 9> "$CACHE.lock"
    flock -n 9 || return
    # Solo se guarda si terminó bien; un fallo deja envejecer el anterior
    glsa-check -n -l affected > "$CACHE.tmp" 2>&1 && mv "$CACHE.tmp" "$CACHE"
}

if [ "$1" = actualizar ]; then actualizar; exit; fi

if [ -s "$MARCA" ] && fecha=$(date -d "$(cat "$MARCA")" +%s 2>/dev/null); then
    dias=$(( ($(date +%s) - fecha) / 86400 ))
    case $dias in
        0) texto=today ;;
        1) texto="1 day ago" ;;
        *) texto="$dias days ago" ;;
    esac
    fila "last sync:" "$texto" $(( dias > DIAS_MAX ))
else
    fila "last sync:" "sin lectura" 1
fi

# Se renueva cada HORAS_GLSA o tras una sincronización nueva (por ctime:
# rsync conserva la fecha de modificación del servidor)
if [ ! -e "$CACHE" ] || [ -n "$(find "$MARCA" -cnewer "$CACHE" 2>/dev/null)" ] ||
    [ -n "$(find "$CACHE" -mmin +$((HORAS_GLSA * 60)))" ]; then
    setsid "$0" actualizar > /dev/null 2>&1 < /dev/null &
fi

if [ ! -e "$CACHE" ]; then
    fila "GLSA:" "checking" 0
elif [ -n "$(find "$CACHE" -mmin +2880)" ]; then
    fila "GLSA:" "sin lectura" 1 # dos días sin poder renovarse
else
    avisos=$(grep -E '^[0-9]{6}-[0-9]+' "$CACHE")
    if [ -z "$avisos" ]; then
        fila "GLSA:" none 0
    else
        total=$(wc -l <<< "$avisos")
        fila "GLSA:" "$total affected" 1
        # Solo los tres primeros, para que SYSTEMD, debajo, no se salga
        head -3 <<< "$avisos" | while read -r id resto; do
            paquete=${resto##*( }
            fila "\${offset 10}$id" "${paquete%% *}" 1
        done
    fi
fi
exit 0
