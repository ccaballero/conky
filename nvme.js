#!/usr/bin/env node
// Salud del NVMe según SMART. La temperatura ya sale en SENSORS.
const {spawnSync}=require('child_process');

const DISCO='/dev/nvme0';
const VIDA_MAX=80;    // % de vida gastada
const RESERVA_MIN=20; // % de bloques de reserva
const ROJO='${color ff5555}';

function fila(nombre,valor,alerta){
    const texto=`${nombre}\${alignr 18}${valor}`;

    console.log('${voffset 4}'+(alerta?`${ROJO}${texto}\${color}`:texto));
}

// smartctl sale con código distinto de 0 si el disco falla, pero igual da datos
function leer(){
    try{
        const {stdout}=spawnSync('sudo',['-n','smartctl','-j','-H','-A',DISCO],{
            encoding:'utf-8',
            timeout:5000
        });
        const datos=JSON.parse(stdout),
            smart=datos.nvme_smart_health_information_log;

        return smart&&datos.smart_status?{pasa:datos.smart_status.passed,smart}:null;
    }catch{
        return null;
    }
}

const datos=leer();

if(!datos){
    fila('health:','sin lectura',true);
}else{
    const {pasa,smart}=datos,
        sano=pasa&&!smart.critical_warning,
        escritos=smart.data_units_written*512000/1e12;

    fila('health:',sano?'ok':'FAILED',!sano);
    fila('life used:',`${smart.percentage_used}%`,smart.percentage_used>=VIDA_MAX);
    fila('spare blocks:',`${smart.available_spare}%`,smart.available_spare<RESERVA_MIN);
    fila('media errors:',smart.media_errors||'none',smart.media_errors>0);
    fila('written:',`${escritos.toFixed(1).replace('.',',')}TB`);
}
