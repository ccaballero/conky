require 'cairo'
require 'imlib2'

package.path = package.path .. ";/home/jacobian/.conky/?.lua"

local commons = require("commons")
require("network")

function conky_widgets()
    local cs = commons.surface()

    if not cs then return end

    cr = cairo_create(cs)

    local r = 128
    local color = 0xffffff

    -- Reloj, encima de AUDIO
    commons.clock_hands(50, 58, color, 1.0, true, 65)

    commons.segment(color, 0.1, 50, 58, 42, 4.5,   0, 360)
    commons.segment(color, 1.0, 50, 58, 36, 4.5,   0,   1)
    commons.segment(color, 1.0, 50, 58, 36, 4.5,  30,  31)
    commons.segment(color, 1.0, 50, 58, 36, 4.5,  60,  61)
    commons.segment(color, 1.0, 50, 58, 36, 4.5,  90,  91)
    commons.segment(color, 1.0, 50, 58, 36, 4.5, 120, 121)
    commons.segment(color, 1.0, 50, 58, 36, 4.5, 150, 151)
    commons.segment(color, 1.0, 50, 58, 36, 4.5, 180, 181)
    commons.segment(color, 1.0, 50, 58, 36, 4.5, 210, 211)
    commons.segment(color, 1.0, 50, 58, 36, 4.5, 240, 241)
    commons.segment(color, 1.0, 50, 58, 36, 4.5, 270, 271)
    commons.segment(color, 1.0, 50, 58, 36, 4.5, 300, 301)
    commons.segment(color, 1.0, 50, 58, 36, 4.5, 330, 331)

    commons.round_rect(  5, 141, 180, 2, 0, color, 1.0)
    -- La línea de NETWORK va en el texto (hr): su altura depende de AUDIO

    cairo_destroy(cr)
    cairo_surface_destroy(cs)
end

