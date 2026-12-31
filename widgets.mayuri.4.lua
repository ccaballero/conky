require 'cairo'
require 'imlib2'

package.path = package.path .. ";/home/jacobian/.conky/?.lua"

local commons = require("commons")

local runtime_dir = os.getenv('XDG_RUNTIME_DIR')
    or '/run/user/' .. io.popen('id -u'):read('*l')

local ALERT_COLOR = 0xff5555

-- Barras de la tabla SENSORS: el final es el crit y la marca es el high.
-- Los datos los escribe sensors.js, una línea por fila de la tabla.
local function sensor_bars(x, y, w, h, row_height, color)
    local file = io.open(runtime_dir .. '/conky-sensors')

    if not file then return end

    for line in file:lines() do
        local current, high, crit, alert = line:match('(%S+) (%S+) (%S+) (%S+)')
        current, high, crit = tonumber(current), tonumber(high), tonumber(crit)

        if crit and crit > 0 then
            local fill = w * math.max(0, math.min(current / crit, 1))
            local mark = w * math.min(high / crit, 1)

            local color = alert == '1' and ALERT_COLOR or color

            commons.round_rect(x, y, w, h, 0, color, 0.2)
            commons.round_rect(x, y, fill, h, 0, color, 1.0)
            commons.round_rect(x + mark - 2, y - 3, 2, h + 6, 0, color, 1.0)
        end

        y = y + row_height
    end

    file:close()
end

function conky_widgets()
    local cs = commons.surface()

    if not cs then return end

    cr = cairo_create(cs)

    local r = 128
    local color = 0xffffff

    commons.round_rect(  5, 141, 252, 2, 0, color, 1.0)
    commons.round_rect(  5, 625, 252, 2, 0, color, 1.0)
    commons.round_rect(  5, 733, 252, 2, 0, color, 1.0)
    commons.round_rect(  5, 917, 252, 2, 0, color, 1.0)

    sensor_bars(130, 150, 126, 5, 18, color)

    cairo_destroy(cr)
    cairo_surface_destroy(cs)
end

