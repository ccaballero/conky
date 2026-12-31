#!/bin/bash
# En rojo: puertos sin dueño conocido y puertos abiertos a la red por programas
# que no están en CONOCIDOS. Los UDP temporales (juegos, etc.) no se destacan.
# "programa" vale para todos sus puertos; "programa:PROTO/puerto", solo para ese.
# En gris: puertos locales, que solo escuchan en este equipo (127.0.0.0/8 o ::1).
# En blanco: los que escuchan hacia la red, aunque un cortafuegos podría bloquearlos.
CONOCIDOS="sshd systemd-resolve NetworkManager steam steamwebhelper chrome:UDP/5353"

# Fuerza sudo en segundo plano sin TTY y limpia el nombre del proceso
sudo -n ss -tulpn | awk -v conocidos="$CONOCIDOS" '
BEGIN {
    n = split(conocidos, lista, " ");
    for (i = 1; i <= n; i++) conocido[lista[i]] = 1;
}

# Cada fila lleva delante la clave de orden, que se quita al final
function fila(etiqueta, proc, alerta, local,    texto, color) {
    texto = etiqueta "${alignr 0}" proc;
    color = alerta ? "ff5555" : (local ? "888888" : "");
    print texto "\t${voffset 4}" (color ? "${color " color "}" texto "${color}" : texto);
}

NR>1 {
    proto = toupper($1);
    
    # Aislar número de puerto
    split($5, a, ":");
    puerto = a[length(a)];
    
    # Extraer el proceso de la columna 6 u 7 según tu distribución
    columna_proc = ($6 ~ /users:/) ? $6 : $7;
    proc = "Desconocido";
    
    if (match(columna_proc, /"([^"]+)"/, m)) {
        proc = m[1];
    }
    
    # Clave única para evitar duplicados reales; el puerto cuenta como abierto
    # a la red si lo está en alguna de sus direcciones
    clave = proto SUBSEP proc SUBSEP puerto;
    vistos[clave] = 1;
    if ($5 !~ /^(127\.|\[::1\]|\[::ffff:127\.)/) abierto[clave] = 1;
}
END {
    for (clave in vistos) {
        split(clave, c, SUBSEP);
        proto = c[1]; proc = c[2]; puerto = c[3];
        local = !(clave in abierto);
        temporal = (puerto + 0 >= 32768);
        alerta = (proc == "Desconocido") ||
            (!local && !(proc in conocido) &&
            !((proc ":" proto "/" puerto) in conocido) && !(temporal && proto == "UDP"));

        # Los puertos temporales (asignados al azar) se agrupan por programa,
        # sin mezclar los locales con los de la red;
        # los que no tienen dueño conocido se muestran siempre uno por uno
        if (temporal && proc != "Desconocido") {
            grupo = proto SUBSEP proc SUBSEP local;
            cantidad[grupo]++;
            ultimo[grupo] = puerto;
            if (alerta) alertas[grupo] = 1;
        } else {
            fila(proto "/" puerto, proc, alerta, local);
        }
    }

    for (grupo in cantidad) {
        split(grupo, g, SUBSEP);
        etiqueta = (cantidad[grupo] > 1) ? " x" cantidad[grupo] : "/" ultimo[grupo];
        fila(g[1] etiqueta, g[2], grupo in alertas, g[3] + 0);
    }
}' | sort -V | cut -f2-
