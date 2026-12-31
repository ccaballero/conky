#!/usr/bin/env node
const {execFileSync}=require('child_process');

const NAME_MAX=22;
const COLOR_MUTED='ff5555';
const COLOR_PAUSED='888888';

function run(command,args){
    return execFileSync(command,args,{
        encoding:'utf-8',
        // UTF-8 para los acentos; idioma C para que las etiquetas no se traduzcan
        env:{...process.env,LC_ALL:'C.UTF-8'},
        stdio:['ignore','pipe','ignore'],
        timeout:1500
    });
}

// Se lee el texto y no el JSON de pactl, que pierde los nombres con acentos
function parsePactl(output){
    const objects=[];
    let object=null;

    for(const line of output.split('\n')){
        const header=line.match(/^(\S.*) #(\d+)$/);

        if(header){
            object={type:header[1],id:header[2],fields:{},props:{}};
            objects.push(object);

            continue;
        }

        const prop=line.match(/^\t\t(\S+) = "(.*)"$/),
            field=line.match(/^\t([A-Z][^:]*): (.*)$/);

        if(object&&prop){
            object.props[prop[1]]=prop[2].replace(/\\(.)/g,'$1');
        }else if(object&&field){
            object.fields[field[1]]=field[2];
        }
    }

    return objects;
}

function getDefault(type){
    try{
        return run('pactl',[`get-default-${type}`]).trim();
    }catch(error){
        return '';
    }
}

// Batería de un dispositivo Bluetooth, o null si no la informa
function getBattery(address){
    if(!address){
        return null;
    }

    try{
        const match=run('bluetoothctl',['info',address])
            .match(/Battery Percentage:.*\((\d+)\)/);

        return match?match[1]:null;
    }catch(error){
        return null;
    }
}

function getVolume(object){
    const volumes=(object.fields.Volume||'').match(/\d+(?=%)/g);

    return volumes?Math.max(...volumes.map(Number)):0;
}

function cut(text,max){
    const chars=[...text];

    return chars.length>max?`${chars.slice(0,max-1).join('')}…`:text;
}

// Los nombres vienen de los programas: que Conky no los interprete
function escape(text){
    return text.replace(/[\r\n]/g,' ').replace(/\$/g,'$$$$').replace(/#/g,'\\#');
}

// Caracteres que caben en el nombre; el aviso de silenciado ocupa parte de la fila
function nameMax(object){
    return NAME_MAX-(object.fields.Mute==='yes'?4:0);
}

function printRow(name,object){
    const muted=object.fields.Mute==='yes',
        paused=object.fields.Corked==='yes',
        color=muted?COLOR_MUTED:paused?COLOR_PAUSED:'',
        volume=`${muted?'[muted] ':''}${getVolume(object)}%`;

    console.log(`\${voffset 4}\${color ${color}}${name}\${alignr 0}${volume}\${color}`);

    return color;
}

function printDevice(device,streams,emptyText){
    const battery=getBattery(device.props['api.bluez5.address']),
        suffix=battery?` (bat. ${battery}%)`:'',
        name=cut(device.fields.Description||device.fields.Name,nameMax(device)-suffix.length),
        color=printRow(escape(name)+suffix,device);

    console.log(`\${voffset 4}\${color ${color}}\${execbar 5,178 echo ${Math.min(getVolume(device),100)}}\${color}`);

    if(streams.length===0){
        console.log(`\${voffset 4}   \${color ${COLOR_PAUSED}}${emptyText}\${color}`);
    }

    for(const stream of streams){
        const app=stream.props['application.name']||stream.props['media.name']||'desconocido';

        printRow(`   ${escape(cut(app,nameMax(stream)-3))}`,stream);
    }
}

// El dispositivo por defecto primero y después los demás que estén en uso
function printSection(objects,type,streamType,emptyText,missingText){
    const defaultName=getDefault(type.toLowerCase()),
        rows=objects
            .filter(object=>object.type===type)
            .map(device=>({
                device,
                isDefault:device.fields.Name===defaultName,
                streams:objects.filter(object=>
                    object.type===streamType&&object.fields[type]===device.id
                )
            }))
            .filter(row=>row.isDefault||row.streams.length>0)
            .sort((a,b)=>b.isDefault-a.isDefault);

    if(rows.length===0){
        console.log(`\${voffset 4}${missingText}`);
    }

    for(const row of rows){
        printDevice(row.device,row.streams,emptyText);
    }
}

try{
    const objects=parsePactl(run('pactl',['list']));

    printSection(objects,'Sink','Sink Input','nada sonando','sin salida de audio');
    printSection(objects,'Source','Source Output','nadie escuchando','sin micrófono');
}catch(error){
    console.log('${voffset 4}sin servidor de audio');
    console.error('audio failure:',error.message);
}
