#!/usr/bin/env node
const {execFileSync,execSync}=require('child_process');
const fs=require('fs');
const path=require('path');

const I2C_DEVICES='/sys/bus/i2c/devices';
const RUNTIME_DIR=process.env.XDG_RUNTIME_DIR||`/run/user/${process.getuid()}`;
const RAM_CACHE=path.join(RUNTIME_DIR,'conky-ram.json');
const BARS_FILE=path.join(RUNTIME_DIR,'conky-sensors'); // lo lee widgets.mayuri.4.lua
const RAM_CACHE_MS=10000; // limita las llamadas a sudo a una lectura cada 10 s

// Función auxiliar para extraer todas las temperaturas de una línea
function parseTemps(line){
    if(!line){
        return null;
    }

    const matches=line.match(/\+?\d+\.\d+°C/g);

    if(
        !matches||
        matches.length===0
    ){
        return null;
    }

    return {
        current:matches[0],
        high:matches[1]||'N/A',
        crit:matches[2]||'N/A'
    };
}

// Lee la temperatura de un spd5118 (registro 0x31, unidades de 0.25 °C)
function readRamTemp(bus,address){
    const raw=parseInt(
        execFileSync('sudo',['-n','i2cget','-y',bus,address,'0x31','w'],{
            encoding:'utf-8',
            stdio:['ignore','pipe','ignore'],
            timeout:2000
        }),
        16
    );

    if(Number.isNaN(raw)){
        return null;
    }

    let value=(raw>>2)&0x7ff;

    if(value&0x400){
        value-=0x800;
    }

    return value*0.25;
}

// Desde el kernel 7.4 el driver spd5118 no se asocia si la BIOS bloquea las
// escrituras al SPD, así que se leen directamente los módulos sin driver.
function getRamTemps(){
    try{
        const cache=JSON.parse(fs.readFileSync(RAM_CACHE,'utf-8')),
            age=Date.now()-cache.time;

        if(age>=0&&age<RAM_CACHE_MS){
            return cache.temps;
        }
    }catch(error){
        // Sin caché válida: se lee de nuevo
    }

    const temps=[];

    try{
        for(const device of fs.readdirSync(I2C_DEVICES).sort()){
            const match=device.match(/^(\d+)-00(5[0-7])$/);

            if(
                !match||
                fs.existsSync(`${I2C_DEVICES}/${device}/driver`)||
                fs.readFileSync(`${I2C_DEVICES}/${device}/name`,'utf-8').trim()!=='spd5118'
            ){
                continue;
            }

            try{
                const temp=readRamTemp(match[1],`0x${match[2]}`);

                if(temp!==null){
                    temps.push(temp);
                }
            }catch(error){
                console.error(`ram ${device} failure:`,error.message);
            }
        }

        fs.writeFileSync(RAM_CACHE,JSON.stringify({time:Date.now(),temps}));
    }catch(error){
        console.error('ram failure:',error.message);
    }

    return temps;
}

const COLOR_ALERT='ff5555';

// Temperaturas desde las que una fila se destaca en rojo
const RAM_ALERT=70; // punto medio entre su high (55) y su crit (85)
const CPU_ALERT=100;
const NVME_ALERT=85;

const bars=[];

// Imprime una fila (nombre y valor actual) y guarda los datos de su barra
function printRow(name,current,high,crit,limit){
    const alert=parseFloat(current)>=limit;

    console.log(`\${voffset 4}${name}:`);
    console.log(`\${alignr 162}\${voffset -14}${alert?`\${color ${COLOR_ALERT}}${current}\${color}`:current}`);
    bars.push([current,high,crit,alert?1:0].map(value=>parseFloat(value)||0).join(' '));
}

function printRam(number,current){
    printRow(`ram ${number}`,current,55,85,RAM_ALERT);
}

// Una línea por fila, en el mismo orden: actual, high y crit (0 si no tiene) y 1 si va en rojo
function writeBars(){
    const temp=`${BARS_FILE}.${process.pid}`;

    try{
        fs.writeFileSync(temp,bars.map(bar=>`${bar}\n`).join(''));
        fs.renameSync(temp,BARS_FILE);
    }catch(error){
        console.error('bars failure:',error.message);
    }
}

try{
    const output=execSync('sensors',{
        encoding:'utf-8'
        }),
        lines=output.split('\n');

    let ramCount=1,
        insideNvme=false;

    for(const temp of getRamTemps()){
        printRam(ramCount++,`${temp<0?'':'+'}${temp.toFixed(1)}°C`);
    }

    for(let i=0;i<lines.length;i++){
        const line=lines[i],
            trimmedLine=line.trim();

        // Detectar bloque NVMe
        if(line.startsWith('nvme-pci-0100')){
            insideNvme=true;

            continue;
        }

        // Apagar bloque NVMe al entrar a otro componente principal
        if(
            insideNvme&&
            (
                line.startsWith('acpitz-')||
                line.startsWith('spd5118-')||
                line.startsWith('coretemp-')||
                line.startsWith('iwlwifi_1-')
            )
        ){
            insideNvme=false;
        }

        // 1. Memoria RAM (spd5118)
        if(line.startsWith('spd5118-i2c-6-')){
            const nextLine=lines[i+2],
                temps=parseTemps(nextLine);

            if(temps){
                printRam(ramCount++,temps.current);
            }
        }

        // 2. Procesamiento de NVMe (Por banderas de estado)
        if(insideNvme){
            if(trimmedLine.startsWith('Composite:')){
                const temps=parseTemps(line);

                if(temps){
                    printRow('nvme 0',temps.current,89.8,94.8,NVME_ALERT);
                }
            }

            if(trimmedLine.startsWith('Sensor 1:')){
                const temps=parseTemps(line);

                if(temps){
                    printRow('nvme 1',temps.current);
                }
            }

            if(trimmedLine.startsWith('Sensor 2:')){
                const temps=parseTemps(line);

                if(temps){
                    printRow('nvme 2',temps.current);
                }
            }
        }

        // 3. Placa Base ACPI (No tiene límites en tu salida)
        if(
            line.trim().startsWith('temp1:')&&
            lines[i - 2]?.startsWith('acpitz-acpi-0')
        ){
            const temps=parseTemps(line);

            if(temps){
                printRow('acpi',temps.current);
            }
        }

        // 4. Tarjeta Wi-Fi (No tiene límites en tu salida)
        if(
            line.trim().startsWith('temp1:')&&
            lines[i-2]?.startsWith('iwlwifi_1-virtual-0')
        ){
            const temps=parseTemps(line);

            if(temps){
                printRow('wi-fi',temps.current);
            }
        }

        // 5. CPU Package
        if(line.trim().startsWith('Package id 0:')){
            const temps=parseTemps(line);

            if(temps){
                printRow('cpu',temps.current,temps.high,temps.crit,CPU_ALERT);
            }
        }

        // 6. CPU Núcleos (Cores)
        if(line.trim().startsWith('Core ')){
            const matchCore=line.match(/Core\s+(\d+):/),
                temps=parseTemps(line);

            if(
                matchCore&&
                temps
            ){
                const coreNum=matchCore[1].padStart(2, '0');

                printRow(`core ${coreNum}`,temps.current,temps.high,temps.crit,CPU_ALERT);
            }
        }
    }
}catch(error){
    console.error('sensors failure:', error.message);
}

writeBars();

