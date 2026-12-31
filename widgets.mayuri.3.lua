require 'cairo'
require 'imlib2'

package.path = package.path .. ";/home/jacobian/.conky/?.lua"

local commons = require("commons")

function conky_widgets()
    local cs = commons.surface()

    if not cs then return end

    cr = cairo_create(cs)

    local r = 128
    local color = 0xffffff

    commons.round_rect(  5, 22, 180, 2, 0, color, 1.0)

    cairo_destroy(cr)
    cairo_surface_destroy(cs)
end

