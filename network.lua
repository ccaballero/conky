-- Bloque NETWORK: muestra solo las interfaces conectadas, incluidas las virtuales.
--
-- Las primeras MAX_GRAFICOS llevan gráficos de bajada y subida; las demás
-- ocupan una línea cada una para que el bloque no se salga de la pantalla.

local network = {}

local MAX_GRAFICOS = 3
local MAX_LINEAS = 8
local SEGUNDOS_IPS = 2 -- el panel se dibuja cada segundo por el reloj
local ESPERA_DOCKER = 10 -- segundos hasta reintentar; se duplica en cada fallo
local ESPERA_DOCKER_MAX = 600
local MAX_NOMBRE = 17 -- letras que caben junto a la IP
local ROJO = "${color ff5555}"

local puestos = {}   -- puesto -> interfaz que muestra ahora
local ultimo = {}    -- puesto -> última interfaz que lo usó
local extras = {}    -- interfaces conectadas que no caben con gráficos
local bytes = {}     -- interfaz -> { down, up } acumulados
local velocidad = {} -- interfaz -> { down, up } en bytes por segundo
local ips = {}
local instante = nil
local ips_leidas = nil  -- momento de la última lectura de ips
local redes = {}        -- identificador de red de Docker -> nombre
local proxima_consulta = 0
local espera = ESPERA_DOCKER

local function leer(ruta)
    local archivo = io.open(ruta, "r")
    if not archivo then return nil end
    local linea = archivo:read("*l")
    archivo:close()
    return linea
end

local function es_fisica(interfaz)
    return leer("/sys/class/net/" .. interfaz .. "/device/uevent") ~= nil
end

local function es_visible(interfaz)
    local base = "/sys/class/net/" .. interfaz
    if interfaz == "lo" or leer(base .. "/carrier") ~= "1" then return false end
    -- Las veth de cada contenedor van dentro de un puente (docker0, br-...),
    -- que ya se muestra y suma su tráfico
    return es_fisica(interfaz) or leer(base .. "/master/ifindex") == nil
end

local function leer_ips()
    ips = {}
    local salida = io.popen("ip -o -4 addr show 2>/dev/null")
    if not salida then return end
    for linea in salida:lines() do
        local interfaz, ip = linea:match("^%d+:%s+(%S+)%s+inet%s+([%d.]+)")
        if interfaz and not ips[interfaz] then ips[interfaz] = ip end
    end
    salida:close()
end

-- Docker llama a sus puentes br-<identificador de la red>
local function id_docker(interfaz)
    return interfaz:match("^br%-(%x+)$")
end

-- Averigua el nombre de las redes nuevas. Docker se consulta en segundo plano
-- y solo si falta algún nombre, para no detener el reloj ni cargar el sistema.
local function leer_redes(conectadas, ahora)
    local carpeta = os.getenv("XDG_RUNTIME_DIR")
    if not carpeta then return end
    local ruta = carpeta .. "/conky-redes-docker"

    local falta = false
    for _, interfaz in ipairs(conectadas) do
        local id = id_docker(interfaz)
        if id and not redes[id] then falta = true end
    end
    if not falta then
        proxima_consulta, espera = 0, ESPERA_DOCKER
        return
    end

    local archivo = io.open(ruta, "r")
    if archivo then
        for linea in archivo:lines() do
            local id, nombre = linea:match("^(%x+) ([%w_.-]+)$")
            if id then redes[id] = nombre end
        end
        archivo:close()
        os.remove(ruta)
    elseif ahora >= proxima_consulta then
        os.execute(string.format("(timeout 5 docker network ls --format '{{.ID}} {{.Name}}'"
            .. " > '%s.tmp' && mv '%s.tmp' '%s') > /dev/null 2>&1 &", ruta, ruta, ruta))
        proxima_consulta = ahora + espera
        espera = math.min(espera * 2, ESPERA_DOCKER_MAX)
    end
end

local function nombre_visible(interfaz)
    local id = id_docker(interfaz)
    local nombre = id and redes[id]
    if not nombre then return interfaz end
    if #nombre > MAX_NOMBRE then return nombre:sub(1, MAX_NOMBRE - 1) .. "…" end
    return nombre
end

local function repartir(conectadas)
    local con_grafico = {}
    extras = {}
    for i, interfaz in ipairs(conectadas) do
        if i <= MAX_GRAFICOS then
            con_grafico[interfaz] = true
        else
            table.insert(extras, interfaz)
        end
    end

    -- Cada interfaz conserva su puesto para no mezclar los gráficos
    for p = 1, MAX_GRAFICOS do
        if con_grafico[puestos[p]] then
            con_grafico[puestos[p]] = nil
        else
            puestos[p] = nil
        end
    end

    local function ocupar(sirve)
        for _, interfaz in ipairs(conectadas) do
            for p = 1, MAX_GRAFICOS do
                if con_grafico[interfaz] and not puestos[p] and sirve(p, interfaz) then
                    puestos[p] = interfaz
                    ultimo[p] = interfaz
                    con_grafico[interfaz] = nil
                end
            end
        end
    end
    ocupar(function(p, interfaz) return ultimo[p] == interfaz end)
    ocupar(function(p) return ultimo[p] == nil end)
    ocupar(function() return true end)
end

