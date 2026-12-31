#!/usr/bin/env node
const {execSync,execFileSync}=require('child_process');

// 1. LISTA DE OMISIÓN: Nombres de servicios que deseas ocultar (sin .service)
const SERVICIOS_A_OMITIR=new Set([
    // --- Alias y Subservicios Duplicados de D-Bus ---
    'dbus-org.freedesktop.hostname1',
    'dbus-org.freedesktop.locale1',
    'dbus-org.freedesktop.login1',
    'dbus-org.freedesktop.machine1',
    'dbus-org.freedesktop.network1',
    'dbus-org.freedesktop.nm-dispatcher',
    'dbus-org.freedesktop.portable1',
    'dbus-org.freedesktop.resolve1',
    'dbus-org.freedesktop.timedate1',
    'dbus-org.freedesktop.timesync1',

    // --- Puntos de Interrupción y Dracut (Arranque) ---
    'breakpoint-pre-basic',
    'breakpoint-pre-mount',
    'breakpoint-pre-switch-root',
    'breakpoint-pre-udev',
    'dracut-cmdline',
    'dracut-initqueue',
    'dracut-mount',
    'dracut-pre-mount',
    'dracut-pre-pivot',
    'dracut-pre-trigger',
    'dracut-pre-udev',
    'dracut-shutdown',
    'dracut-shutdown-onfailure',
    'initrd-cleanup',
    'initrd-parse-etc',
    'initrd-switch-root',
    'initrd-udevadm-cleanup-db',

    // --- Tareas Atómicas Internas de Systemd ---
    'systemd-ask-password-console',
    'systemd-ask-password-wall',
    'systemd-battery-check',
    'systemd-binfmt',
    'systemd-boot-check-no-failures',
    'systemd-confext',
    'systemd-confext-initrd',
    'systemd-confext-sysroot',
    'systemd-coredump-register',
    'systemd-coredumpd',
    'systemd-exit',
    'systemd-factory-reset-complete',
    'systemd-factory-reset-reboot',
    'systemd-factory-reset-request',
    'systemd-firstboot',
    'systemd-fsck-root',
    'systemd-growfs-root',
    'systemd-halt',
    'systemd-hibernate',
    'systemd-hibernate-clear',
    'systemd-hibernate-resume',
    'systemd-hostnamed',
    'systemd-hwdb-update',
    'systemd-hybrid-sleep',
    'systemd-journal-catalog-update',
    'systemd-journal-flush',
    'systemd-journald',
    'systemd-kexec',
    'systemd-localed',
    'systemd-logind',
    'systemd-machine-id-commit',
    'systemd-machined',
    'systemd-modules-load',
    'systemd-mountfsd',
    'systemd-network-generator',
    'systemd-networkd',
    'systemd-networkd-persistent-storage',
    'systemd-networkd-wait-online',
    'systemd-nsresourced',
    'systemd-oomd',
    'systemd-portabled',
    'systemd-poweroff',
    'systemd-pstore',
    'systemd-quotacheck-root',
    'systemd-random-seed',
    'systemd-reboot',
    'systemd-remount-fs',
    'systemd-repart',
    'systemd-resolved',
    'systemd-rfkill',
    'systemd-soft-reboot',
    'systemd-storagetm',
    'systemd-suspend',
    'systemd-suspend-then-hibernate',
    'systemd-sysctl',
    'systemd-sysext',
    'systemd-sysext-initrd',
    'systemd-sysext-sysroot',
    'systemd-sysinstall',
    'systemd-sysusers',
    'systemd-time-wait-sync',
    'systemd-timedated',
    'systemd-timesyncd',
    'systemd-tmpfiles-clean',
    'systemd-tmpfiles-setup',
    'systemd-tmpfiles-setup-dev',
    'systemd-tmpfiles-setup-dev-early',
    'systemd-udev-load-credentials',
    'systemd-udev-settle',
    'systemd-udev-trigger',
    'systemd-udevd',
    'systemd-update-done',
    'systemd-update-utmp',
    'systemd-user-sessions',
    'systemd-userdb-load-credentials',
    'systemd-userdbd',
    'systemd-vconsole-setup',
    'systemd-volatile-root',

    // --- Mantenimiento de Hardware y Sistemas de Archivos ---
    'e2scrub_all',
    'e2scrub_reap',
    'fstrim',
    'kmod-static-nodes',
    'ldconfig',
    'man-db',
    'quotaon-root',
    'system-update-cleanup',
    'xfs_healer_start',
    'xfs_scrub_all',
    'xfs_scrub_all_fail',

    // --- Redundancias de Configuración e Init ---
    'NetworkManager-config-initrd',
    'NetworkManager-dispatcher',
    'NetworkManager-initrd',
    'NetworkManager-wait-online',
    'NetworkManager-wait-online-initrd',
    'nm-cloud-setup',
    'nm-priv-helper',
    'ostree-boot-complete',
    'ostree-finalize-staged',
    'ostree-finalize-staged-hold',
    'ostree-prepare-root',
    'ostree-remount',

    // --- Tareas de Cierre y Entorno de Consola TTY ---
    'canberra-system-bootup',
    'canberra-system-shutdown',
    'canberra-system-shutdown-reboot',
    'console-getty',
    'emergency',
    'pam_namespace',
    'rescue',
    'alsa-restore',
    'alsa-state',

    'flatpak-system-helper',
    'flatpak-update',

    'ip6tables-restore',
    'ip6tables-store',
    'iptables-restore',
    'iptables-store',

    // --- Alias de servicios que ya aparecen con su nombre real ---
    'display-manager',
    'nmbd',
    'smbd',
    'winbindd',

    // --- Piezas del sistema y del escritorio ---
    'accounts-daemon',
    'bolt',
    'colord',
    'dbus',
    'hwloc-dump-hwdata',
    'lm_sensors',
    'polkit',
    'speech-dispatcherd',
    'switcheroo-control',
    'tuned-ppd',
    'udisks2',
    'upower'
]);

