#!/bin/bash
# Terminales abiertas del usuario: terminal, programa en primer plano y hora de inicio
# El inicio es el del proceso líder de la sesión (normalmente el shell)
# Sesiones ssh: "from usuario@ip" (entrantes, de cualquier usuario) y "to destino" (salientes)
export LC_ALL=C

{
    ps -eo pid=,sid=,tpgid=,euid=,tty=,lstart=,comm= | sed 's/^/P /'
    # sshd escribe en su título el usuario y la terminal de cada sesión
    sesiones=$(ps -ww -C sshd-session,sshd -o pid=,args= | grep -E 'sshd[a-z-]*: [^ ]+@[^ ]+$')
    if [ -n "$sesiones" ]; then
        sed 's/^/S /' <<< "$sesiones"
        # sudo solo hace falta (y solo se usa) si hay sesiones ssh entrantes
        sudo -n ss -tnpH state established 2>/dev/null | sed 's/^/R /'
    fi
} | awk -v uid="$(id -u)" '
# Conky interpreta la salida: quitar los caracteres especiales
function limpiar(s) {
    gsub(/[^A-Za-z0-9 ._:@%+\/-]/, "", s);
    return s;
}

# Segunda línea de una conexión, partida para que quepa en la columna
# Las entrantes ("from") se destacan en rojo
function detalle(prefijo, texto,    p, ini, fin) {
    if (prefijo == "from") { ini = "${color " COLOR_ALERTA "}"; fin = "${color}"; }
    texto = prefijo " " texto;
    p = index(texto, "@");
    if (length(texto) > ANCHO && p && p <= ANCHO) {
        print "${voffset 4}${goto 15}" ini substr(texto, 1, p) fin;
        texto = substr(texto, p + 1);
    }
    for (; texto != ""; texto = substr(texto, ANCHO + 1))
        print "${voffset 4}${goto 15}" ini substr(texto, 1, ANCHO) fin;
}

# Destino de un cliente ssh, leído de sus argumentos exactos
function destino(pid,    archivo, rs, arg, args, n, i, j, c, usuario, host) {
    archivo = "/proc/" pid "/cmdline";
    rs = RS; RS = "\0";
    while ((getline arg < archivo) > 0) args[++n] = arg;
    close(archivo);
    RS = rs;

    for (i = 2; i <= n && args[i] ~ /^-./; i++) {
        if (args[i] == "--") { i++; break; }
        for (j = 2; j <= length(args[i]); j++) {
            c = substr(args[i], j, 1);
            if (c == "W") return ""; # salto intermedio de ProxyJump
            if (index("BbcDEeFIiJLlmOoPpQRSw", c)) {
                # Opción con valor: pegado o en el argumento siguiente
                arg = substr(args[i], j + 1);
                if (arg == "") arg = args[++i];
                if (c == "l") usuario = arg;
                break;
            }
        }
    }
    host = args[i];
    sub(/^ssh:\/\//, "", host);
    if (usuario != "" && host != "" && host !~ /@/) host = usuario "@" host;
    return limpiar(host);
}

$1 == "P" {
    # Campos: P pid sid tpgid euid tty día_semana mes día hora año comando
    comando = $12;
    for (i = 13; i <= NF; i++) comando = comando " " $i;
    nombre[$2] = limpiar(comando);

    m = (index("JanFebMarAprMayJunJulAugSepOctNovDec", $8) + 2) / 3;
    # Lo iniciado hoy muestra solo la hora; lo anterior, también la fecha
    fecha = sprintf("%d-%d-%d", $11, m, $9);
    inicio[$2] = (fecha == hoy ? "" : $9 " " mes[m] " ") substr($10, 1, 5);

    if ($6 ~ /^pts\//) {
        if ($2 == $3) {
            lider[$6] = $2;
            activo[$6] = $4;
            propia[$6] = ($5 == uid);
        }
        if (comando == "ssh") clientes[$6] = clientes[$6] " " $2;
    }
}

$1 == "S" {
    # Campos: S pid sshd-session: usuario@terminal[,terminal]
    p = match($4, /@[^@]*$/);
    n = split(substr($4, p + 1), lista, ",");
    for (i = 1; i <= n; i++) {
        t = (lista[i] ~ /^pts\//) ? lista[i] : "ssh " $2;
        remota[t] = $2;
        usuario_ssh[t] = limpiar(substr($4, 1, p - 1));
    }
}

$1 == "R" {
    # Campos: R recv-q send-q local remoto users:((proceso,pid,fd),...)
    ip = $5;
    sub(/:[0-9]+$/, "", ip);
    gsub(/[][]|^\[?::ffff:/, "", ip);
    resto = $0;
    while (match(resto, /"sshd[^"]*",pid=([0-9]+),fd=([0-9]+)/, d)) {
        # La conexión de la sesión es la de menor fd; las demás son túneles
        if (!(d[1] in fd) || d[2] + 0 < fd[d[1]]) {
            fd[d[1]] = d[2] + 0;
            origen[d[1]] = limpiar(ip);
        }
        resto = substr(resto, RSTART + RLENGTH);
    }
}

BEGIN {
    COLOR_ALERTA = "ff5555";
    ANCHO = 30; # caracteres que caben en las líneas from/to
    split("ene feb mar abr may jun jul ago sep oct nov dic", mes, " ");
    hoy = strftime("%Y-") (strftime("%m") + 0) "-" (strftime("%d") + 0);
}

END {
    for (t in lider) if (propia[t] || t in remota) orden[substr(t, 5) + 0] = t;
    # Sesiones ssh sin terminal (scp, sftp, túneles), al final
    for (t in remota) if (t ~ /^ssh /) orden[1e9 + remota[t]] = t;

    PROCINFO["sorted_in"] = "@ind_num_asc";
    for (k in orden) {
        t = orden[k];
        filas++;
        if (t in lider) {
            programa = (activo[t] in nombre) ? nombre[activo[t]] : nombre[lider[t]];
            hora = inicio[lider[t]];
            etiqueta = t;
        } else {
            programa = "no tty";
            hora = inicio[remota[t]];
            etiqueta = "ssh";
        }
        programa = substr(programa, 1, length(hora) > 5 ? 11 : 16);
        print "${voffset 4}" etiqueta "${goto 50}" programa "${alignr 0}" hora;

        if (t in remota) {
            ip = origen[remota[t]];
            detalle("from", usuario_ssh[t] (ip != "" ? "@" ip : ""));
        }

        n = split(clientes[t], pids, " ");
        delete vistos;
        for (i = 1; i <= n; i++) {
            host = destino(pids[i]);
            if (host != "" && !(host in vistos)) {
                vistos[host];
                detalle("to", host);
            }
        }
    }
    if (!filas) print "${voffset 4}none";
}'