local function actualizar()
    local ahora = tonumber((leer("/proc/uptime") or ""):match("^[%d.]+")) or 0
    local lapso = instante and ahora - instante or 0
    local nuevos, conectadas, fisica = {}, {}, {}
    velocidad = {}

    for linea in io.lines("/proc/net/dev") do
        local interfaz, datos = linea:match("^%s*(%S+):%s*(.*)$")
        if interfaz and es_visible(interfaz) then
            local campos = {}
            for n in datos:gmatch("%d+") do table.insert(campos, tonumber(n)) end
            local actual = { campos[1], campos[9] }
            local previo = bytes[interfaz]
            nuevos[interfaz] = actual
            velocidad[interfaz] = { 0, 0 }
            if previo and lapso > 0 then
                for i = 1, 2 do
                    velocidad[interfaz][i] = math.max(0, (actual[i] - previo[i]) / lapso)
                end
            end
            fisica[interfaz] = es_fisica(interfaz)
            table.insert(conectadas, interfaz)
        end
    end

    -- Primero las físicas; dentro de cada grupo, por nombre
    table.sort(conectadas, function(a, b)
        if fisica[a] ~= fisica[b] then return fisica[a] end
        return a < b
    end)

    bytes = nuevos
    instante = ahora
    if not ips_leidas or ahora - ips_leidas >= SEGUNDOS_IPS - 0.1 then
        leer_ips()
        ips_leidas = ahora
    end
    leer_redes(conectadas, ahora)
    repartir(conectadas)
end

local function legible(valor)
    local unidades = { "B", "KiB", "MiB", "GiB" }
    local i = 1
    while valor >= 1000 and i < #unidades do
        valor = valor / 1024
        i = i + 1
    end
    if i == 1 or valor >= 100 then return string.format("%.0f%s", valor, unidades[i]) end
    return string.format(valor >= 10 and "%.1f%s" or "%.2f%s", valor, unidades[i])
end

local function cabecera(interfaz)
    -- En rojo, una interfaz física conectada pero sin IP
    local alerta = not ips[interfaz] and es_fisica(interfaz)
    return (alerta and ROJO or "") .. nombre_visible(interfaz) .. ":\n${alignr 0}${voffset -14}"
        .. (ips[interfaz] or "No Address") .. (alerta and "${color}" or "")
end

-- Hay ruta por defecto (IPv4) si el destino es 0 y no es una ruta de rechazo
local function hay_salida()
    for linea in io.lines("/proc/net/route") do
        local destino, flags, mascara =
            linea:match("^%S+%s+(%x+)%s+%x+%s+(%x+)%s+%S+%s+%S+%s+%S+%s+(%x+)")
        if destino == "00000000" and mascara == "00000000"
            and math.floor(tonumber(flags, 16) / 0x200) % 2 == 0 then
            return true
        end
    end
    return false
end

function conky_net_gw()
    local valor = "gw:\n${alignr 0}${voffset -14}"
    if hay_salida() then return valor .. "${gw_ip}" end
    return ROJO .. valor .. "No Gateway${color}"
end

-- Se llama una vez por ciclo, antes que las demás
function conky_net_actualizar()
    actualizar()
    return ""
end

function conky_net_ocupado(p)
    return puestos[tonumber(p)] and "1" or "0"
end

function conky_net_cabecera(p)
    p = tonumber(p)
    local primero = true
    for i = 1, p - 1 do
        if puestos[i] then primero = false end
    end
    return (primero and "${voffset 4}" or "${voffset -2}") .. cabecera(puestos[p])
end

function conky_net_velocidad(p, sentido)
    local v = velocidad[puestos[tonumber(p)]]
    return legible(v and v[tonumber(sentido)] or 0)
end

function conky_net_extras()
    local lineas = {}
    local mostrar = #extras <= MAX_LINEAS and #extras or MAX_LINEAS - 1
    for i = 1, mostrar do
        table.insert(lineas, (i == 1 and "${voffset -2}" or "${voffset 4}") .. cabecera(extras[i]))
    end
    if mostrar < #extras then
        table.insert(lineas, "${voffset 4}${alignr 0}+" .. (#extras - mostrar) .. " más")
    end
    return table.concat(lineas, "\n")
end

-- lua_graph no admite argumentos: hace falta una función por gráfico
for p = 1, MAX_GRAFICOS do
    for sentido, nombre in ipairs({ "down", "up" }) do
        _G["conky_net_" .. nombre .. p] = function()
            local v = velocidad[puestos[p]]
            return v and v[sentido] or 0
        end
    end
end

-- Texto de conky para los puestos con gráficos y la lista de las demás
-- (el 0 final de lua_graph activa la escala automática)
function network.texto()
    local partes = {}
    for p = 1, MAX_GRAFICOS do
        table.insert(partes, (([[
${if_match ${lua net_ocupado @} == 1}${lua_parse net_cabecera @}
${alignr 0}${voffset 4}down: ${lua net_velocidad @ 1}
${alignr 0}${lua_graph net_down@ 36,180 0}
${alignr 0}${voffset -2}up: ${lua net_velocidad @ 2}
${alignr 0}${lua_graph net_up@ 36,180 0}
${endif}]]):gsub("@", tostring(p))))
    end
    return table.concat(partes) .. "${lua_parse net_extras}\n"
end

return network