// Instancias rutinarias de plantillas (la parte anterior a '@')
const PLANTILLAS_A_OMITIR=new Set([
    'alsa-card-wait',
    'autovt',
    'getty',
    'modprobe',
    'polkit-agent-helper',
    'systemd-backlight',
    'systemd-fsck',
    'systemd-growfs',
    'systemd-pcrlogin',
    'user',
    'user-runtime-dir'
]);

// Un servicio omitido reaparece si su archivo está fuera de este directorio
const DIRECTORIO_DEL_SISTEMA='/usr/lib/systemd/system/';

// Excepciones: unidades que NetworkManager genera en cada arranque
const RUTAS_GENERADAS=new Set([
    '/run/systemd/generator/NetworkManager-config-initrd.service',
    '/run/systemd/generator/NetworkManager-initrd.service',
    '/run/systemd/generator/NetworkManager-wait-online-initrd.service'
]);

// 2. Configuración de textos/estados para Conky
const PERSISTENCIA_ON='o';
const PERSISTENCIA_OFF='x';
const INICIADO_ON='o';   // El servicio está corriendo [1]
const INICIADO_OFF=' '; // El servicio está detenido [1]
const INICIADO_FALLO='!'; // El servicio falló
const COLOR_ALERTA='ff5555';

// Servicios que se destacan mientras corren, aunque no fallen:
// debug-shell abre una consola de root sin contraseña
const PELIGROSOS_SI_CORREN=new Set(['debug-shell']);

