require 'cairo'
require 'imlib2'

package.path = package.path .. ";/home/jacobian/.conky/?.lua"

local commons = require("commons")

local ALERT_COLOR = 0xff5555

-- Rojo si el valor de la variable de conky llega al límite
local function alert_color(variable, limit, color)
    local value = tonumber(conky_parse('${' .. variable .. '}'))
    return value and value >= limit and ALERT_COLOR or color
end

function conky_widgets()
    local cs = commons.surface()

    if not cs then return end

    cr = cairo_create(cs)

    local r = 128
    local color = 0xffffff

    commons.ring('cpu', 'cpu0',  100, color, 0.2, alert_color('cpu cpu0', 95, color), 1.0, 239, 140, r-(16*7)+1, 4.5,   0, 360)
    commons.ring('cpu', 'cpu1',  100, color, 0.2, color, 1.0, 239, 212, r-(16*7)+1, 4.5,   0,  90)
    commons.ring('cpu', 'cpu2',  100, color, 0.2, color, 1.0, 239, 212, r-(16*7)+1, 4.5,  90, 180)
    commons.ring('cpu', 'cpu3',  100, color, 0.2, color, 1.0, 239, 212, r-(16*7)+1, 4.5, 180, 270)
    commons.ring('cpu', 'cpu4',  100, color, 0.2, color, 1.0, 239, 212, r-(16*7)+1, 4.5, 270, 360)
    commons.ring('cpu', 'cpu5',  100, color, 0.2, color, 1.0, 239, 284, r-(16*7)+1, 4.5,   0,  90)
    commons.ring('cpu', 'cpu6',  100, color, 0.2, color, 1.0, 239, 284, r-(16*7)+1, 4.5,  90, 180)
    commons.ring('cpu', 'cpu7',  100, color, 0.2, color, 1.0, 239, 284, r-(16*7)+1, 4.5, 180, 270)
    commons.ring('cpu', 'cpu8',  100, color, 0.2, color, 1.0, 239, 284, r-(16*7)+1, 4.5, 270, 360)
    commons.ring('cpu', 'cpu9',  100, color, 0.2, color, 1.0, 239, 356, r-(16*7)+1, 4.5,   0,  90)
    commons.ring('cpu', 'cpu10', 100, color, 0.2, color, 1.0, 239, 356, r-(16*7)+1, 4.5,  90, 180)
    commons.ring('cpu', 'cpu11', 100, color, 0.2, color, 1.0, 239, 356, r-(16*7)+1, 4.5, 180, 270)
    commons.ring('cpu', 'cpu12', 100, color, 0.2, color, 1.0, 239, 356, r-(16*7)+1, 4.5, 270, 360)
    commons.ring('cpu', 'cpu13', 100, color, 0.2, color, 1.0, 239, 428, r-(16*7)+1, 4.5,   0,  90)
    commons.ring('cpu', 'cpu14', 100, color, 0.2, color, 1.0, 239, 428, r-(16*7)+1, 4.5,  90, 180)
    commons.ring('cpu', 'cpu15', 100, color, 0.2, color, 1.0, 239, 428, r-(16*7)+1, 4.5, 180, 270)
    commons.ring('cpu', 'cpu16', 100, color, 0.2, color, 1.0, 239, 428, r-(16*7)+1, 4.5, 270, 360)

    commons.ring('memperc',  '', 100, color, 0.2, alert_color('memperc', 90, color), 1.0, 239, 500, r-(16*7)+1, 4.5,   0, 360)
    commons.ring('swapperc', '', 100, color, 0.2, alert_color('swapperc', 50, color), 1.0, 239, 572, r-(16*7)+1, 4.5,   0, 360)

    commons.round_rect(  5, 141, 180, 2, 0, color, 1.0)
    commons.round_rect(  5, 483, 180, 2, 0, color, 1.0)
    commons.round_rect(  5, 609, 180, 2, 0, color, 1.0)

    cairo_destroy(cr)
    cairo_surface_destroy(cs)
end

