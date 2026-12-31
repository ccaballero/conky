#!/bin/bash
# Conexiones salientes por programa: cuántas hay y a qué puertos de destino.
# En rojo, con las IP de destino: programas que no están en CONOCIDOS o
# conexiones sin dueño conocido.
CONOCIDOS="chrome claude claude-desktop steam steamwebhelper NetworkManager systemd-resolve"

if ! conexiones=$(sudo -n ss -Htunp state established 2>/dev/null); then
    echo '${voffset 4}${color ff5555}sin lectura${color}'
    exit 0
fi

{
    # Los puertos en escucha sirven para descartar las conexiones entrantes
    ss -Htln | awk '{ n = split($4, a, ":"); print "L", a[n] }'
    [ -n "$conexiones" ] && sed 's/^/C /' <<< "$conexiones"
} | awk -v conocidos="$CONOCIDOS" '
BEGIN {
    n = split(conocidos, lista, " ");
    for (i = 1; i <= n; i++) conocido[lista[i]] = 1;
}

$1 == "L" { escucha[$2] = 1; next }

{
    n = split($5, a, ":");
    if ($2 == "tcp" && (a[n] in escucha)) next;
    if ($6 ~ /^(127\.|\[::1\]|\[::ffff:127\.)/) next;

    n = split($6, b, ":");
    puerto = b[n];
    ip = substr($6, 1, length($6) - length(puerto) - 1);
    gsub(/[\[\]]/, "", ip);

    proc = "Desconocido";
    if (match($0, /\(\("([^"]+)"/, m)) proc = m[1];

    cantidad[proc]++;

    # Hasta dos puertos y tres IP por programa; el resto se resume con +N
    if (!((proc, puerto) in visto_puerto)) {
        visto_puerto[proc, puerto] = 1;
        if (++num_puertos[proc] <= 2) puertos[proc] = puertos[proc] " " puerto;
    }
    if (!((proc, ip) in vista_ip)) {
        vista_ip[proc, ip] = 1;
        if (++num_ips[proc] <= 3) {
            # Una IPv6 larga no cabe en la columna: sigue en otra línea
            if (length(ip) > 28 && match(ip, /^([^:]*:){4}/))
                ip = substr(ip, 1, RLENGTH) "\001${voffset 4}${offset 20}" substr(ip, RLENGTH + 1);
            ips[proc] = ips[proc] "\001${voffset 4}${offset 10}" ip;
        }
    }
}

END {
    for (proc in cantidad) {
        alerta = !(proc in conocido);
        texto = proc "${alignr 72}x" cantidad[proc] "\001${alignr 0}${voffset -14}" substr(puertos[proc], 2);
        if (num_puertos[proc] > 2) texto = texto " +" (num_puertos[proc] - 2);
        if (alerta) {
            texto = texto ips[proc];
            if (num_ips[proc] > 3) texto = texto "\001${voffset 4}${offset 10}+" (num_ips[proc] - 3) " IP";
            # El color se repite en cada línea
            gsub(/\001/, "${color}\001${color ff5555}", texto);
            texto = "${color ff5555}" texto "${color}";
        }

        # Clave de orden delante (alertas primero, luego más conexiones)
        printf "%d\t%05d\t${voffset 4}%s\n", !alerta, 99999 - cantidad[proc], texto;
    }
}' | sort | cut -f3- | tr '\001' '\n'