try {
    // Comando 1: Leer archivos de unidad del disco (Habilitado/Deshabilitado)
    const rawFiles=execSync(
        'systemctl list-unit-files --type=service --no-legend',
        {
            encoding:'utf8'
        }
    );

    // Comando 2: Leer el estado en tiempo real de las unidades cargadas
    const rawUnits=execSync(
        'systemctl list-units --type=service --all --plain --no-legend',
        {
            encoding:'utf8'
        }
    );

    const nombreDe=(unidad)=>unidad.replace(/\.service$/,'');
    const serviciosCorriendo=new Set();
    const serviciosFallidos=new Set();

    // Nombre -> estado de habilitación (enabled, disabled, static, etc.)
    const servicios=new Map();

    for(const linea of rawFiles.trim().split('\n')){
        const partes=linea.trim().split(/\s+/);

        // Las plantillas sin instancia (nombre@) no se pueden ejecutar
        if(partes.length<2||partes[0].endsWith('@.service')){
            continue;
        }

        servicios.set(nombreDe(partes[0]),partes[1]);
    }

    for(const linea of rawUnits.trim().split('\n')){
        const [unidad,,activo,sub]=linea.trim().split(/\s+/);

        if(!unidad){
            continue;
        }

        const servicio=nombreDe(unidad);

        if(sub==='running'){
            serviciosCorriendo.add(servicio);
        }

        if(activo==='failed'){
            serviciosFallidos.add(servicio);
        }

        // Instancias '@' y otras unidades activas que no tienen archivo propio
        if(!servicios.has(servicio)&&activo!=='inactive'){
            servicios.set(servicio,'');
        }
    }

    // Comando 3: Leer de qué archivo sale cada servicio
    const rutas=new Map();
    const rawShow=execFileSync(
        'systemctl',
        [
            'show',
            '-p',
            'Names,FragmentPath,UnitFileState',
            '--',
            ...[...servicios.keys()].map((nombre)=>`${nombre}.service`)
        ],
        {
            encoding:'utf8'
        }
    );

    for(const bloque of rawShow.trim().split(/\n\n+/)){
        const datos=Object.fromEntries(
            bloque.split('\n').map((linea)=>{
                const i=linea.indexOf('=');
                return [linea.slice(0,i),linea.slice(i+1)];
            })
        );

        // Names incluye los alias
        for(const unidad of (datos.Names||'').split(' ')){
            // systemctl entrecomilla y escapa los nombres que llevan '\'
            const servicio=nombreDe(
                unidad.replace(/^"|"$/g,'').replace(/\\\\/g,'\\')
            );
            rutas.set(servicio,datos.FragmentPath);

            if(servicios.get(servicio)===''){
                servicios.set(servicio,datos.UnitFileState);
            }
        }
    }

    const serviciosFormateados=[];

    for(const [servicio,tipoEstado] of servicios){
        const omitido=servicio.includes('@')?
            PLANTILLAS_A_OMITIR.has(servicio.split('@')[0]):
            SERVICIOS_A_OMITIR.has(servicio);

        const ruta=rutas.get(servicio)||'';
        const rutaConocida=
            ruta.startsWith(DIRECTORIO_DEL_SISTEMA)||
            RUTAS_GENERADAS.has(ruta);

        // Lo omitido se oculta solo si no falló y sale de un archivo del sistema
        if(omitido&&rutaConocida&&!serviciosFallidos.has(servicio)){
            continue;
        }

        // Determinar Columna 3: Persistencia (Arranque automático)
        const persistencia=(
            tipoEstado==='enabled'||
            tipoEstado==='generated'
        )?
            PERSISTENCIA_ON:
            PERSISTENCIA_OFF;

        // Determinar Columna 2: ¿Está iniciado/corriendo ahora mismo? [1]
        const estaIniciado=serviciosFallidos.has(servicio)?
            INICIADO_FALLO:
            serviciosCorriendo.has(servicio)?
                INICIADO_ON:
                INICIADO_OFF;

        const alerta=
            serviciosFallidos.has(servicio)||
            (PELIGROSOS_SI_CORREN.has(servicio)&&serviciosCorriendo.has(servicio));

        // Almacenar datos para ordenar alfabéticamente
        // Usamos ${goto} y ${alignr} para que las columnas no se desalinien por el largo del texto
        serviciosFormateados
        .push({
            nombre:servicio,
            salidaConky:
                `\${voffset 4}${alerta?`\${color ${COLOR_ALERTA}}`:''}${servicio}\n`+
                `\${alignr 30}\${voffset -16}${estaIniciado}${alerta?'\${color}':''}\n`+
                `\${alignr 40}\${voffset -16}${persistencia}`
        });
    }

    // Ordenar alfabéticamente (A-Z) ignorando mayúsculas/minúsculas
    serviciosFormateados
    .sort((a,b)=>{
        return a.nombre.localeCompare(b.nombre,undefined,{
            sensitivity:'base'
        });
    })
    .forEach((item)=>{
        console.log(item.salidaConky);
    });
}catch(error){
    console.error('Error al consultar systemctl:',error.message);
    process.exit(1);
}

