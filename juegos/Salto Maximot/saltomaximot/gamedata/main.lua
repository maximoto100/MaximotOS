-- =====================================================================
-- SALTO MAXIMOT  -  juego de plataformas original para maximotOS (LOVE 11.x)
-- =====================================================================
-- VOLTIO, un robot grunon, apago los colores de la ISLA PIXEL.
-- MAXI, el robotito, cruza 5 mundos (PRADERA, CUEVA, CIELO, VOLCAN, ESPACIO) y 20 niveles
-- hasta la torre de VOLTIO.
--   * chispas: se juntan y compran colores para MAXI
--   * 3 gemas escondidas por nivel (33 en total = MAXI ARCOIRIS)
--   * cristales: golpealos desde abajo. Algunos dan DOBLE SALTO o ESCUDO
--   * antenas: guardan tu avance dentro del nivel
--   * bloques invisibles: salta donde menos te lo esperas
--
-- Consola: cruceta/stick mover, A saltar (mantener = mas alto),
--          B correr, Start pausa, Select+Start salir
-- PC:      WASD o flechas mover, W/espacio/Z saltar, Shift/X/K correr, Enter pausa, Esc atras
-- =====================================================================
local W, H = 200, 200
local canvas
local escala, offX, offY = 4, 0, 0
local rnd = love.math.random

-- ------------------------------------------------------------------ colores
local C = {
    fondo    = {0.07, 0.07, 0.12},
    panel    = {0.12, 0.12, 0.2},
    blanco   = {1, 1, 1},
    gris     = {0.55, 0.55, 0.65},
    oscuro   = {0.3, 0.3, 0.4},
    rojo     = {1, 0.23, 0.23},
    naranja  = {1, 0.62, 0.11},
    amarillo = {1, 0.91, 0.23},
    verde    = {0.23, 0.82, 0.44},
    azul     = {0.23, 0.55, 1},
    morado   = {0.61, 0.36, 1},
    rosa     = {1, 0.4, 0.8},
    cian     = {0.3, 0.95, 1},
}
local ARCOIRIS = {C.rojo, C.naranja, C.amarillo, C.verde, C.azul, C.morado}

local function color(c, a) love.graphics.setColor(c[1], c[2], c[3], a or 1) end

-- ------------------------------------------------------------------ fuente pixel 3x5
local GLIFOS = {
    A={"010","101","111","101","101"}, B={"110","101","110","101","110"}, C={"011","100","100","100","011"},
    D={"110","101","101","101","110"}, E={"111","100","110","100","111"}, F={"111","100","110","100","100"},
    G={"011","100","101","101","011"}, H={"101","101","111","101","101"}, I={"111","010","010","010","111"},
    J={"001","001","001","101","010"}, K={"101","101","110","101","101"}, L={"100","100","100","100","111"},
    M={"10001","11011","10101","10001","10001"}, N={"1001","1101","1011","1001","1001"}, O={"010","101","101","101","010"},
    P={"110","101","110","100","100"}, Q={"010","101","101","110","011"}, R={"110","101","110","101","101"},
    S={"011","100","010","001","110"}, T={"111","010","010","010","010"}, U={"101","101","101","101","111"},
    V={"101","101","101","101","010"}, W={"10001","10001","10101","11011","10001"}, X={"101","101","010","101","101"},
    Y={"101","101","010","010","010"}, Z={"111","001","010","100","111"},
    ["0"]={"111","101","101","101","111"}, ["1"]={"010","110","010","010","111"}, ["2"]={"110","001","010","100","111"},
    ["3"]={"110","001","010","001","110"}, ["4"]={"101","101","111","001","001"}, ["5"]={"111","100","110","001","110"},
    ["6"]={"011","100","111","101","111"}, ["7"]={"111","001","010","010","010"}, ["8"]={"111","101","111","101","111"},
    ["9"]={"111","101","111","001","110"}, ["."]={"000","000","000","000","010"}, ["!"]={"010","010","010","000","010"},
    ["-"]={"000","000","111","000","000"}, [":"]={"000","010","000","010","000"}, ["x"]={"000","101","010","101","000"},
    ["+"]={"000","010","111","010","000"}, ["/"]={"001","001","010","100","100"}, ["%"]={"101","001","010","100","101"},
    [","]={"000","000","000","010","100"}, ["?"]={"110","001","010","000","010"}, [">"]={"100","010","001","010","100"},
    ["<"]={"001","010","100","010","001"}, [" "]={"000","000","000","000","000"},
}

local function glifo(ch) return GLIFOS[ch] or GLIFOS[ch:upper()] or GLIFOS[" "] end

local function textoAncho(s, t)
    s = tostring(s)
    local w = 0
    for i = 1, #s do w = w + #glifo(s:sub(i, i))[1] + 1 end
    return math.max(0, w - 1) * (t or 1)
end

local function texto(s, x, y, t, col, a)
    t = t or 1
    if col then color(col, a) end
    s = tostring(s)
    x = math.floor(x); y = math.floor(y)
    for i = 1, #s do
        local ch = s:sub(i, i)
        local g = glifo(ch)
        local ancho = #g[1]
        for f = 1, 5 do
            local fila = g[f]
            for c = 1, ancho do
                if fila:sub(c, c) == "1" then
                    love.graphics.rectangle("fill", x + (c - 1) * t, y + (f - 1) * t, t, t)
                end
            end
        end
        x = x + (ancho + 1) * t
    end
end

local function textoCentro(s, y, t, col, a) texto(s, (W - textoAncho(s, t)) / 2, y, t, col, a) end

local function textoArcoiris(s, y, t, ondula)
    local x = math.floor((W - textoAncho(s, t)) / 2)
    local tm = love.timer.getTime()
    for i = 1, #s do
        local dy = ondula and math.floor(math.sin(tm * 3 + i) * 2) or 0
        local ch = s:sub(i, i)
        texto(ch, x, y + dy, t, ARCOIRIS[(i - 1) % 6 + 1])
        x = x + (#glifo(ch)[1] + 1) * t
    end
end

-- =====================================================================
-- (lo de arriba: colores y letras pixel, compartido con Galaxia Maximot)
-- =====================================================================

local T = 10              -- tamano de un bloque en pixeles
local FILAS = 20          -- alto de los niveles en bloques (toda la pantalla)

C.marron   = {0.55, 0.33, 0.18}
C.verdeOsc = {0.12, 0.55, 0.28}
C.negro    = {0.03, 0.03, 0.06}

local tiempo, temblor, finEspera = 0, 0, 0

-- ------------------------------------------------------------------ sprites
local PAL = {
    w = C.blanco, g = C.gris, k = C.oscuro, r = C.rojo, o = C.naranja, y = C.amarillo,
    v = C.verde, a = C.azul, m = C.morado, p = C.rosa, c = C.cian, n = C.marron,
    d = C.verdeOsc, b = C.negro,
}

-- cambio: tabla letra -> letra para recolorear (colores de MAXI)
local function crearSprite(mapa, cambio)
    local h, w = #mapa, 0
    for _, fila in ipairs(mapa) do w = math.max(w, #fila) end
    local img = love.image.newImageData(w, h)
    for y = 1, h do
        for x = 1, #mapa[y] do
            local ch = mapa[y]:sub(x, x)
            if cambio and cambio[ch] then ch = cambio[ch] end
            local col = PAL[ch]
            if col then img:setPixel(x - 1, y - 1, col[1], col[2], col[3], 1) end
        end
    end
    local im = love.graphics.newImage(img)
    im:setFilter("nearest", "nearest")
    return im
end

-- MAXI: el robotito (8x10). La letra "a" es su color (cambia con la tienda)
local MAXI_CABEZA = {
    "....y...",
    "....g...",
    "..aaaaa.",
    ".aacccca",
    ".aacbcba",
    ".aacccca",
    "..aaaaa.",
}
local function maxiCon(abajo)
    local t = {}
    for i, f in ipairs(MAXI_CABEZA) do t[i] = f end
    for _, f in ipairs(abajo) do t[#t + 1] = f end
    return t
end
local MAXI = {
    quieto = maxiCon({".gaaaaag", "..a..a..", ".bb..bb."}),
    paso1  = maxiCon({".gaaaaag", "..a...a.", ".bb...bb"}),
    paso2  = maxiCon({".gaaaaag", "...aa...", "..bbbb.."}),
    salto  = maxiCon({"gaaaaaag", ".a....a.", "bb....bb"}),
}

local SKINS = {
    {id = "clasico",  nombre = "CLASICO",  costo = 0,   cuerpo = "a"},
    {id = "fuego",    nombre = "FUEGO",    costo = 150, cuerpo = "r"},
    {id = "menta",    nombre = "MENTA",    costo = 300, cuerpo = "v"},
    {id = "noche",    nombre = "NOCHE",    costo = 500, cuerpo = "m"},
    {id = "oro",      nombre = "ORO",      costo = 800, cuerpo = "y"},
    {id = "arcoiris", nombre = "ARCOIRIS", costo = 0,   cuerpo = "p", gemas = 33},
    -- MaximotOS: personajes nuevos (Maximo pidio poder cambiar de personaje). Misma forma de cuerpo,
    -- otra cabeza; la letra "a" se pinta del color del personaje
    {id = "gato", nombre = "GATO", costo = 200, cuerpo = "o", cabeza = {
        ".a....a.",
        ".aa..aa.",
        ".aaaaaa.",
        "aawbawba",
        "aaaaaaaa",
        "aaappaaa",
        ".aaaaaa.",
    }},
    {id = "alien", nombre = "ALIEN", costo = 400, cuerpo = "v", cabeza = {
        "y......y",
        ".g....g.",
        "..aaaa..",
        ".aaaaaa.",
        "abbaabba",
        ".aaaaaa.",
        "..aaaa..",
    }},
    {id = "dino", nombre = "DINO", costo = 600, cuerpo = "d", cabeza = {
        "...yy...",
        "..aaaay.",
        ".aaaaaa.",
        ".aawbaaa",
        ".aaaaaaa",
        ".aawwwa.",
        "..aaaa..",
    }},
}
local SPR_PERS = {}    -- [id][cuadro], solo personajes con cabeza propia
local COLORES_ARCO = {"r", "o", "y", "v", "a", "m"}
local SPR_MAXI = {}    -- [letra][cuadro]
local SPR = {}

local function cargarSprites()
    for _, l in ipairs({"a", "r", "v", "m", "y", "p", "o"}) do
        SPR_MAXI[l] = {}
        local cambio = {a = l}
        if l == "y" then cambio.y = "w" end      -- MAXI dorado: foco blanco
        for nombre, mapa in pairs(MAXI) do SPR_MAXI[l][nombre] = crearSprite(mapa, cambio) end
    end
    -- personajes nuevos: su cabeza + el cuerpo de MAXI de cada cuadro
    for _, s in ipairs(SKINS) do
        if s.cabeza then
            SPR_PERS[s.id] = {}
            for nombre, mapa in pairs(MAXI) do
                local t = {}
                for i, f in ipairs(s.cabeza) do t[i] = f end
                for i = #MAXI_CABEZA + 1, #mapa do t[#t + 1] = mapa[i] end
                SPR_PERS[s.id][nombre] = crearSprite(t, {a = s.cuerpo})
            end
        end
    end
    SPR.gota1 = crearSprite({
        "..vvvv..",
        ".vvvvvv.",
        "vvwvvwvv",
        "vvbvvbvv",
        "vvvvvvvv",
        ".vvvvvv.",
    })
    SPR.gota2 = crearSprite({
        "........",
        "..vvvv..",
        ".vvvvvv.",
        "vvwvvwvv",
        "vvbvvbvv",
        "vvvvvvvv",
    })
    SPR.erizo1 = crearSprite({
        "m..m..m.",
        ".mmmmmm.",
        "mmmmmmmm",
        "mmmmwbmm",
        "mmmmmmmm",
        ".mmmmmm.",
        ".b.bb.b.",
    })
    SPR.erizo2 = crearSprite({
        ".m..m..m",
        ".mmmmmm.",
        "mmmmmmmm",
        "mmmmwbmm",
        "mmmmmmmm",
        ".mmmmmm.",
        "b.b..b.b",
    })
    SPR.dron1 = crearSprite({
        "ggg...ggg",
        "....k....",
        "..rrrrr..",
        ".rrwbwrr.",
        ".rrrrrrr.",
        "..rrrrr..",
        "...k.k...",
    })
    SPR.dron2 = crearSprite({
        "...ggg...",
        "....k....",
        "..rrrrr..",
        ".rrwbwrr.",
        ".rrrrrrr.",
        "..rrrrr..",
        "...k.k...",
    })
    -- MaximotOS: murcielago y platillo
    SPR.murci1 = crearSprite({"m.......m", "mm.....mm", "mmmmrmmmm", ".mmwmwmm.", "..mmmmm..", "...m.m..."})
    SPR.murci2 = crearSprite({".........", "...mmm...", ".mmmrmmm.", "mmmwmwmmm", "m.mmmmm.m", "...m.m..."})
    SPR.platillo1 = crearSprite({"...ccc...", "..cwwwc..", "ggggggggg", "gyggyggyg", ".ggggggg.", "..k...k.."})
    SPR.platillo2 = crearSprite({"...ccc...", "..cwwwc..", "ggggggggg", "ggyggyggg", ".ggggggg.", "..k...k.."})
    SPR.rana1 = crearSprite({
        ".v....v.",
        "vwv..vwv",
        "vbvvvvbv",
        "vvvvvvvv",
        "vvyyyyvv",
        ".vvvvvv.",
        "vv....vv",
    })
    SPR.rana2 = crearSprite({
        ".v....v.",
        "vwv..vwv",
        "vbvvvvbv",
        "vvvvvvvv",
        "vvyyyyvv",
        "v.vvvv.v",
        "v......v",
    })
    SPR.fuego = crearSprite({
        "..oo..",
        ".oyyo.",
        "oyywyo",
        "oyyyyo",
        ".oyyo.",
        "..oo..",
    })
    SPR.propulsor = crearSprite({
        "..gggg..",
        ".gaaaag.",
        ".gawwag.",
        ".gaaaag.",
        ".gaaaag.",
        "..g..g..",
        "..o..o..",
        "..y..y..",
    })
    SPR.escudo = crearSprite({
        "..ccc..",
        ".c...c.",
        "c.w...c",
        "c.....c",
        "c.....c",
        ".c...c.",
        "..ccc..",
    })
    -- MaximotOS (idea de Maximo): power-ups nuevos
    SPR.iman = crearSprite({
        "ww....ww",
        "rr....rr",
        "rr....rr",
        "rr....rr",
        "rrr..rrr",
        ".rrrrrr.",
        "..rrrr..",
    })
    SPR.zapatos = crearSprite({
        "..rrr...",
        "..rwr...",
        "..rrrrr.",
        ".rrrrrrr",
        "wwwwwwww",
        ".k.k.k..",
    })
    SPR.paraguas = crearSprite({
        "...pp...",
        ".pppppp.",
        "pppwpppp",
        "....n...",
        "....n...",
        "....n...",
        "..n.n...",
        "...n....",
    })
    SPR.traje = crearSprite({
        "...o....",
        "..oyo...",
        ".oyyo.o.",
        ".oyywyo.",
        "oyywwyyo",
        "oyywwyyo",
        ".oyyyyo.",
        "..oooo..",
    })
    SPR.jetpack = crearSprite({
        ".gg..gg.",
        "gccggccg",
        "gcwggcwg",
        "gccggccg",
        ".gg..gg.",
        ".o....o.",
        ".y....y.",
    })
    SPR.estrella = crearSprite({
        "...y...",
        "..yyy..",
        "yyywyyy",
        ".yyyyy.",
        "..yyy..",
        ".yy.yy.",
        "y.....y",
    })
    local VOLTIO = {
        "........yy........",
        ".......gyyg.......",
        "........gg........",
        "..gggggggggggggg..",
        ".gkkkkkkkkkkkkkkg.",
        ".gkrrrkkkkkkrrrkg.",
        ".gkrwrkkkkkkrwrkg.",
        ".gkrrrkkkkkkrrrkg.",
        ".gkkkkkkkkkkkkkkg.",
        ".gkkyykyykyykyykg.",
        ".gkkkkkkkkkkkkkkg.",
        "..gggggggggggggg..",
        "...gaaaaaaaaaag...",
        "gggga..yyyy..agggg",
        "g..ga...yy...ag..g",
        "...gaaaaaaaaaag...",
        "...gg........gg...",
        "..ggg........ggg..",
    }
    SPR.voltio = crearSprite(VOLTIO)
    SPR.voltioEnojado = crearSprite(VOLTIO, {r = "o", a = "r"})
end

-- ------------------------------------------------------------------ mundos y bloques
local MUNDOS = {
    {nombre = "PRADERA", cieloA = {0.36, 0.62, 1}, cieloB = {0.75, 0.9, 1},
     tierra = {0.55, 0.33, 0.18}, tierraOsc = {0.42, 0.24, 0.12}, pasto = {0.23, 0.75, 0.3}, pastoClaro = {0.55, 0.92, 0.42},
     ladrillo = {0.86, 0.46, 0.2}, ladrilloOsc = {0.5, 0.24, 0.1}, plataforma = {0.72, 0.47, 0.24}, musica = "pradera"},
    {nombre = "CUEVA", cieloA = {0.06, 0.04, 0.12}, cieloB = {0.2, 0.1, 0.28}, techo = true,
     tierra = {0.38, 0.36, 0.46}, tierraOsc = {0.26, 0.24, 0.33}, pasto = {0.55, 0.4, 0.75}, pastoClaro = {0.78, 0.62, 0.98},
     ladrillo = {0.48, 0.34, 0.58}, ladrilloOsc = {0.26, 0.17, 0.33}, plataforma = {0.55, 0.55, 0.66}, musica = "cueva"},
    {nombre = "CIELO", cieloA = {0.98, 0.62, 0.78}, cieloB = {0.55, 0.82, 1},
     tierra = {0.93, 0.93, 1}, tierraOsc = {0.76, 0.8, 0.94}, pasto = {1, 0.84, 0.35}, pastoClaro = {1, 0.95, 0.62},
     ladrillo = {0.96, 0.7, 0.86}, ladrilloOsc = {0.7, 0.45, 0.6}, plataforma = {1, 0.72, 0.3}, musica = "cielo"},
    -- MaximotOS: 2 mundos nuevos despues de vencer a VOLTIO
    {nombre = "VOLCAN", cieloA = {0.2, 0.04, 0.06}, cieloB = {0.75, 0.25, 0.1},
     tierra = {0.3, 0.2, 0.2}, tierraOsc = {0.18, 0.11, 0.11}, pasto = {0.95, 0.45, 0.12}, pastoClaro = {1, 0.75, 0.25},
     ladrillo = {0.55, 0.22, 0.18}, ladrilloOsc = {0.3, 0.1, 0.08}, plataforma = {0.45, 0.35, 0.35}, musica = "volcan"},
    {nombre = "ESPACIO", cieloA = {0.01, 0.01, 0.06}, cieloB = {0.12, 0.05, 0.28}, gravedad = 0.7,
     tierra = {0.45, 0.45, 0.6}, tierraOsc = {0.3, 0.3, 0.42}, pasto = {0.4, 0.95, 1}, pastoClaro = {0.75, 1, 1},
     ladrillo = {0.5, 0.35, 0.85}, ladrilloOsc = {0.28, 0.18, 0.5}, plataforma = {0.7, 0.7, 0.85}, musica = "espacio"},
}

local CHISPA1 = {"..y..", ".yyy.", "yywyy", ".yyy.", "..y.."}
local CHISPA2 = {"..y..", "..y..", ".ywy.", "..y..", "..y.."}
local GEMA = {"...c...", "..ccc..", ".ccwcc.", "cccwccc", ".ccccc.", "..ccc..", "...c..."}
local NOMBRES_TILE = {"tierra", "pasto", "ladrillo", "cristal", "usado", "plataforma", "pinchos",
    "resorte", "lava1", "lava2", "chispa1", "chispa2", "gema"}

local function ruido(x, y) return (x * 73 + y * 151 + x * y * 7) % 17 end
local function colorDeMapa(mapa, px, py)
    local h, w = #mapa, #mapa[1]
    local ox, oy = math.floor((T - w) / 2), math.floor((T - h) / 2)
    local fila = mapa[py - oy + 1]
    if not fila then return nil end
    local i = px - ox + 1
    if i < 1 then return nil end
    return PAL[fila:sub(i, i)]
end
local function mas(col, d) return {math.min(1, col[1] + d), math.min(1, col[2] + d), math.min(1, col[3] + d)} end
local function por(col, f) return {col[1] * f, col[2] * f, col[3] * f} end

local function colorTile(n, px, py, M)
    if n == "tierra" then
        return (ruido(px, py) == 0) and M.tierraOsc or M.tierra
    elseif n == "pasto" then
        if py == 0 then return M.pastoClaro end
        if py <= 2 then return M.pasto end
        if py == 3 and px % 3 ~= 1 then return M.pasto end
        return (ruido(px, py) == 0) and M.tierraOsc or M.tierra
    elseif n == "ladrillo" then
        if py == 0 or py == 5 then return M.ladrilloOsc end
        if (py < 5 and px == 2) or (py > 5 and px == 7) then return M.ladrilloOsc end
        if py == 1 or py == 6 then return mas(M.ladrillo, 0.12) end
        return M.ladrillo
    elseif n == "cristal" then
        if px == 0 or py == 0 or px == T - 1 or py == T - 1 then return {0.16, 0.22, 0.6} end
        local d = math.abs(px - 4.5) + math.abs(py - 4.5)
        if d <= 1.5 then return C.blanco end
        if d <= 3 then return C.cian end
        return C.azul
    elseif n == "usado" then
        if px == 0 or py == 0 or px == T - 1 or py == T - 1 then return C.oscuro end
        return {0.42, 0.42, 0.5}
    elseif n == "plataforma" then
        if py > 2 then return nil end
        if py == 2 then return por(M.plataforma, 0.6) end
        if py == 0 then return mas(M.plataforma, 0.1) end
        return M.plataforma
    elseif n == "pinchos" then
        if py < 3 then return nil end
        local cx = (px < 5) and 2 or 7
        if math.abs(px - cx) <= (py - 3) * 0.45 then return (py < 6) and C.blanco or C.gris end
        if py == T - 1 then return C.oscuro end
        return nil
    elseif n == "resorte" then
        if py == 0 then return C.blanco end
        if py <= 2 then return C.rojo end
        if py >= 8 then return C.oscuro end
        if px >= 2 and px <= 7 and ((px + py) % 4 == 0 or (px - py) % 4 == 0) then return C.gris end
        return nil
    elseif n == "lava1" or n == "lava2" then
        local f = (n == "lava2") and 3 or 0
        local ola = ((px + f) % 6 < 3) and 0 or 1
        if py <= ola then return C.amarillo end
        if py == ola + 1 then return C.naranja end
        if ruido(px + f, py) < 2 then return C.amarillo end
        return {0.86, 0.3, 0.08}
    elseif n == "chispa1" then return colorDeMapa(CHISPA1, px, py)
    elseif n == "chispa2" then return colorDeMapa(CHISPA2, px, py)
    elseif n == "gema" then return colorDeMapa(GEMA, px, py)
    end
    return nil
end

local ATLAS = {}
local function atlasDe(m)
    if ATLAS[m] then return ATLAS[m] end
    local M = MUNDOS[m]
    local n = #NOMBRES_TILE
    local img = love.image.newImageData(T * n, T)
    for i, nombre in ipairs(NOMBRES_TILE) do
        for py = 0, T - 1 do
            for px = 0, T - 1 do
                local col = colorTile(nombre, px, py, M)
                if col then img:setPixel((i - 1) * T + px, py, col[1], col[2], col[3], 1) end
            end
        end
    end
    local im = love.graphics.newImage(img)
    im:setFilter("nearest", "nearest")
    local q = {}
    for i, nombre in ipairs(NOMBRES_TILE) do q[nombre] = love.graphics.newQuad((i - 1) * T, 0, T, T, T * n, T) end
    ATLAS[m] = {img = im, q = q}
    return ATLAS[m]
end

-- ------------------------------------------------------------------ sonidos generados
local SFX = {}

local function generar(dur, fn, vol)
    local sr = 22050
    local n = math.floor(dur * sr)
    local sd = love.sound.newSoundData(n, sr, 16, 1)
    for i = 0, n - 1 do
        local t = i / sr
        local env = 1 - i / n
        local v = fn(t, i / n) * env * (vol or 0.3)
        sd:setSample(i, math.max(-1, math.min(1, v)))
    end
    return love.audio.newSource(sd, "static")
end

local function cuadrada(f, t) return (math.sin(2 * math.pi * f * t) >= 0) and 1 or -1 end

local function cargarSonidos()
    SFX.salto    = generar(0.14, function(t, p) return cuadrada(300 + 500 * p, t) end, 0.1)
    SFX.doble    = generar(0.16, function(t, p) return cuadrada(500 + 700 * p, t) end, 0.1)
    SFX.chispa   = generar(0.09, function(t, p) return cuadrada((p < 0.4) and 1318 or 1760, t) end, 0.08)
    SFX.gema     = generar(0.45, function(t, p)
        local notas = {784, 988, 1175, 1568}
        return cuadrada(notas[math.min(4, math.floor(p * 4) + 1)], t)
    end, 0.13)
    SFX.golpe    = generar(0.07, function(t, p) return cuadrada(160 - 60 * p, t) end, 0.14)
    SFX.pisar    = generar(0.12, function(t, p) return cuadrada(500 - 350 * p, t) end, 0.14)
    SFX.muerte   = generar(0.6, function(t, p) return cuadrada(520 - 420 * p, t) end, 0.18)
    SFX.poder    = generar(0.5, function(t, p)
        local notas = {523, 659, 784, 1046, 784, 1046}
        return cuadrada(notas[math.min(6, math.floor(p * 6) + 1)], t)
    end, 0.13)
    SFX.resorte  = generar(0.22, function(t, p) return cuadrada(200 + 900 * p * (1 - p) * 4, t) end, 0.12)
    SFX.antena   = generar(0.35, function(t, p) return cuadrada((p < 0.5) and 880 or 1175, t) end, 0.11)
    SFX.nivel    = generar(0.9, function(t, p)
        local notas = {523, 659, 784, 1046, 1318, 1568, 2093, 2093}
        return cuadrada(notas[math.min(8, math.floor(p * 8) + 1)], t)
    end, 0.13)
    SFX.menu     = generar(0.04, function(t) return cuadrada(660, t) end, 0.08)
    SFX.compra   = generar(0.4, function(t, p) return cuadrada((p < 0.3) and 988 or 1318, t) end, 0.12)
    SFX.jefe     = generar(0.5, function(t, p) return cuadrada(110 + 50 * math.sin(p * 30), t) end, 0.22)
    SFX.onda     = generar(0.35, function(t, p) return (love.math.random() * 2 - 1) * (1 - p) * 0.8 + cuadrada(70, t) * 0.4 end, 0.3)
    SFX.danio    = generar(0.25, function(t, p) return cuadrada(300 - 150 * p, t) * ((math.floor(p * 10) % 2 == 0) and 1 or 0.3) end, 0.15)
end

-- 4 voces fijas por sonido: se reusan en vez de crear copias nuevas cada vez
local voces = {}
local function sonar(s)
    if not s then return end
    local p = voces[s]
    if not p then p = {i = 0}; voces[s] = p end
    p.i = p.i % 4 + 1
    local v = p[p.i]
    if not v then v = s:clone(); p[p.i] = v end
    v:stop(); v:play()
end

-- ------------------------------------------------------------------ musica generada (chiptune original)
local MUS = {}
local musicaActual = nil

-- mel y bajo: listas de semitonos (false = silencio). Cada paso es un dieciseisavo.
local function componer(bpm, mel, baseMel, bajo, baseBajo, bateria)
    local sr = 22050
    local paso = 60 / bpm / 4
    local porPaso = math.floor(paso * sr)
    local sd = love.sound.newSoundData(porPaso * #mel, sr, 16, 1)
    local fase1, fase2, semilla = 0, 0, 1
    for s = 1, #mel do
        local fm = mel[s] and baseMel * 2 ^ (mel[s] / 12)
        local nb = bajo[(s - 1) % #bajo + 1]
        local fb = nb and baseBajo * 2 ^ (nb / 12)
        for i = 0, porPaso - 1 do
            local p = i / porPaso
            local v = 0
            if fm then
                fase1 = fase1 + fm / sr
                v = v + ((fase1 % 1 < 0.5) and 0.09 or -0.09) * (1 - p * 0.6)
            end
            if fb then
                fase2 = fase2 + fb / sr
                v = v + (4 * math.abs(fase2 % 1 - 0.5) - 1) * 0.16 * (1 - p * 0.3)
            end
            if bateria and s % 2 == 1 and p < 0.25 then
                semilla = (semilla * 1103515245 + 12345) % 2147483648
                v = v + (semilla / 2147483648 - 0.5) * 0.08 * (1 - p * 4)
            end
            sd:setSample((s - 1) * porPaso + i, math.max(-1, math.min(1, v)))
        end
    end
    local src = love.audio.newSource(sd, "static")
    src:setLooping(true)
    return src
end

-- bajo que salta de octava, un acorde cada 16 pasos
local function patronBajo(raices)
    local t = {}
    for _, r in ipairs(raices) do
        for k = 0, 15 do
            if k % 4 == 0 then t[#t + 1] = r
            elseif k % 4 == 2 then t[#t + 1] = r + 12
            else t[#t + 1] = false end
        end
    end
    return t
end

local function cargarMusica()
    local _ = false
    MUS.titulo = componer(112,
        {0,_,4,_,7,_,4,_, 9,_,7,_,4,_,2,_, 0,_,4,_,7,_,12,_, 11,_,_,_,7,_,_,_,
         9,_,7,_,5,_,4,_, 5,_,4,_,2,_,0,_, 2,_,4,_,7,_,4,_, 0,_,_,_,_,_,_,_},
        392, patronBajo({0, 5, 7, 0}), 98, false)
    MUS.pradera = componer(132,
        {0,_,4,_,7,_,9,7, _,4,_,2,0,_,_,_, 2,_,5,_,9,_,11,9, _,7,_,5,4,_,_,_,
         0,_,4,_,7,_,12,_, 11,_,9,_,7,_,4,_, 5,_,4,_,2,_,7,_, 0,_,_,_,_,_,_,_},
        523.25, patronBajo({0, 5, 7, 0}), 130.81, true)
    MUS.cueva = componer(100,
        {0,_,_,3,_,_,7,_, 8,_,7,_,3,_,_,_, 0,_,_,3,_,_,7,_, 10,_,8,_,7,_,_,_,
         12,_,10,_,8,_,7,_, 8,_,7,_,5,_,3,_, 2,_,3,_,5,_,7,_, 0,_,_,_,_,_,_,_},
        440, patronBajo({0, 8, 5, 7}), 110, true)
    MUS.cielo = componer(120,
        {7,_,_,9,_,_,12,_, _,_,14,_,12,_,9,_, 7,_,_,5,_,_,4,_, 5,_,_,_,_,_,_,_,
         7,_,_,9,_,_,12,_, 16,_,14,_,12,_,14,_, 12,_,9,_,7,_,9,_, 5,_,_,_,_,_,_,_},
        349.23, patronBajo({0, 5, 2, 7}), 87.31, false)
    -- MaximotOS: musica de los mundos nuevos
    MUS.volcan = componer(140,
        {0,_,0,3,_,5,_,3, 0,_,-2,_,0,_,_,_, 0,_,0,3,_,7,_,5, 3,_,2,_,0,_,_,_,
         8,_,7,_,5,_,3,_, 5,_,3,_,2,_,0,_, -2,_,0,_,3,_,2,_, 0,_,_,_,_,_,_,_},
        293.66, patronBajo({0, -2, -4, -5}), 73.42, true)
    MUS.espacio = componer(108,
        {0,_,7,_,12,_,7,_, 14,_,12,_,7,_,_,_, 4,_,11,_,16,_,11,_, 14,_,_,_,12,_,_,_,
         9,_,12,_,16,_,12,_, 14,_,11,_,7,_,_,_, 5,_,9,_,12,_,14,_, 12,_,_,_,_,_,_,_},
        440, patronBajo({0, 4, 9, 5}), 110, false)
    MUS.jefe = componer(150,
        {0,0,_,0,3,_,0,_, 5,_,3,_,7,_,6,_, 0,0,_,0,3,_,0,_, 10,_,8,_,7,_,6,_,
         12,_,10,_,8,_,7,_, 8,_,7,_,5,_,3,_, 0,0,_,0,3,_,5,_, 6,_,5,_,3,_,_,_},
        329.63, patronBajo({0, 3, 5, 6}), 82.41, true)
end

local function tocarMusica(nombre)
    local m = MUS[nombre]
    if m == musicaActual then return end
    if musicaActual then musicaActual:stop() end
    musicaActual = m
    if m then m:setVolume(0.7); m:play() end
end

-- ------------------------------------------------------------------ niveles
-- Cada nivel se arma juntando TROZOS de 20 filas (los trozos se rellenan con aire arriba).
--   #  tierra            B  ladrillo          C  cristal (da chispa)   X  cristal con PROPULSOR
--   Y  cristal con ESCUDO H  bloque escondido  =  plataforma de un lado S  resorte
--   ^  pinchos           ~  lava              f  lava con bola de fuego
--   o  chispa            G  gema (3 por nivel)
--   @  inicio            K  antena (guarda)   P  portal de salida
--   g  gota   e  erizo (no se pisa)   d  dron   r  rana   V  VOLTIO (jefe)
local F = "################"
local TROZOS = {
    inicio = {
        "..o.o.o.........",
        "................",
        "................",
        "..@.............",
        F, F, F,
    },
    -- check = {
    --     "................",
    --     "................",
    --     "......K.........",
    --     F, F, F,
    -- },
    -- MaximotOS (idea de Maximo): bloque INVISIBLE (Q) arriba de la antena: si lo golpeas sale una puerta al tesoro
    -- check = {
    --     "...........Q....",
    --     "................",
    --     "................",
    --     "......K.........",
    --     F, F, F,
    -- },
    check = {
        "................",
        "................",
        "......K.........",
        F, F, F,
    },
    -- SALA DEL TESORO (a mitad del nivel): chispas, cristales y un regalo (R) que se guarda para despues
    t_tesoro = {
        "..oooooooooooooooooooo..",
        "........................",
        "..o..o..o........o..o..o",
        "........................",
        "..CCCC............CCCC..",
        "........................",
        "........................",
        "...........R............",
        "########################", "########################", "########################",
    },
    -- fin = {
    --     "..oooo..........",
    --     "................",
    --     "................",
    --     "..........P.....",
    --     F, F, F,
    -- },
    -- MaximotOS (idea de Maximo): si SALTAS el portal y sigues, al final hay una puerta secreta (Z)
    fin = {
        "..oooo..................",
        "........................",
        "........................",
        "..........P..........Z..",
        "########################", "########################", "########################",
    },
    -- la SALA SECRETA: muchas chispas, resortes y cristales (sin gemas)
    s_inicio = {
        "................",
        "..oooooooooooo..",
        "................",
        "................",
        "..@.............",
        F, F, F,
    },
    s_sala = {
        "....oooo........oooo....",
        "...o....o......o....o...",
        "........................",
        "..o......o....o......o..",
        "........................",
        "........................",
        "...CCXC.........CYCC....",
        "........................",
        "........................",
        "........................",
        "..........S.............",
        "########################", "########################", "########################",
    },
    s_sala2 = {
        "......oooooooooooo......",
        ".....o............o.....",
        "........................",
        "..ooo..............ooo..",
        "........................",
        "....CCCC........CCCC....",
        "........................",
        "........................",
        "...S................S...",
        "########################", "########################", "########################",
    },
    -- MaximotOS (idea de Maximo): cada sala es distinta segun el nivel
    t_tesoro2 = {   -- escalera de plataformas hasta el regalo
        "...................R....",
        "..................====..",
        "..ooo...................",
        ".............====.......",
        "........................",
        "........====.....ooo....",
        "........................",
        "...====.................",
        "........................",
        "..S.....................",
        "########################", "########################", "########################",
    },
    t_tesoro3 = {   -- lluvia de chispas y cristales con premio
        "oooooooooooooooooooooooo",
        "o......................o",
        "o..XCC.....R......CCY..o",
        "o.........===..........o",
        "o......................o",
        "o......................o",
        "o.....S..........S.....o",
        "########################", "########################", "########################",
    },
    t_tesoro4 = {   -- isla flotante con el regalo encima
        "..........oooo..........",
        "........................",
        "...........R............",
        ".........######.........",
        "........................",
        "...ooo............ooo...",
        "........................",
        "......S..........S......",
        "########################", "########################", "########################",
    },
    s_torre = {   -- torre de chispas con resortes
        "........oooooooo........",
        "........................",
        "....oooo........oooo....",
        "........................",
        "..oo....====....====..oo",
        "........................",
        "........................",
        "....S......XC.......S...",
        "........................",
        "########################", "########################", "########################",
    },
    s_cristales = {   -- techo de cristales para golpear
        "........................",
        "..CCCCCCCCCCCCCCCCCCCC..",
        "........................",
        "........................",
        "...o..o..o..o..o..o..o..",
        "########################", "########################", "########################",
    },
    s_fin = {
        "..oooooooooo....",
        "................",
        "................",
        "..........P.....",
        F, F, F,
    },
    llano = {
        "......ooo.......",
        "................",
        "................",
        "..........g.....",
        F, F, F,
    },
    llano2 = {
        "..ooo......ooo..",
        "................",
        "................",
        "....g......g....",
        F, F, F,
    },
    hueco = {
        ".......G........",
        "......o..o......",
        "................",
        "................",
        "#######..#######",
        "#######..#######",
        "#######..#######",
    },
    hueco3 = {
        "......ooo.......",
        "................",
        "................",
        "................",
        "######...#######",
        "######...#######",
        "######...#######",
    },
    cristales = {
        "......o.o.o.....",
        "....C..BXB...C..",
        "................",
        "................",
        "..........g.....",
        F, F, F,
    },
    escalones = {
        ".........oo.....",
        "........####....",
        "......######....",
        "....########..g.",
        F, F, F,
    },
    colina = {
        "..........G.....",
        "................",
        "........=====...",
        "................",
        "................",
        "....=====.......",
        "................",
        "................",
        F, F, F,
    },
    rana = {
        "...o..o..o..o...",
        "................",
        "................",
        "................",
        "........r.......",
        F, F, F,
    },
    resorte = {
        "...........G....",
        ".........######.",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "......S.........",
        F, F, F,
    },
    plataformas = {
        "...........G....",
        "......o.........",
        "................",
        ".....==...==....",
        "................",
        "................",
        "####........####",
        "####........####",
        "####........####",
    },
    pinchos = {
        ".......o........",
        "................",
        "................",
        ".....^^^........",
        F, F, F,
    },
    puente = {
        "....o..o..o.....",
        "................",
        "................",
        ".....g..........",
        "###BBBB..BBBB###",
        "###..........###",
        "###..........###",
    },
    torre = {
        "........G.......",
        "................",
        "........##......",
        "........##......",
        "........##......",
        "....o...##...o..",
        F, F, F,
    },
    secreto = {
        ".......G........",
        ".......H........",
        "................",
        "................",
        ".....H..........",
        "................",
        "................",
        "..o..........o..",
        F, F, F,
    },
    -- cueva
    c_llano = {
        "...o..o..o..o...",
        "................",
        "................",
        "..........e.....",
        F, F, F,
    },
    c_lava = {
        ".......o........",
        "................",
        "................",
        "................",
        "#####~~#f~######",
        "#####~~#~~######",
        "#####~~#~~######",
    },
    c_lava2 = {
        "....o...o...o...",
        ".....##..##.....",
        ".....##..##.....",
        "###~~##f~##~~###",
        "###~~##~~##~~###",
        "###~~##~~##~~###",
    },
    c_bajo = {
        F, F, F, F, F, F, F, F,
        "#######.########",
        "#######G########",
        "#######.########",
        "................",
        "...o..o..o..o...",
        "...........g....",
        F, F, F,
    },
    c_erizos = {
        "................",
        "......oo...oo...",
        ".....###...###..",
        "................",
        "................",
        "...e.......e....",
        F, F, F,
    },
    c_cristal = {
        "...........G....",
        "................",
        "................",
        "....CYC....BBB..",
        "................",
        "................",
        ".........g......",
        F, F, F,
    },
    c_escalera = {
        "....G...........",
        "................",
        "..====..........",
        "................",
        "................",
        ".......====.....",
        "................",
        "................",
        "..====......oo..",
        "................",
        "................",
        F, F, F,
    },
    c_pinchos = {
        ".......G........",
        "................",
        "....o......o....",
        "................",
        "....BB..BB......",
        "...^^^^^^^^^^...",
        F, F, F,
    },
    c_dron = {
        ".......G........",
        "................",
        "....d......d....",
        "................",
        "................",
        "###~~~###~~~####",
        "###~~~###~~~####",
        "###~~~###~~~####",
    },
    -- cielo (abajo no hay nada: si caes, pierdes)
    n_isla = {
        ".....o....o.....",
        "................",
        "................",
        "................",
        "####...####...##",
        "####...####...##",
        "................",
    },
    n_nubes = {
        "..........G.....",
        "................",
        "................",
        ".....===..===...",
        "................",
        "................",
        "###..........###",
        "###..........###",
        "................",
    },
    n_resortes = {
        "................",
        ".........G......",
        "........=====...",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        ".....S..........",
        "######...#######",
        "######...#######",
        "................",
    },
    n_drones = {
        "....o..o..o.....",
        "................",
        "....d.....d.....",
        "................",
        "................",
        "####..####..####",
        "####..####..####",
        "................",
    },
    n_pinchos = {
        "......o..o......",
        "................",
        "................",
        ".....^....^.....",
        "#######..#######",
        "#######..#######",
        "................",
    },
    n_escalera = {
        "................",
        "...........G....",
        "..........===...",
        "................",
        "................",
        "......===.......",
        "................",
        "................",
        "..===...........",
        "................",
        "................",
        "####.........###",
        "####.........###",
        "................",
    },
    n_puente = {
        "..o..o..o..o..o.",
        "................",
        "......e.........",
        "BBBBBBBBBBBBBBBB",
        "................",
        "................",
    },
    n_ranas = {
        "...o...o...o....",
        "................",
        "................",
        "....r.....r.....",
        "######..########",
        "######..########",
        "................",
    },
    -- MaximotOS: arena del jefe para los NIVELES RETO (se llega caminando desde la izquierda)
    arena_reto = {
        "...................#",
        "...................#",
        "...................#",
        "...................#",
        "...................#",
        "...................#",
        "...................#",
        "...................#",
        "...................#",
        "...................#",
        "...................#",
        "...................#",
        "...................#",
        "...===........===..#",
        "...................#",
        "...................#",
        "...............V...#",
        "####################",
        "####################",
        "####################",
    },
    arena = {
        "#..................#",
        "#..................#",
        "#..................#",
        "#..................#",
        "#..................#",
        "#..................#",
        "#..................#",
        "#..................#",
        "#..................#",
        "#..................#",
        "#..................#",
        "#..................#",
        "#..................#",
        "#..===........===..#",
        "#..................#",
        "#..................#",
        "#.@............V...#",
        "####################",
        "####################",
        "####################",
    },
}

-- MaximotOS: trozo nuevo con murcielagos (m) que vuelan; se pueden pisar
TROZOS.v_murcielagos = {
    "................",
    "....m.......m...",
    "................",
    "......o.o.o.....",
    "................",
    "..===......===..",
    ".......G........",
    "......===.......",
    "................",
    F, F, F,
}
TROZOS.v_saltos = {
    "..........o.....",
    ".........===....",
    "....o...........",
    "...===......m...",
    "................",
    "................",
    "##....##....####",
    "##....##....####",
    "##~~~~##~~~~####",
}
local NIVELES = {
    {mundo = 1, nombre = "COLINAS FELICES",
     trozos = {"inicio", "llano", "hueco", "cristales", "escalones", "check", "colina", "llano2", "resorte", "fin"}},
    {mundo = 1, nombre = "BLOQUES SORPRESA",
     trozos = {"inicio", "cristales", "hueco3", "secreto", "check", "rana", "torre", "colina", "pinchos", "fin"}},
    {mundo = 1, nombre = "RANAS Y PUENTES",
     trozos = {"inicio", "rana", "puente", "plataformas", "check", "hueco3", "rana", "secreto", "resorte", "fin"}},
    {mundo = 1, nombre = "LA GRAN COLINA",
     trozos = {"inicio", "escalones", "pinchos", "plataformas", "torre", "check", "puente", "colina", "hueco3", "llano2", "fin"}},
    {mundo = 2, nombre = "CUEVA DE CRISTAL",
     trozos = {"inicio", "c_llano", "c_cristal", "c_lava", "check", "secreto", "c_bajo", "c_erizos", "fin"}},
    {mundo = 2, nombre = "RIO DE LAVA",
     trozos = {"inicio", "c_lava", "c_lava2", "c_dron", "check", "c_pinchos", "c_escalera", "c_lava", "fin"}},
    {mundo = 2, nombre = "NIDO DE ERIZOS",
     trozos = {"inicio", "c_erizos", "c_bajo", "c_pinchos", "check", "c_cristal", "c_lava2", "c_erizos", "fin"}},
    {mundo = 2, nombre = "EL ABISMO",
     trozos = {"inicio", "c_escalera", "c_dron", "c_lava2", "check", "secreto", "c_pinchos", "c_dron", "c_lava", "fin"}},
    {mundo = 3, nombre = "ISLAS FLOTANTES",
     trozos = {"inicio", "n_isla", "n_nubes", "n_resortes", "check", "n_ranas", "n_isla", "n_escalera", "fin"}},
    {mundo = 3, nombre = "VIENTO Y DRONES",
     trozos = {"inicio", "n_drones", "n_nubes", "n_pinchos", "check", "n_puente", "n_resortes", "n_drones", "n_escalera", "fin"}},
    {mundo = 3, nombre = "TORRE DE NUBES",
     trozos = {"inicio", "n_escalera", "n_pinchos", "n_puente", "check", "n_drones", "n_ranas", "n_resortes", "n_isla", "n_nubes", "fin"}},
    {mundo = 3, nombre = "VOLTIO", jefe = true, trozos = {"arena"}},
    -- MaximotOS: MUNDO 4 VOLCAN y MUNDO 5 ESPACIO (con poca gravedad: saltas mas alto)
    {mundo = 4, nombre = "VOLCAN DESPIERTO",
     trozos = {"inicio", "v_murcielagos", "c_lava", "v_murcielagos", "check", "pinchos", "c_lava2", "secreto", "hueco3", "fin"}},
    {mundo = 4, nombre = "PUENTES DE FUEGO",
     trozos = {"inicio", "puente", "v_saltos", "rana", "check", "v_murcielagos", "c_lava2", "secreto", "c_pinchos", "fin"}},
    {mundo = 4, nombre = "CUEVA DE MURCIELAGOS",
     trozos = {"inicio", "v_murcielagos", "c_escalera", "c_dron", "check", "secreto", "v_murcielagos", "c_lava", "torre", "fin"}},
    {mundo = 4, nombre = "CORAZON DEL VOLCAN",
     trozos = {"inicio", "c_lava2", "v_saltos", "torre", "check", "c_pinchos", "v_murcielagos", "secreto", "c_lava2", "fin"}},
    {mundo = 5, nombre = "LUNA SALTARINA",
     trozos = {"inicio", "n_isla", "n_resortes", "v_murcielagos", "check", "hueco3", "secreto", "n_nubes", "plataformas", "fin"}},
    {mundo = 5, nombre = "ANILLOS DE SATURNO",
     trozos = {"inicio", "n_puente", "n_drones", "v_murcielagos", "check", "n_escalera", "secreto", "v_saltos", "n_isla", "fin"}},
    {mundo = 5, nombre = "LLUVIA DE ESTRELLAS",
     trozos = {"inicio", "n_nubes", "v_murcielagos", "n_pinchos", "check", "n_drones", "secreto", "v_murcielagos", "n_escalera", "fin"}},
    {mundo = 5, nombre = "MEGA VOLTIO", jefe = true, hp = 5, trozos = {"arena"}},
}
-- MaximotOS (idea de Maximo): UN secreto de cada tipo por mundo, en lugares distintos y cada vez mas escondidos.
--   tesoro: bloque invisible en ese nivel (f = que tan adelante, alto = que tan arriba, pista = brillito)
--   fin: la puerta escondida detras del portal solo existe en esos niveles
local SECRETOS_MUNDO = {
    -- tesoro = {[2] = {f = 0.3, alto = 4, pista = true}, [7] = {f = 0.55, alto = 4, pista = true},
    --           [10] = {f = 0.8, alto = 5}, [15] = {f = 0.45, alto = 5}, [18] = {f = 0.7, alto = 5}},
    -- fin = {[3] = true, [6] = true, [11] = true, [14] = true, [19] = true},
    -- en los mundos 3, 4 y 5 el tesoro esta tan alto que necesitas DOBLE SALTO, escondido en otro bloque invisible (W)
    tesoro = {[2] = {f = 0.3, alto = 4, pista = true}, [7] = {f = 0.55, alto = 4, pista = true},
              [10] = {f = 0.8, alto = 7, poder = true}, [15] = {f = 0.45, alto = 7, poder = true},
              [18] = {f = 0.7, alto = 9, poder = true}},
    -- la puerta secreta (sala de chispas) ya no esta detras del portal: cada mundo en otra parte
    fin = {[3] = {modo = "arriba"}, [6] = {modo = "inicio"}, [11] = {modo = "aire", f = 0.55},
           [14] = {modo = "suelo", f = 0.5}, [19] = {modo = "arriba"}},
}
local GEMAS_TOTAL = 0
for _, n in ipairs(NIVELES) do if not n.jefe then GEMAS_TOTAL = GEMAS_TOTAL + 3 end end

local nivel     -- el nivel que se esta jugando (o que revisa el verificador)

local function tileEn(c, r)
    if r < 1 or r > FILAS then return "." end
    if c < 1 or c > nivel.ancho then return "#" end
    return nivel.mapa[r][c]
end

local SOLIDO = {["#"] = true, B = true, C = true, c = true, X = true, Y = true}
local hSolido = false   -- solo el verificador de niveles lo prende
local function esSolido(ch) return SOLIDO[ch] or (hSolido and ch == "H") end

-- MaximotOS: busca piso parejo (4 bloques) con "aire" bloques libres arriba; regresa columna y fila del piso
local function buscarPiso(mapa, ancho, desde, hasta, aire)
    for c = math.max(2, desde), math.min(hasta, ancho - 6) do
        local g
        for r = FILAS, 2, -1 do if SOLIDO[mapa[r][c]] and not SOLIDO[mapa[r - 1][c]] then g = r; break end end
        local ok = g and g - aire - 1 >= 1
        if ok then
            for cc = c, c + 3 do
                if not SOLIDO[mapa[g][cc]] then ok = false end
                for r = g - aire - 1, g - 1 do if mapa[r][cc] ~= "." then ok = false end end
            end
        end
        if ok then return c, g end
    end
end

local function armarNivel(i, defSecreta)
    -- local def = NIVELES[i]
    local def = defSecreta or NIVELES[i]   -- MaximotOS: la sala secreta usa el mismo numero de nivel
    local M = MUNDOS[def.mundo]
    local mapa = {}
    for r = 1, FILAS do mapa[r] = {} end
    local ancho = 0
    for _, nombre in ipairs(def.trozos) do
        local tz = assert(TROZOS[nombre], "falta el trozo " .. nombre)
        local w = #tz[1]
        local hueco = FILAS - #tz
        assert(hueco >= 0, "trozo muy alto: " .. nombre)
        for r = 1, FILAS do
            local fila = (r > hueco) and tz[r - hueco] or nil
            assert(not fila or #fila == w, "fila de otro largo en " .. nombre)
            for c = 1, w do
                local ch = fila and fila:sub(c, c) or "."
                if M.techo and r <= 3 and ch == "." then ch = "#" end
                mapa[r][ancho + c] = ch
            end
        end
        ancho = ancho + w
    end
    local niv = {mapa = mapa, ancho = ancho, mundo = def.mundo, indice = i, def = def,
        enemigos = {}, checks = {}, gemaEn = {}, totalChispas = 0, cristales = 0}
    local gemas = 0
    for r = 1, FILAS do
        for c = 1, ancho do
            local ch = mapa[r][c]
            local x, y = (c - 1) * T, (r - 1) * T
            if ch == "@" then
                niv.inicio = {x = x + 2, y = y + T - 9}; mapa[r][c] = "."
            elseif ch == "G" then
                gemas = gemas + 1
                if gemas <= 3 then niv.gemaEn[r * 1000 + c] = gemas else mapa[r][c] = "o" end
            elseif ch == "K" then
                niv.checks[#niv.checks + 1] = {x = x, y = y, activo = false}; mapa[r][c] = "."
            elseif ch == "P" then
                niv.portal = {x = x, y = y - T, w = T, h = 2 * T}; mapa[r][c] = "."
            elseif ch == "R" then
                niv.regalo = {x = x + 1, y = y + 1}; mapa[r][c] = "."
            elseif ch == "Q" then
                niv.qs = niv.qs or {}
                niv.qs[#niv.qs + 1] = {x = x, y = y, c = c, r = r}
            elseif ch == "Z" then
                -- niv.puertaSecreta = {x = x, y = y - T, w = T, h = 2 * T}; mapa[r][c] = "."
                -- if SECRETOS_MUNDO.fin[i] and not defSecreta then niv.puertaSecreta = {x = x, y = y - T, w = T, h = 2 * T} end
                mapa[r][c] = "."
            elseif ch == "g" or ch == "e" or ch == "d" or ch == "r" or ch == "V" or ch == "f" or ch == "m" then
                niv.enemigos[#niv.enemigos + 1] = {letra = ch, x = x, y = y, c = c, r = r}
                if ch == "V" then niv.portalJefeX = x - 6 * T end   -- MaximotOS: portal junto a la arena
                mapa[r][c] = (ch == "f") and "~" or "."
            end
        end
    end
    for r = 1, FILAS do
        for c = 1, ancho do
            local ch = mapa[r][c]
            if ch == "o" then niv.totalChispas = niv.totalChispas + 1
            elseif ch == "C" or ch == "H" then niv.cristales = niv.cristales + 1 end
        end
    end
    niv.gemas = math.min(3, gemas)
    -- MaximotOS: en los NIVELES RETO la mitad de las gotas son erizos (no se pueden pisar)
    if def.reto then
        for k, e in ipairs(niv.enemigos) do if e.letra == "g" and k % 2 == 1 then e.letra = "e" end end
    end
    -- MaximotOS: bloque invisible del tesoro (busca un lugar con piso parejo y aire arriba)
    local tz = not defSecreta and SECRETOS_MUNDO.tesoro[i]
    if tz then
        local c, g = buscarPiso(mapa, ancho, math.floor(ancho * tz.f), ancho, tz.alto)
        if c then
            local r = g - tz.alto
            mapa[r][c] = "Q"
            niv.qs = {{x = (c - 1) * T, y = (r - 1) * T, c = c, r = r, pista = tz.pista, alto = tz.alto}}
            if tz.poder then   -- el DOBLE SALTO escondido en otro bloque invisible, antes del tesoro
                local c2, g2 = buscarPiso(mapa, ancho, c - 30, c - 6, 4)
                if not c2 then c2, g2 = buscarPiso(mapa, ancho, 8, c - 6, 4) end
                if c2 then
                    mapa[g2 - 4][c2] = "W"
                    niv.qs[2] = {x = (c2 - 1) * T, y = (g2 - 5) * T, c = c2, r = g2 - 4, pista = true, alto = 4}
                end
            end
        end
    end
    -- MaximotOS: la puerta secreta (sala de chispas), en otra parte en cada mundo
    local fz = not defSecreta and SECRETOS_MUNDO.fin[i]
    if type(fz) == "table" then
        if fz.modo == "arriba" and niv.portal then        -- flotando arriba, antes del portal
            niv.puertaSecreta = {x = niv.portal.x - 3 * T, y = niv.portal.y - 3 * T, w = T, h = 2 * T}
        elseif fz.modo == "inicio" and niv.inicio then     -- atras de donde empiezas
            niv.puertaSecreta = {x = 0, y = niv.inicio.y + 9 - 2 * T, w = T, h = 2 * T}
        else                                               -- en el piso o flotando a medio nivel
            local c, g = buscarPiso(mapa, ancho, math.floor(ancho * (fz.f or 0.5)), ancho, 6)
            if c then
                local sy = (g - 2) * T   -- arriba del bloque donde te paras
                niv.puertaSecreta = {x = (c + 1) * T, y = (fz.modo == "aire") and (sy - 4 * T) or (sy - T), w = T, h = 2 * T}
            end
        end
    end
    return niv
end

-- ------------------------------------------------------------------ fisica (la usan el juego y el verificador)
local FIS = {grav = 900, salto = 285, corte = 0.6, caida = 270, accSuelo = 1100, accAire = 700,
    fren = 1400, camina = 72, corre = 115, coyote = 0.09, buffer = 0.12, resorte = 440, doble = 255}

-- MaximotOS: copia de la fisica normal (los trucos de cada nivel la cambian y luego se regresa)
local FIS_BASE = {}
local LUZ   -- dibujo de la luz para los niveles de noche
for k, v in pairs(FIS) do FIS_BASE[k] = v end

-- MaximotOS (idea de Maximo): cada nivel normal tiene un TRUCO distinto
-- local TRUCOS = {
--     [1] = "gigante", [2] = "viento", [3] = "hielo", [4] = "noche",
--     [5] = "agua", [6] = "cae", [7] = "noche", [8] = "viento",
--     [9] = "hielo", [10] = "cae", [11] = "viento",
--     [13] = "noche", [14] = "rapido", [15] = "cae", [16] = "viento",
--     [17] = "hielo", [18] = "noche", [19] = "rapido",
-- }
-- Maximo decidio: los niveles normales quedan normales; los trucos solo en los NIVELES RETO
local TRUCOS = {}
local TRUCO_RETO = {"viento", "noche", "viento", "viento", "hielo"}
local TRUCO_NOMBRE = {viento = "VIENTO", noche = "NOCHE", hielo = "HIELO"}
local TRUCO_TXT = {
    gigante = "SUPER SALTO!", viento = "CUIDADO: HAY VIENTO", hielo = "PISO DE HIELO: RESBALA",
    noche = "NIVEL DE NOCHE", agua = "BAJO EL AGUA: SALTA PARA NADAR", cae = "PLATAFORMAS QUE SE CAEN",
    rapido = "SUPER VELOCIDAD!",
}

local function hayColision(x, y, w, h)
    local c1, c2 = math.floor(x / T) + 1, math.floor((x + w - 0.01) / T) + 1
    local r1, r2 = math.floor(y / T) + 1, math.floor((y + h - 0.01) / T) + 1
    for r = r1, r2 do
        for c = c1, c2 do
            if esSolido(tileEn(c, r)) then return true end
        end
    end
    return false
end

-- un pasito de movimiento (nunca mas de 6 px, asi no atraviesa bloques aunque el juego vaya lento)
local function moverPaso(p, dt, ev, sinPlataformas)
    local dx = p.vx * dt
    if dx ~= 0 then
        p.x = p.x + dx
        if hayColision(p.x, p.y, p.w, p.h) then
            if dx > 0 then
                p.x = math.floor((p.x + p.w - 0.01) / T) * T - p.w
            else
                p.x = (math.floor(p.x / T) + 1) * T
            end
            p.vx = 0
            ev.pared = true
        end
    end
    local dy = p.vy * dt
    local fondoAntes, topeAntes = p.y + p.h, p.y
    p.y = p.y + dy
    local c1, c2 = math.floor(p.x / T) + 1, math.floor((p.x + p.w - 0.01) / T) + 1
    if dy > 0 then
        local r2 = math.floor((p.y + p.h - 0.01) / T) + 1
        local tope = (r2 - 1) * T
        local apoyo, resorte = false, false
        for c = c1, c2 do
            local ch = tileEn(c, r2)
            if esSolido(ch) then
                apoyo = true
            elseif (ch == "=" or ch == "S") and not sinPlataformas and fondoAntes <= tope + 0.01 then
                apoyo = true
                if ch == "S" then resorte = true end
            end
        end
        if apoyo then
            p.y = tope - p.h; p.vy = 0
            ev.suelo = true; ev.resorte = resorte
        end
    elseif dy < 0 then
        local r1 = math.floor(p.y / T) + 1
        local fondoFila = r1 * T
        local centro = math.floor((p.x + p.w / 2) / T) + 1
        local mejor
        for c = c1, c2 do
            local ch = tileEn(c, r1)
            -- if esSolido(ch) or (ch == "H" and topeAntes >= fondoFila - 0.01) then
            if esSolido(ch) or ((ch == "H" or ch == "Q" or ch == "W") and topeAntes >= fondoFila - 0.01) then
                if not mejor or c == centro then mejor = c end
            end
        end
        if mejor then
            p.y = fondoFila; p.vy = 0
            if not ev.techoC then ev.techoC, ev.techoR = mejor, r1 end
        end
    end
end

-- mueve un cuerpo {x, y, w, h, vx, vy} contra los bloques. ev se reusa para no crear basura.
local function moverCuerpo(p, dt, ev, sinPlataformas)
    ev.pared, ev.suelo, ev.resorte, ev.techoC, ev.techoR = false, false, false, nil, nil
    local n = math.max(1, math.ceil(math.max(math.abs(p.vx), math.abs(p.vy)) * dt / 6))
    for _ = 1, n do moverPaso(p, dt / n, ev, sinPlataformas) end
end

local function tocaPeligro(p)
    local c1, c2 = math.floor(p.x / T) + 1, math.floor((p.x + p.w - 0.01) / T) + 1
    local r1, r2 = math.floor(p.y / T) + 1, math.floor((p.y + p.h - 0.01) / T) + 1
    for r = r1, r2 do
        for c = c1, c2 do
            local ch = tileEn(c, r)
            if ch == "^" then
                local tx, ty = (c - 1) * T, (r - 1) * T
                if p.x + p.w > tx + 1 and p.x < tx + T - 1 and p.y + p.h > ty + 5 then return true end
            elseif ch == "~" then
                if p.y + p.h > (r - 1) * T + 3 then return true end
            end
        end
    end
    return false
end

local function nuevoJugador(x, y)
    return {x = x, y = y, w = 6, h = 9, vx = 0, vy = 0, suelo = false, coyote = 0, buffer = 0,
        cortado = true, resorteo = false, mira = 1, poder = nil, escudo = false, dobleUsado = false, inv = 0}
end

-- un paso del jugador. inp = {izq, der, saltar (mantenido), saltoPulsado, correr}
local function pasoJugador(p, inp, dt, ev)
    local dir = (inp.der and 1 or 0) - (inp.izq and 1 or 0)
    local vmax = inp.correr and FIS.corre or FIS.camina
    if (p.zapatos or 0) > 0 then vmax = vmax * 1.35 end   -- MaximotOS: SUPER ZAPATOS
    vmax = vmax * (p.velX or 1)   -- MaximotOS: habilidad del personaje (DINO corre mas)
    if dir ~= 0 then
        local acc = p.suelo and FIS.accSuelo or FIS.accAire
        if p.vx * dir < 0 and p.suelo then acc = acc + FIS.fren end   -- dar la vuelta rapido
        local v = p.vx * dir
        if v < vmax then
            v = math.min(vmax, v + acc * dt)
        else
            -- venia mas rapido (soltaste correr): frena poco a poco hasta la velocidad normal
            v = math.max(vmax, v - FIS.fren * dt * (p.suelo and 1 or 0.3))
        end
        p.vx = v * dir
        p.mira = dir
    else
        local f = FIS.fren * dt * (p.suelo and 1 or 0.35)
        if math.abs(p.vx) <= f then p.vx = 0 else p.vx = p.vx - f * ((p.vx > 0) and 1 or -1) end
    end
    if p.suelo then p.coyote = FIS.coyote; p.dobleUsado = false else p.coyote = p.coyote - dt end
    if inp.saltoPulsado then p.buffer = FIS.buffer else p.buffer = p.buffer - dt end
    ev.salto = false
    if p.buffer > 0 and p.coyote > 0 then
        -- p.vy = -FIS.salto; p.coyote = 0; p.buffer = 0; p.cortado = false; p.resorteo = false
        p.vy = -FIS.salto * (((p.zapatos or 0) > 0) and 1.15 or 1) * (p.saltoX or 1); p.coyote = 0; p.buffer = 0; p.cortado = false; p.resorteo = false
        ev.salto = "normal"
    elseif p.buffer > 0 and not p.suelo and p.nadar then   -- MaximotOS: en el agua nadas (saltas en el aire)
        p.vy = -FIS.doble * 0.7; p.buffer = 0; p.cortado = false; p.resorteo = false
        ev.salto = "doble"
    -- elseif p.buffer > 0 and not p.suelo and p.poder == "propulsor" and not p.dobleUsado then
    elseif p.buffer > 0 and not p.suelo and (p.poder == "propulsor" or p.dobleSiempre) and not p.dobleUsado then
        p.vy = -FIS.doble; p.dobleUsado = true; p.buffer = 0; p.cortado = false; p.resorteo = false
        ev.salto = "doble"
    end
    if not inp.saltar and p.vy < 0 and not p.cortado and not p.resorteo then
        p.vy = p.vy * FIS.corte; p.cortado = true
    end
    p.vy = math.min(FIS.caida, p.vy + FIS.grav * dt)
    -- MaximotOS: JETPACK (vuelas) y PARAGUAS (planeas) mientras mantienes saltar
    if inp.saltar and not p.suelo then
        if (p.jetT or 0) > 0 or (p.jetFuel or 0) > 0 then
            if p.vy > -40 then
                p.vy = math.max(-120, p.vy - 1500 * dt)
                if (p.jetT or 0) <= 0 then p.jetFuel = p.jetFuel - dt end
            end
        elseif (p.paraguas or 0) > 0 and p.vy > 32 then
            p.vy = 32
        end
    end
    if p.suelo and p.jetMax then p.jetFuel = p.jetMax end
    moverCuerpo(p, dt, ev)
    p.suelo = ev.suelo
    if ev.suelo then p.resorteo = false end
    if ev.resorte then
        p.vy = -FIS.resorte; p.suelo = false; p.resorteo = true; p.coyote = 0
    end
    ev.peligro = tocaPeligro(p)
    ev.cayo = p.y > FILAS * T + 10
    return ev
end

-- ------------------------------------------------------------------ guardado
local save

local function porDefecto()
    local s = {chispas = 0, abierto = 1, ultimo = 1, skin = "clasico", skins = {clasico = true},
        sonido = true, terminado = false, niveles = {}, reserva = nil, retos = {}}
    for i = 1, #NIVELES do s.niveles[i] = {hecho = false, gemas = {false, false, false}, mejor = 0, secreto = false} end
    return s
end

local function serializar(v)
    if type(v) == "table" then
        local partes = {}
        for k, x in pairs(v) do
            local clave = (type(k) == "number") and ("[" .. k .. "]=") or ("[" .. string.format("%q", k) .. "]=")
            partes[#partes + 1] = clave .. serializar(x)
        end
        return "{" .. table.concat(partes, ",") .. "}"
    elseif type(v) == "string" then
        return string.format("%q", v)
    else
        return tostring(v)
    end
end

local function guardar()
    love.filesystem.write("progreso.lua", "return " .. serializar(save))
end

local function skinPorId(id)
    for _, s in ipairs(SKINS) do if s.id == id then return s end end
    return nil
end

local function entero(v, min, max, def)
    if type(v) ~= "number" or v ~= v then return def end
    return math.max(min, math.min(max, math.floor(v)))
end

-- lee el guardado revisando cada dato: un archivo danado nunca truena el juego
local function cargarGuardado()
    save = porDefecto()
    if not love.filesystem.getInfo("progreso.lua") then return end
    local ok, d = pcall(function() return love.filesystem.load("progreso.lua")() end)
    if not ok or type(d) ~= "table" then return end
    save.chispas = entero(d.chispas, 0, 9999999, 0)
    save.abierto = entero(d.abierto, 1, #NIVELES, 1)
    save.ultimo = entero(d.ultimo, 1, save.abierto, 1)
    if type(d.sonido) == "boolean" then save.sonido = d.sonido end
    if type(d.terminado) == "boolean" then save.terminado = d.terminado end
    if save.terminado and save.abierto == 12 then save.abierto = 13 end   -- MaximotOS: mundo nuevo para quien ya gano
    if type(d.skins) == "table" then
        for _, s in ipairs(SKINS) do if d.skins[s.id] == true then save.skins[s.id] = true end end
    end
    if type(d.skin) == "string" and save.skins[d.skin] then save.skin = d.skin end
    if d.reserva == "estrella" then save.reserva = "estrella" end   -- MaximotOS
    if type(d.retos) == "table" then for m = 1, 5 do save.retos[m] = d.retos[m] == true end end
    if type(d.niveles) == "table" then
        for i = 1, #NIVELES do
            local n = d.niveles[i]
            if type(n) == "table" then
                local s = save.niveles[i]
                s.hecho = n.hecho == true
                s.mejor = entero(n.mejor, 0, 99999, 0)
                s.secreto = n.secreto == true
                if type(n.gemas) == "table" then
                    for k = 1, 3 do s.gemas[k] = n.gemas[k] == true end
                end
            end
        end
    end
end

local function secretosTotales()   -- MaximotOS: salas secretas encontradas
    local n, total = 0, 0
    for i = 1, #NIVELES do
        -- if not NIVELES[i].jefe then total = total + 1; if save.niveles[i].secreto then n = n + 1 end end
        if SECRETOS_MUNDO.fin[i] then total = total + 1; if save.niveles[i].secreto then n = n + 1 end end
    end
    return n, total
end

local function gemasTotales()
    local n = 0
    for i = 1, #NIVELES do
        if not NIVELES[i].jefe then for k = 1, 3 do if save.niveles[i].gemas[k] then n = n + 1 end end end
    end
    return n
end

-- ------------------------------------------------------------------ estado del juego
local estado = "titulo"   -- titulo | mapa | jugando | pausa | completo | final | colores | ajustes
local menu = {titulo = 1, mapa = 1, colores = 1, ajustes = 1, pausa = 1, borrar = 0}
local j                    -- jugador
local cam = 0
local ents, parts, flot = {}, {}, {}
local run = {}
local evJ, evE = {}, {}
local entrada = {izq = false, der = false, saltar = false, saltoPulsado = false, correr = false}
local saltoPendiente = false

local function chocan(a, b)
    return a.x < b.x + b.w and a.x + a.w > b.x and a.y < b.y + b.h and a.y + a.h > b.y
end

local function chispazo(x, y, n, cols)
    cols = cols or ARCOIRIS
    for _ = 1, n do
        if #parts >= 220 then return end
        local a = rnd() * math.pi * 2
        local v = 20 + rnd() * 55
        parts[#parts + 1] = {x = x, y = y, vx = math.cos(a) * v, vy = math.sin(a) * v - 25,
            vida = 0.3 + rnd() * 0.4, col = cols[rnd(#cols)]}
    end
end

local function flotante(s, x, y, col)
    if #flot >= 20 then table.remove(flot, 1) end
    flot[#flot + 1] = {s = s, x = x, y = y, vida = 0.9, col = col or C.amarillo}
end

-- MaximotOS: enemigos mas rapidos (Maximo dijo que estaba muy facil) y cada nivel un poco mas que el anterior
-- MaximotOS (idea de Maximo): cada personaje tiene una habilidad especial
local HABILIDADES = {
    clasico  = {txt = "EQUILIBRADO"},
    fuego    = {txt = "LA LAVA NO LE HACE NADA", lava = true},
    menta    = {txt = "DOBLE SALTO SIEMPRE", doble = true},
    noche    = {txt = "VE DE NOCHE E IMAN CHICO", ve = true, iman = true},
    oro      = {txt = "CHISPAS DOBLES", oro = true},
    arcoiris = {txt = "SIEMPRE EMPIEZA CON ESCUDO", escudo = true},
    gato     = {txt = "SALTA MAS ALTO", salto = 1.18},
    alien    = {txt = "JETPACK CHIQUITO: MANTEN A", jet = 0.6},
    dino     = {txt = "CORRE MAS RAPIDO", vel = 1.22},
}
local function aplicarHabilidad(p)
    local h = HABILIDADES[save.skin] or HABILIDADES.clasico
    p.lava, p.dobleSiempre, p.ve, p.imanChico, p.oro = h.lava, h.doble, h.ve, h.iman, h.oro
    p.saltoX, p.velX = h.salto or 1, h.vel or 1
    p.jetMax, p.jetFuel = h.jet, h.jet
    if h.escudo then p.escudo = true end
end
-- y cada mundo tiene su power-up (sale de los bloques X, a veces en vez del doble salto)
local PODER_MUNDO = {"zapatos", "iman", "paraguas", "traje", "jetpack"}

local function rapidez() return 1.35 + 0.04 * ((nivel and nivel.indice or 1) - 1) end

local function crearEnemigo(e)
    local x, y = e.x, e.y
    local f = rapidez()
    if e.letra == "g" then
        -- return {tipo = "gota", x = x + 1, y = y + T - 6, w = 8, h = 6, vx = 0, vy = 0, dir = -1, vel = 18, pisable = true}
        return {tipo = "gota", x = x + 1, y = y + T - 6, w = 8, h = 6, vx = 0, vy = 0, dir = -1, vel = 18 * f, pisable = true}
    elseif e.letra == "e" then
        -- return {tipo = "erizo", x = x + 1, y = y + T - 7, w = 8, h = 7, vx = 0, vy = 0, dir = -1, vel = 22, pisable = false}
        return {tipo = "erizo", x = x + 1, y = y + T - 7, w = 8, h = 7, vx = 0, vy = 0, dir = -1, vel = 22 * f, pisable = false}
    elseif e.letra == "d" then
        return {tipo = "dron", x = x, y = y + 2, w = 9, h = 6, x0 = x, y0 = y + 2, t = rnd() * 6, pisable = true, rap = f}
    elseif e.letra == "r" then
        return {tipo = "rana", x = x + 1, y = y + T - 7, w = 8, h = 7, vx = 0, vy = 0, timer = 1 + rnd(), pisable = true}
    elseif e.letra == "f" then
        return {tipo = "fuego", x = x + 2, y = y + 2, w = 6, h = 6, vy = 0, y0 = y + 2, espera = 0.5 + rnd() * 1.5,
            oculto = true, pisable = false}
    elseif e.letra == "m" then
        -- MaximotOS: murcielago (en el espacio es un platillo): vuela en ochos
        return {tipo = "murcielago", x = x, y = y, w = 9, h = 6, x0 = x, y0 = y, t = rnd() * 6, pisable = true, rap = f}
    elseif e.letra == "V" then
        -- return {tipo = "jefe", x = x - 6, y = y + T - 16, w = 16, h = 16, vx = 0, vy = 0, hp = 3, fase = "intro",
        return {tipo = "jefe", x = x - 6, y = y + T - 16, w = 16, h = 16, vx = 0, vy = 0, hp = (nivel and nivel.def.hp) or 3, fase = "intro",
            timer = 2.2, inv = 0, dir = -1, subio = false}
    end
end

-- local function iniciarNivel(i)
local function iniciarNivel(i, def)   -- MaximotOS: def = nivel especial (RETO)
    -- nivel = armarNivel(i)
    nivel = armarNivel(i, def)
    atlasDe(nivel.mundo)
    local ini = nivel.inicio
    j = nuevoJugador(ini.x, ini.y)
    aplicarHabilidad(j)   -- MaximotOS
    nivel.respawn = {x = ini.x, y = ini.y}
    ents, parts, flot = {}, {}, {}
    for _, e in ipairs(nivel.enemigos) do ents[#ents + 1] = crearEnemigo(e) end
    run = {chispas = 0, gemas = {false, false, false}, caidas = 0, t = 0, pisados = 0}
    cam = 0
    saltoPendiente = false
    save.ultimo = i
    estado = "jugando"
    -- tocarMusica(nivel.def.jefe and "jefe" or MUNDOS[nivel.mundo].musica)
    tocarMusica((nivel.def.jefe or nivel.def.reto) and "jefe" or MUNDOS[nivel.mundo].musica)
    -- MaximotOS: en el ESPACIO hay menos gravedad (saltas mas alto y caes despacio)
    for k, v in pairs(FIS_BASE) do FIS[k] = v end   -- MaximotOS: fisica normal y luego el truco
    local gm = MUNDOS[nivel.mundo].gravedad or 1
    FIS.grav, FIS.caida = 900 * gm, 270 * math.sqrt(gm)
    local tr
    if def then tr = def.truco else tr = TRUCOS[i] end
    nivel.truco = tr
    run.trucoT = tr and 3.5 or 0
    run.vientoT = 0
    if tr == "hielo" then FIS.accSuelo = FIS_BASE.accSuelo * 0.35; FIS.fren = FIS_BASE.fren * 0.15
    elseif tr == "agua" then FIS.grav = FIS.grav * 0.55; FIS.caida = FIS.caida * 0.45; j.nadar = true
    elseif tr == "gigante" then FIS.salto = FIS_BASE.salto * 1.2; FIS.doble = FIS_BASE.doble * 1.15
    elseif tr == "rapido" then FIS.camina = FIS_BASE.camina * 1.3; FIS.corre = FIS_BASE.corre * 1.3 end
end

-- MaximotOS: la SALA SECRETA (se llega saltando el portal del final). Guarda chispas y gemas que ya llevabas.
local function entrarSalaSecreta()
    local i = nivel.indice
    nivel = armarNivel(i, {mundo = nivel.mundo, nombre = "SALA SECRETA", secreta = true,
        -- trozos = {"s_inicio", "s_sala", "s_sala2", "s_sala", "s_fin"}})
        trozos = ({{"s_inicio", "s_sala", "s_sala2", "s_sala", "s_fin"},
                   {"s_inicio", "s_torre", "s_cristales", "s_torre", "s_fin"},
                   {"s_inicio", "s_cristales", "s_sala2", "s_torre", "s_fin"},
                   {"s_inicio", "s_sala2", "s_torre", "s_cristales", "s_sala", "s_fin"}})[(i - 1) % 4 + 1]})
    local ini = nivel.inicio
    local poder, escudo = j.poder, j.escudo
    -- local im, za, es = j.iman, j.zapatos, j.estrella
    local guardo = {}
    for _, k in ipairs({"iman", "zapatos", "estrella", "paraguas", "trajeFuego", "jetT"}) do guardo[k] = j[k] end
    j = nuevoJugador(ini.x, ini.y)
    aplicarHabilidad(j)
    j.poder, j.escudo = poder, escudo or j.escudo
    -- j.iman, j.zapatos, j.estrella = im, za, es
    for k, v in pairs(guardo) do j[k] = v end
    nivel.respawn = {x = ini.x, y = ini.y}
    ents, parts, flot = {}, {}, {}
    cam = 0
    run.secreto = true
    run.chispas = run.chispas + 25
    sonar(SFX.poder)
    flotante("SALA SECRETA! +25", ini.x - 10, ini.y - 16, C.amarillo)
    chispazo(ini.x + 3, ini.y, 30)
end

-- MaximotOS: SALA DEL TESORO (a mitad del nivel). Al salir regresas a donde estabas.
local function entrarTesoro()
    local puerta = nivel.puertaTesoro
    nivel.puertaTesoro = nil
    run.volver = {nivel = nivel, ents = ents, x = puerta.x + 2 * T, y = j.y, cam = cam}
    nivel = armarNivel(run.volver.nivel.indice, {mundo = run.volver.nivel.mundo, nombre = "SALA DEL TESORO", volver = true,
        -- trozos = {"s_inicio", "t_tesoro", "s_fin"}})
        trozos = {"s_inicio", ({"t_tesoro", "t_tesoro2", "t_tesoro3", "t_tesoro4"})[(run.volver.nivel.indice - 1) % 4 + 1], "s_fin"}})
    local ini = nivel.inicio
    j.x, j.y, j.vx, j.vy = ini.x, ini.y, 0, 0
    nivel.respawn = {x = ini.x, y = ini.y}
    ents = {}
    if nivel.regalo then
        ents[1] = {tipo = "item", clase = "regalo", x = nivel.regalo.x, y = nivel.regalo.y, w = 8, h = 8, sale = 0, y0 = nivel.regalo.y, t = 0}
    end
    cam = 0
    sonar(SFX.poder)
    flotante("SALA DEL TESORO!", ini.x - 10, ini.y - 16, C.amarillo)
end

local function salirTesoro()
    local v = run.volver
    run.volver = nil
    nivel, ents, cam = v.nivel, v.ents, v.cam
    atlasDe(nivel.mundo)
    j.x, j.y, j.vx, j.vy = v.x, v.y, 0, 0
    sonar(SFX.antena)
end

local function usarReserva()
    if save.reserva ~= "estrella" or j.muerto then return end
    save.reserva = nil
    guardar()
    j.estrella = 10
    sonar(SFX.poder)
    flotante("ESTRELLA!", j.x - 14, j.y - 10, C.amarillo)
    chispazo(j.x + 3, j.y + 4, 25)
end

local function reaparecer()
    j.x, j.y = nivel.respawn.x, nivel.respawn.y
    j.vx, j.vy = 0, 0
    j.muerto = nil
    j.inv = 1.5
    j.poder, j.escudo = nil, false
    j.iman, j.zapatos, j.estrella = 0, 0, 0   -- MaximotOS
    j.paraguas, j.trajeFuego, j.jetT = 0, 0, 0
    aplicarHabilidad(j)
    j.suelo, j.cortado = false, true
    -- MaximotOS (idea de Maximo): si te caes muchas veces te llega una AYUDA
    if run.caidas >= 3 and run.caidas % 3 == 0 then
        j.escudo, j.poder = true, "propulsor"
        if run.caidas >= 6 then j.estrella = 6 end
        flotante("AYUDA: ESCUDO Y DOBLE SALTO!", math.max(cam + 2, j.x - 50), j.y - 14, C.verde)
        sonar(SFX.poder)
    end
end

local function morir()
    if j.muerto then return end
    j.muerto = 1.1
    j.vx, j.vy = 0, -230
    run.caidas = run.caidas + 1
    sonar(SFX.muerte)
    chispazo(j.x + 3, j.y + 4, 14)
end

-- golpe de un enemigo o pinchos: primero se pierde el escudo, luego el poder, luego la vida
local function danar()
    if j.muerto or j.inv > 0 then return end
    if (j.estrella or 0) > 0 then return end   -- MaximotOS: la estrella te protege
    if j.escudo then
        j.escudo = false; j.inv = 1.5; sonar(SFX.danio); chispazo(j.x + 3, j.y + 4, 8, {C.cian, C.blanco})
    elseif j.poder then
        j.poder = nil; j.inv = 1.5; sonar(SFX.danio); chispazo(j.x + 3, j.y + 4, 8, {C.gris, C.blanco})
    else
        morir()
    end
end

local function completarNivel()
    -- MaximotOS: NIVEL RETO superado
    if nivel.def.reto then
        save.retos = save.retos or {}
        save.retos[nivel.mundo] = true
        save.chispas = save.chispas + run.chispas + 100
        run.retoOK = true
        guardar()
        sonar(SFX.nivel)
        finEspera = 0.8
        estado = "completo"
        tocarMusica("titulo")
        run.finalT = 0
        return
    end
    local i = nivel.indice
    local s = save.niveles[i]
    s.hecho = true
    for k = 1, 3 do if run.gemas[k] then s.gemas[k] = true end end
    s.mejor = math.max(s.mejor, run.chispas)
    if run.secreto then s.secreto = true end   -- MaximotOS
    save.chispas = save.chispas + run.chispas
    save.abierto = math.max(save.abierto, math.min(#NIVELES, i + 1))
    if i < #NIVELES then save.ultimo = i + 1 end
    if nivel.def.jefe then save.terminado = true end
    guardar()
    sonar(SFX.nivel)
    finEspera = 0.8
    estado = nivel.def.jefe and "final" or "completo"
    tocarMusica(nivel.def.jefe and "titulo" or nil)
    run.finalT = 0
end

local function golpearBloque(c, r)
    local ch = nivel.mapa[r] and nivel.mapa[r][c]
    local x, y = (c - 1) * T, (r - 1) * T
    if ch == "C" or ch == "H" then
        nivel.mapa[r][c] = "c"
        run.chispas = run.chispas + 1
        sonar(SFX.chispa)
        flotante("+1", x + 2, y - 6)
        chispazo(x + 5, y, 5, {C.amarillo, C.blanco})
    elseif ch == "W" then   -- MaximotOS: bloque invisible con DOBLE SALTO (para llegar al tesoro)
        nivel.mapa[r][c] = "c"
        sonar(SFX.poder)
        ents[#ents + 1] = {tipo = "item", clase = "propulsor", x = x + 1, y = y - 1, w = 8, h = 8, sale = 0.5, y0 = y - 9, t = 0}
        chispazo(x + 5, y + 5, 12)
    elseif ch == "Q" then   -- MaximotOS: bloque invisible -> puerta al tesoro
        nivel.mapa[r][c] = "c"
        sonar(SFX.poder)
        -- nivel.puertaTesoro = {x = x + 3 * T, y = y + 2 * T, w = T, h = 2 * T}
        local alto = (nivel.qs and nivel.qs[1] and nivel.qs[1].alto) or 4
        nivel.puertaTesoro = {x = x + 3 * T, y = y + (alto - 2) * T, w = T, h = 2 * T}   -- un poco a la derecha, para que tu decidas entrar
        flotante("UNA PUERTA SECRETA!", x - 34, y - 8, C.amarillo)
        chispazo(x + 5, y + 5, 20)
    elseif ch == "X" or ch == "Y" then
        nivel.mapa[r][c] = "c"
        sonar(SFX.poder)
        -- ents[#ents + 1] = {tipo = "item", clase = (ch == "X") and "propulsor" or "escudo",
        --     x = x + 1, y = y - 1, w = 8, h = 8, sale = 0.5, y0 = y - 9, t = 0}
        -- MaximotOS: ahora hay 5 power-ups; cada bloque da uno al azar
        local clase
        -- if ch == "X" then clase = ({"propulsor", "iman", "zapatos"})[rnd(3)]
        if ch == "X" then clase = (rnd() < 0.5) and "propulsor" or PODER_MUNDO[nivel.mundo]
        else clase = (rnd() < 0.6) and "escudo" or "estrella" end
        ents[#ents + 1] = {tipo = "item", clase = clase,
            x = x + 1, y = y - 1, w = 8, h = 8, sale = 0.5, y0 = y - 9, t = 0}
    else
        sonar(SFX.golpe)
    end
    -- lo que estaba parado arriba del bloque sale volando
    for _, e in ipairs(ents) do
        if e.pisable and not e.muerto and e.tipo ~= "dron" and e.x < x + T and e.x + e.w > x
            and math.abs((e.y + e.h) - y) < 2 then
            e.muerto = true
            run.pisados = run.pisados + 1
            chispazo(e.x + 4, e.y + 3, 8)
        end
    end
end

local function recogerTiles()
    local c1, c2 = math.floor(j.x / T) + 1, math.floor((j.x + j.w - 0.01) / T) + 1
    local r1, r2 = math.floor(j.y / T) + 1, math.floor((j.y + j.h - 0.01) / T) + 1
    for r = math.max(1, r1), math.min(FILAS, r2) do
        for c = math.max(1, c1), math.min(nivel.ancho, c2) do
            local ch = nivel.mapa[r][c]
            if ch == "o" then
                nivel.mapa[r][c] = "."
                -- run.chispas = run.chispas + 1
                run.chispas = run.chispas + (j.oro and 2 or 1)   -- MaximotOS: ORO junta doble
                sonar(SFX.chispa)
                chispazo((c - 1) * T + 5, (r - 1) * T + 5, 3, {C.amarillo, C.blanco})
            elseif ch == "G" then
                nivel.mapa[r][c] = "."
                local k = nivel.gemaEn[r * 1000 + c]
                if k then run.gemas[k] = true end
                sonar(SFX.gema)
                flotante("GEMA!", (c - 1) * T - 6, (r - 1) * T - 4, C.cian)
                chispazo((c - 1) * T + 5, (r - 1) * T + 5, 12, {C.cian, C.blanco, C.azul})
            end
        end
    end
end

local function actualizarJefe(e, dt)
    if e.fase == "muere" then
        e.timer = e.timer - dt
        if rnd() < 0.3 then chispazo(e.x + rnd(0, 16), e.y + rnd(0, 16), 4) end
        temblor = 0.1
        if e.timer <= 0 then
            e.muerto = true
            -- nivel.portal = {x = 9 * T, y = 15 * T, w = T, h = 2 * T}
            nivel.portal = {x = nivel.portalJefeX or 9 * T, y = 15 * T, w = T, h = 2 * T}
            chispazo(e.x + 8, e.y + 8, 40)
            sonar(SFX.poder)
        end
        return
    end
    e.inv = math.max(0, e.inv - dt)
    local enojo = 3 - e.hp
    if e.fase == "intro" then
        e.vx = 0
        e.timer = e.timer - dt
        if e.timer <= 0 then e.fase = "camina"; e.timer = 1.2 end
    elseif e.fase == "camina" then
        e.dir = (j.x + 3 < e.x + 8) and -1 or 1
        e.vx = e.dir * (26 + enojo * 14)
        e.timer = e.timer - dt
        if e.timer <= 0 then e.fase = "prepara"; e.timer = 0.45 - enojo * 0.08 end
    elseif e.fase == "prepara" then
        e.vx = 0
        e.timer = e.timer - dt
        if e.timer <= 0 then
            e.fase = "salta"; e.vy = -360; e.subio = false
            e.vx = math.max(-95, math.min(95, (j.x - e.x) * 0.9))
        end
    elseif e.fase == "aturdido" then
        e.vx = 0
        e.timer = e.timer - dt
        if e.timer <= 0 then e.fase = "camina"; e.timer = 1.6 - enojo * 0.3 end
    end
    e.vy = math.min(FIS.caida * 1.5, e.vy + FIS.grav * dt)
    moverCuerpo(e, dt, evE, true)
    if e.vy < 0 or not evE.suelo then e.subio = true end
    if e.fase == "salta" and evE.suelo and e.subio then
        -- al caer manda dos ondas por el piso: hay que saltarlas
        e.fase = "aturdido"; e.timer = 1.1 - enojo * 0.2
        temblor = 0.3
        sonar(SFX.onda)
        local vel = 80 + enojo * 18
        for _, d in ipairs({-1, 1}) do
            ents[#ents + 1] = {tipo = "onda", x = e.x + 4 + d * 10, y = e.y + e.h - 6, w = 8, h = 6, vx = d * vel}
        end
    end
end

local function actualizarEnemigo(e, dt)
    if e.tipo == "meteoro" then   -- MaximotOS: cae y se rompe contra el piso
        e.vy = math.min(140, e.vy + 160 * dt)
        e.y = e.y + e.vy * dt
        if e.y > FILAS * T or (e.y > 3 * T + 1 and hayColision(e.x, e.y, e.w, e.h)) then
            e.muerto = true
            chispazo(e.x + 3, e.y + 3, 6, {C.naranja, C.amarillo})
        end
        return
    end
    if e.tipo == "gota" or e.tipo == "erizo" then
        e.vx = e.dir * e.vel
        e.vy = math.min(FIS.caida, e.vy + FIS.grav * dt)
        moverCuerpo(e, dt, evE)
        if evE.pared then e.dir = -e.dir end
        if evE.suelo then
            -- en la orilla se da la vuelta (no se tira a los hoyos)
            local frente = (e.dir > 0) and (e.x + e.w + 1) or (e.x - 1)
            local ch = tileEn(math.floor(frente / T) + 1, math.floor((e.y + e.h + 1) / T) + 1)
            if not (esSolido(ch) or ch == "=") then e.dir = -e.dir end
        end
        e.t = (e.t or 0) + dt
    elseif e.tipo == "rana" then
        e.vy = math.min(FIS.caida, e.vy + FIS.grav * dt)
        if e.suelo then
            e.vx = 0
            e.timer = e.timer - dt
            if e.timer <= 0 then
                e.vy = -230
                e.vx = ((j.x < e.x) and -1 or 1) * 40
                -- e.timer = 1.3 + rnd() * 0.7
                e.timer = (1.3 + rnd() * 0.7) / rapidez()   -- MaximotOS: saltan mas seguido
            end
        end
        moverCuerpo(e, dt, evE)
        e.suelo = evE.suelo
    elseif e.tipo == "dron" then
        -- e.t = e.t + dt
        e.t = e.t + dt * (e.rap or 1)   -- MaximotOS: drones mas rapidos
        e.x = e.x0 + math.sin(e.t * 1.3) * 28
        e.y = e.y0 + math.sin(e.t * 2.6) * 3
    elseif e.tipo == "murcielago" then
        e.t = e.t + dt * (e.rap or 1)
        e.x = e.x0 + math.sin(e.t * 1.1) * 34
        e.y = e.y0 + math.sin(e.t * 2.2) * 14
    elseif e.tipo == "fuego" then
        if e.espera > 0 then
            e.espera = e.espera - dt
            e.oculto = true
            if e.espera <= 0 then e.vy = -330; e.oculto = false end
        else
            e.vy = e.vy + FIS.grav * dt
            e.y = e.y + e.vy * dt
            -- if e.vy > 0 and e.y >= e.y0 then e.y = e.y0; e.espera = 1.6; e.oculto = true end
            if e.vy > 0 and e.y >= e.y0 then e.y = e.y0; e.espera = 1.6 / rapidez(); e.oculto = true end
        end
    elseif e.tipo == "item" then
        e.t = e.t + dt
        if e.sale > 0 then
            e.sale = e.sale - dt
            e.y = e.y - 18 * dt
        else
            e.y = e.y0 + math.sin(e.t * 4) * 1.5
        end
    elseif e.tipo == "onda" then
        e.x = e.x + e.vx * dt
        local frente = (e.vx > 0) and (e.x + e.w) or e.x
        if esSolido(tileEn(math.floor(frente / T) + 1, math.floor((e.y + 2) / T) + 1)) then e.muerto = true end
    elseif e.tipo == "jefe" then
        actualizarJefe(e, dt)
    end
    if e.y > FILAS * T + 20 then e.muerto = true end
end

local function tocarEnemigo(e, dt)
    if e.muerto or e.oculto then return end
    if not chocan(j, e) then return end
    if e.tipo == "item" then
        -- if e.clase == "propulsor" then j.poder = "propulsor" else j.escudo = true end
        -- flotante((e.clase == "propulsor") and "DOBLE SALTO!" or "ESCUDO!", e.x - 20, e.y - 8, C.cian)
        local txt
        if e.clase == "propulsor" then j.poder = "propulsor"; txt = "DOBLE SALTO!"
        elseif e.clase == "escudo" then j.escudo = true; txt = "ESCUDO!"
        elseif e.clase == "iman" then j.iman = 15; txt = "IMAN!"
        elseif e.clase == "zapatos" then j.zapatos = 15; txt = "SUPER ZAPATOS!"
        elseif e.clase == "estrella" then j.estrella = 8; txt = "ESTRELLA!"
        elseif e.clase == "paraguas" then j.paraguas = 20; txt = "PARAGUAS: MANTEN A Y PLANEAS"
        elseif e.clase == "traje" then j.trajeFuego = 20; txt = "TRAJE DE FUEGO: LA LAVA NO QUEMA"
        elseif e.clase == "jetpack" then j.jetT = 12; txt = "JETPACK: MANTEN A Y VUELAS"
        elseif e.clase == "regalo" then   -- MaximotOS: se guarda para usarla una vez (L o R)
            save.reserva = "estrella"; guardar(); txt = "ESTRELLA GUARDADA! USALA CON L O R"
            e.x = e.x + 40
        end
        e.muerto = true
        sonar(SFX.poder)
        flotante(txt, e.x - 20, e.y - 8, (e.clase == "estrella") and C.amarillo or C.cian)
        return
    end
    -- MaximotOS: el fuego de la lava no lastima con TRAJE DE FUEGO o con el personaje FUEGO
    if e.tipo == "fuego" and (j.lava or (j.trajeFuego or 0) > 0) then return end
    -- MaximotOS: con ESTRELLA tocas a los enemigos y salen volando (al jefe hay que pisarlo igual)
    if (j.estrella or 0) > 0 and e.tipo ~= "jefe" then
        e.muerto = true
        run.pisados = run.pisados + 1
        sonar(SFX.pisar)
        chispazo(e.x + 4, e.y + 3, 10)
        return
    end
    local cae = j.vy > 0 and (j.y + j.h - j.vy * dt) <= e.y + 5
    if e.tipo == "jefe" then
        -- mientras parpadea (recien golpeado) no hace dano: asi el rebote nunca te lastima
        if e.fase == "muere" or e.fase == "intro" or e.inv > 0 then return end
        if cae then
            j.y = e.y - j.h
            j.vy = -320; j.cortado = not entrada.saltar
            do
                e.hp = e.hp - 1
                e.inv = 1.0
                temblor = 0.25
                sonar(SFX.jefe)
                chispazo(e.x + 8, e.y, 12, {C.amarillo, C.blanco})
                if e.hp <= 0 then
                    e.fase = "muere"; e.timer = 2.2
                    for _, o in ipairs(ents) do if o.tipo == "onda" then o.muerto = true end end
                else
                    e.fase = "salta"; e.vy = -300; e.subio = false
                    e.vx = (e.x + 8 < W / 2) and 80 or -80
                end
            end
        else
            danar()
        end
        return
    end
    if e.pisable and cae then
        e.muerto = true
        run.pisados = run.pisados + 1
        -- rebote: mas alto si mantienes A
        j.vy = entrada.saltar and -300 or -210
        j.cortado = not entrada.saltar
        sonar(SFX.pisar)
        chispazo(e.x + 4, e.y + 3, 8)
    else
        danar()
    end
end

local function actualizarJuego(dt)
    run.t = run.t + dt
    -- particulas y textos
    for i = #parts, 1, -1 do
        local p = parts[i]
        p.vida = p.vida - dt
        p.x = p.x + p.vx * dt; p.y = p.y + p.vy * dt; p.vy = p.vy + 150 * dt
        if p.vida <= 0 then parts[i] = parts[#parts]; parts[#parts] = nil end
    end
    for i = #flot, 1, -1 do
        local f = flot[i]
        f.vida = f.vida - dt; f.y = f.y - 18 * dt
        if f.vida <= 0 then table.remove(flot, i) end
    end
    if j.muerto then
        j.muerto = j.muerto - dt
        j.vy = j.vy + FIS.grav * dt
        j.y = j.y + j.vy * dt
        if j.muerto <= 0 then reaparecer() end
        return
    end
    entrada.saltoPulsado = saltoPendiente
    saltoPendiente = false
    local ev = pasoJugador(j, entrada, dt, evJ)
    if ev.salto == "normal" then sonar(SFX.salto)
    elseif ev.salto == "doble" then sonar(SFX.doble); chispazo(j.x + 3, j.y + j.h, 6, {C.cian, C.blanco}) end
    if ev.resorte then sonar(SFX.resorte) end
    if ev.techoC then golpearBloque(ev.techoC, ev.techoR) end
    j.inv = math.max(0, j.inv - dt)
    -- MaximotOS: TRUCOS del nivel
    run.trucoT = math.max(0, (run.trucoT or 0) - dt)
    if nivel.truco == "viento" then   -- rafagas: 4 seg soplando, 1.5 seg calma, cambia de lado
        run.vientoT = (run.vientoT or 0) + dt
        local fase = run.vientoT % 11
        local dir = (fase < 4) and 1 or ((fase >= 5.5 and fase < 9.5) and -1 or 0)
        nivel.vientoDir = dir
        local dx = dir * 34 * dt
        if dx ~= 0 and not hayColision(j.x + dx, j.y, j.w, j.h) then j.x = j.x + dx end
    end
    if nivel.def.meteoros then   -- MaximotOS: NIVEL RETO: caen meteoritos cerca de ti
        run.metT = (run.metT or 1.5) - dt
        if run.metT <= 0 then
            run.metT = 0.9 + rnd() * 0.9
            local y0 = MUNDOS[nivel.mundo].techo and 3 * T or -8
            ents[#ents + 1] = {tipo = "meteoro", x = j.x + rnd(-50, 90), y = y0, w = 6, h = 6, vy = 30, pisable = false}
        end
    end
    if nivel.truco == "cae" then   -- las plataformas = se caen poquito despues de pisarlas
        nivel.cae = nivel.cae or {}
        if j.suelo then
            local c, r = math.floor((j.x + 3) / T) + 1, math.floor((j.y + j.h + 1) / T) + 1
            if tileEn(c, r) == "=" and not nivel.cae[r * 1000 + c] then
                for cc = c - 2, c + 2 do   -- toda la plataforma de ese lado
                    if tileEn(cc, r) == "=" then nivel.cae[r * 1000 + cc] = {r = r, c = cc, t = 0.6, caido = false} end
                end
            end
        end
        for k, b in pairs(nivel.cae) do
            b.t = b.t - dt
            if not b.caido then
                if rnd() < 0.15 then chispazo((b.c - 1) * T + rnd(0, 9), (b.r - 1) * T + 2, 1, {C.marron, C.gris}) end
                if b.t <= 0 then b.caido = true; b.t = 3; nivel.mapa[b.r][b.c] = "."; chispazo((b.c - 1) * T + 5, (b.r - 1) * T + 3, 4, {C.marron, C.gris}) end
            elseif b.t <= 0 then
                nivel.mapa[b.r][b.c] = "="; nivel.cae[k] = nil
            end
        end
    end
    -- MaximotOS: los power-ups con tiempo
    j.iman = math.max(0, (j.iman or 0) - dt)
    j.zapatos = math.max(0, (j.zapatos or 0) - dt)
    j.estrella = math.max(0, (j.estrella or 0) - dt)
    j.paraguas = math.max(0, (j.paraguas or 0) - dt)
    j.trajeFuego = math.max(0, (j.trajeFuego or 0) - dt)
    j.jetT = math.max(0, (j.jetT or 0) - dt)
    if j.estrella > 0 and rnd() < 0.5 then chispazo(j.x + 3, j.y + 4, 1) end
    -- if j.iman > 0 then   -- el IMAN jala las chispas cercanas
    local rad = (j.iman > 0) and 4 or (j.imanChico and 2 or 0)   -- el personaje NOCHE tiene un iman chico
    if rad > 0 then   -- el IMAN jala las chispas cercanas
        local jc, jr = math.floor((j.x + 3) / T) + 1, math.floor((j.y + 4) / T) + 1
        for r = math.max(1, jr - rad), math.min(FILAS, jr + rad) do
            for c = math.max(1, jc - rad), math.min(nivel.ancho, jc + rad) do
                if nivel.mapa[r][c] == "o" then
                    nivel.mapa[r][c] = "."
                    run.chispas = run.chispas + (j.oro and 2 or 1)
                    sonar(SFX.chispa)
                    chispazo((c - 1) * T + 5, (r - 1) * T + 5, 3, {C.amarillo, C.blanco})
                end
            end
        end
    end
    if ev.cayo then morir(); return end
    if ev.peligro then
        local c, r = math.floor((j.x + 3) / T) + 1, math.floor((j.y + j.h - 1) / T) + 1
        -- if tileEn(c, r) == "~" or tileEn(c, r + 1) == "~" then morir() else danar() end
        if tileEn(c, r) == "~" or tileEn(c, r + 1) == "~" then
            if j.lava or (j.trajeFuego or 0) > 0 then   -- MaximotOS: rebotas en la lava
                j.vy = -300; j.cortado = true; sonar(SFX.resorte)
                chispazo(j.x + 3, j.y + j.h, 6, {C.naranja, C.amarillo})
            else morir() end
        else danar() end
        if j.muerto then return end
    end
    recogerTiles()
    -- antenas
    for _, k in ipairs(nivel.checks) do
        if not k.activo and j.x + j.w > k.x and j.x < k.x + T then
            k.activo = true
            nivel.respawn = {x = k.x + 2, y = k.y + T - 9}
            sonar(SFX.antena)
            flotante("GUARDADO", k.x - 12, k.y - 14, C.verde)
            chispazo(k.x + 5, k.y - 10, 10, {C.verde, C.blanco})
        end
    end
    -- enemigos: solo los cercanos se mueven
    for _, e in ipairs(ents) do
        if not e.muerto and math.abs(e.x - (cam + W / 2)) < W then
            actualizarEnemigo(e, dt)
            tocarEnemigo(e, dt)
        end
    end
    for i = #ents, 1, -1 do if ents[i].muerto then table.remove(ents, i) end end
    if j.muerto then return end
    -- portal de salida
    -- if nivel.portal and chocan(j, nivel.portal) then completarNivel(); return end
    if nivel.portal and chocan(j, nivel.portal) then
        if nivel.def.volver then salirTesoro() else completarNivel() end
        return
    end
    if nivel.puertaTesoro and chocan(j, nivel.puertaTesoro) then entrarTesoro(); return end
    -- brillito junto a los bloques invisibles (pista chiquita)
    for _, q in ipairs(nivel.qs or {}) do
        if q.pista and (nivel.mapa[q.r][q.c] == "Q" or nivel.mapa[q.r][q.c] == "W") and math.abs(j.x - q.x) < 50 and rnd() < 0.02 then chispazo(q.x + 5, q.y + 5, 1, {C.blanco}) end
    end
    if nivel.puertaSecreta and chocan(j, nivel.puertaSecreta) then entrarSalaSecreta(); return end
    -- camara
    local meta = j.x + 3 - W / 2 + j.mira * 14
    cam = cam + (meta - cam) * math.min(1, dt * 6)
    cam = math.max(0, math.min(nivel.ancho * T - W, cam))
end

-- ------------------------------------------------------------------ menus y controles
local ultimo = {}
local mapaNodos = {}
for i = 1, #NIVELES do
    local k = (i - 1) % 4 + 1
    mapaNodos[i] = {x = 28 + (k - 1) * 48, y = (k % 2 == 1) and 72 or 100}
end

local function mundoDe(i) return NIVELES[i].mundo end

-- MaximotOS (idea de Maximo): NIVEL RETO de cada mundo (se abre al terminar todos sus niveles)
local function retoAbierto(m)
    for i, d in ipairs(NIVELES) do if d.mundo == m and not save.niveles[i].hecho then return false end end
    return true
end

local function iniciarReto(m)
    local lista, ult = {}, 1
    for i, d in ipairs(NIVELES) do
        if d.mundo == m and not d.jefe then
            ult = i
            for _, tz in ipairs(d.trozos) do
                if tz ~= "inicio" and tz ~= "fin" and tz ~= "check" and tz ~= "secreto" then lista[#lista + 1] = tz end
            end
        end
    end
    local tr = {"inicio"}
    local desde = math.max(1, #lista - 8)   -- los trozos mas dificiles del mundo
    for k = desde, #lista do
        tr[#tr + 1] = lista[k]
        if k == desde + 4 then tr[#tr + 1] = "check" end
    end
    tr[#tr + 1] = "check"
    tr[#tr + 1] = "arena_reto"
    iniciarNivel(ult, {mundo = m, nombre = "RETO " .. MUNDOS[m].nombre, reto = true, hp = math.min(5, 1 + m),
        truco = TRUCO_RETO[m] or "viento", meteoros = true, trozos = tr})
end

local function moverMapa(d)
    local n = math.max(1, math.min(save.abierto, menu.mapa + d))
    if n ~= menu.mapa then menu.mapa = n; sonar(SFX.menu) end
end

local function accionSkin()
    local s = SKINS[menu.colores]
    if save.skins[s.id] then
        save.skin = s.id; sonar(SFX.menu); guardar()
    elseif s.gemas then
        if gemasTotales() >= s.gemas then
            save.skins[s.id] = true; save.skin = s.id; sonar(SFX.compra); guardar()
        else
            sonar(SFX.golpe)
        end
    elseif save.chispas >= s.costo then
        save.chispas = save.chispas - s.costo
        save.skins[s.id] = true; save.skin = s.id
        sonar(SFX.compra); guardar()
    else
        sonar(SFX.golpe)
    end
end

local TITULO_OPS = {"JUGAR", "COLORES", "AJUSTES", "SALIR"}
local AJUSTES_OPS = {"SONIDO", "BORRAR PROGRESO", "VOLVER"}
local PAUSA_OPS = {"SEGUIR", "REINICIAR NIVEL", "SALIR AL MAPA"}

local function accion(a)
    if ultimo[a] and tiempo - ultimo[a] < 0.05 then return end   -- el mismo boton por dos lados
    ultimo[a] = tiempo
    if estado == "jugando" then
        if a == "aceptar" then saltoPendiente = true
        elseif a == "tabIzq" or a == "tabDer" then usarReserva()   -- MaximotOS: L o R usa la estrella guardada
        elseif a == "start" then estado = "pausa"; menu.pausa = 1; sonar(SFX.menu) end
    elseif estado == "titulo" then
        if a == "arriba" then menu.titulo = (menu.titulo - 2) % #TITULO_OPS + 1; sonar(SFX.menu)
        elseif a == "abajo" then menu.titulo = menu.titulo % #TITULO_OPS + 1; sonar(SFX.menu)
        elseif a == "aceptar" or a == "start" then
            local op = TITULO_OPS[menu.titulo]
            sonar(SFX.menu)
            if op == "JUGAR" then estado = "mapa"; menu.mapa = math.min(save.ultimo, save.abierto)
            elseif op == "COLORES" then estado = "colores"
            elseif op == "AJUSTES" then estado = "ajustes"; menu.borrar = 0
            elseif op == "SALIR" then love.event.quit() end
        end
    elseif estado == "mapa" then
        if a == "der" or a == "abajo" then moverMapa(1)
        elseif a == "izq" or a == "arriba" then moverMapa(-1)
        elseif a == "reto" then   -- MaximotOS
            local m = mundoDe(menu.mapa)
            if retoAbierto(m) then sonar(SFX.menu); iniciarReto(m) else sonar(SFX.golpe) end
        elseif a == "tabDer" then
            -- local m = math.min(3, mundoDe(menu.mapa) + 1)
            local m = math.min(NIVELES[#NIVELES].mundo, mundoDe(menu.mapa) + 1)   -- MaximotOS: ahora hay 5 mundos
            moverMapa((m - 1) * 4 + 1 - menu.mapa)
        elseif a == "tabIzq" then
            local m = math.max(1, mundoDe(menu.mapa) - 1)
            moverMapa((m - 1) * 4 + 1 - menu.mapa)
        elseif a == "aceptar" or a == "start" then
            if menu.mapa <= save.abierto then sonar(SFX.menu); iniciarNivel(menu.mapa) end
        elseif a == "atras" then estado = "titulo"; sonar(SFX.menu) end
    elseif estado == "pausa" then
        if a == "arriba" then menu.pausa = (menu.pausa - 2) % #PAUSA_OPS + 1; sonar(SFX.menu)
        elseif a == "abajo" then menu.pausa = menu.pausa % #PAUSA_OPS + 1; sonar(SFX.menu)
        elseif a == "start" or a == "atras" then estado = "jugando"
        elseif a == "aceptar" then
            local op = PAUSA_OPS[menu.pausa]
            if op == "SEGUIR" then estado = "jugando"
            elseif op == "REINICIAR NIVEL" then iniciarNivel(nivel.indice)
            else estado = "mapa"; menu.mapa = nivel.indice; tocarMusica("titulo"); guardar() end
        end
    elseif estado == "completo" then
        if finEspera > 0 then return end
        if a == "aceptar" or a == "start" then
            estado = "mapa"; menu.mapa = math.min(save.abierto, nivel.indice + 1)
            tocarMusica("titulo")
        end
    elseif estado == "final" then
        if run.finalT < 2.5 then return end
        -- if a == "aceptar" or a == "start" then estado = "mapa"; menu.mapa = #NIVELES end
        if a == "aceptar" or a == "start" then estado = "mapa"; menu.mapa = math.min(save.abierto, #NIVELES) end
    elseif estado == "colores" then
        local k = menu.colores
        if a == "der" then menu.colores = k % #SKINS + 1; sonar(SFX.menu)
        elseif a == "izq" then menu.colores = (k - 2) % #SKINS + 1; sonar(SFX.menu)
        elseif a == "abajo" then menu.colores = (k + 2) % #SKINS + 1; sonar(SFX.menu)
        elseif a == "arriba" then menu.colores = (k - 4) % #SKINS + 1; sonar(SFX.menu)
        elseif a == "aceptar" then accionSkin()
        elseif a == "atras" or a == "start" then estado = "titulo"; sonar(SFX.menu) end
    elseif estado == "ajustes" then
        if a == "arriba" then menu.ajustes = (menu.ajustes - 2) % #AJUSTES_OPS + 1; menu.borrar = 0; sonar(SFX.menu)
        elseif a == "abajo" then menu.ajustes = menu.ajustes % #AJUSTES_OPS + 1; menu.borrar = 0; sonar(SFX.menu)
        elseif a == "atras" or a == "start" then estado = "titulo"; sonar(SFX.menu)
        elseif a == "aceptar" or a == "izq" or a == "der" then
            local op = AJUSTES_OPS[menu.ajustes]
            if op == "SONIDO" then
                save.sonido = not save.sonido
                love.audio.setVolume(save.sonido and 1 or 0)
                guardar(); sonar(SFX.menu)
            elseif op == "BORRAR PROGRESO" and a == "aceptar" then
                menu.borrar = menu.borrar + 1
                sonar(SFX.golpe)
                if menu.borrar >= 3 then
                    local sonido = save.sonido
                    save = porDefecto(); save.sonido = sonido
                    guardar(); menu.borrar = 0
                    flotante("PROGRESO BORRADO", 50, 120, C.rojo)
                end
            elseif op == "VOLVER" and a == "aceptar" then estado = "titulo" end
        end
    end
end

function love.keypressed(k)
    if (k == "w" or k == "up") and estado == "jugando" then accion("aceptar")   -- W tambien salta
    elseif k == "up" or k == "w" then accion("arriba")
    elseif k == "down" or k == "s" then accion("abajo")
    elseif k == "left" or k == "a" then accion("izq")
    elseif k == "right" or k == "d" then accion("der")
    elseif k == "z" or k == "space" or k == "j" then accion("aceptar")
    elseif k == "x" or k == "backspace" then if estado ~= "jugando" then accion("atras") end
    elseif k == "r" or k == "c" then accion("reto")   -- MaximotOS
    elseif k == "q" then accion("tabIzq")
    elseif k == "e" then accion("tabDer")
    elseif k == "return" or k == "kpenter" then accion("start")
    elseif k == "escape" then
        if estado == "jugando" then accion("start") else accion("atras") end
    end
end

function love.gamepadpressed(js, b)
    if b == "dpup" then accion("arriba")
    elseif b == "dpdown" then accion("abajo")
    elseif b == "dpleft" then accion("izq")
    elseif b == "dpright" then accion("der")
    elseif b == "a" then accion("aceptar")
    elseif b == "b" then if estado ~= "jugando" then accion("atras") end
    elseif b == "x" or b == "y" then accion("reto")   -- MaximotOS
    elseif b == "leftshoulder" then accion("tabIzq")
    elseif b == "rightshoulder" then accion("tabDer")
    elseif b == "start" then
        if js:isGamepadDown("back") then love.event.quit() else accion("start") end
    end
end

-- botones mantenidos para jugar (teclado o control, cualquiera de los dos)
local function leerEntrada()
    local kb = love.keyboard.isDown
    local izq, der = kb("left", "a"), kb("right", "d")
    local saltar = kb("z", "space", "w", "up", "j")
    local correr = kb("x", "lshift", "rshift", "k")
    for _, js in ipairs(love.joystick.getJoysticks()) do
        if js:isGamepad() then
            local ax = js:getGamepadAxis("leftx")
            izq = izq or js:isGamepadDown("dpleft") or ax < -0.4
            der = der or js:isGamepadDown("dpright") or ax > 0.4
            saltar = saltar or js:isGamepadDown("a")
            correr = correr or js:isGamepadDown("b") or js:isGamepadDown("y")
        end
    end
    entrada.izq, entrada.der, entrada.saltar, entrada.correr = izq, der, saltar, correr
end

-- stick en menus y repetir al mantener una direccion
local stickListo = true
local function stickMenus()
    if estado == "jugando" then return end
    for _, js in ipairs(love.joystick.getJoysticks()) do
        if js:isGamepad() then
            local ax, ay = js:getGamepadAxis("leftx"), js:getGamepadAxis("lefty")
            if math.abs(ax) < 0.3 and math.abs(ay) < 0.3 then
                stickListo = true
            elseif stickListo then
                stickListo = false
                if math.abs(ay) > math.abs(ax) then accion(ay < 0 and "arriba" or "abajo")
                else accion(ax < 0 and "izq" or "der") end
            end
        end
    end
end

local rep = {dir = nil, t = 0}
local function direccionMantenida()
    local kb = love.keyboard.isDown
    if kb("up", "w") then return "arriba" elseif kb("down", "s") then return "abajo"
    elseif kb("left", "a") then return "izq" elseif kb("right", "d") then return "der" end
    for _, js in ipairs(love.joystick.getJoysticks()) do
        if js:isGamepad() then
            local ax, ay = js:getGamepadAxis("leftx"), js:getGamepadAxis("lefty")
            if js:isGamepadDown("dpup") or ay < -0.6 then return "arriba"
            elseif js:isGamepadDown("dpdown") or ay > 0.6 then return "abajo"
            elseif js:isGamepadDown("dpleft") or ax < -0.6 then return "izq"
            elseif js:isGamepadDown("dpright") or ax > 0.6 then return "der" end
        end
    end
    return nil
end
local function repetirMenus(dt)
    local d = direccionMantenida()
    if estado ~= rep.estado then rep.estado = estado; rep.dir = d; rep.soltar = d ~= nil end
    if estado == "jugando" then return end
    if rep.soltar then
        if d then return end
        rep.soltar = false
    end
    if d ~= rep.dir then rep.dir = d; rep.t = 0.32; return end
    if not d then return end
    rep.t = rep.t - dt
    if rep.t <= 0 then
        rep.t = 0.09
        ultimo[d] = nil
        accion(d)
    end
end

-- ------------------------------------------------------------------ LOVE
function love.load()
    love.graphics.setDefaultFilter("nearest", "nearest")
    love.mouse.setVisible(false)
    canvas = love.graphics.newCanvas(W, H)
    cargarSprites()
    cargarSonidos()
    cargarMusica()
    cargarGuardado()
    love.audio.setVolume(save.sonido and 1 or 0)
    for m = 1, #MUNDOS do atlasDe(m) end
    menu.mapa = math.min(save.ultimo, save.abierto)
    tocarMusica("titulo")
    love.resize(love.graphics.getDimensions())
end

function love.resize(w, h)
    local s = math.min(w / W, h / H)
    -- escala = (s >= 1) and math.floor(s) or s  -- antes: solo saltos exactos (en 720 quedaba un cuadro de 600 con bordes negros)
    escala = s  -- MaximotOS: llena toda la pantalla (720 / 200 = 3.6)
    offX = math.floor((w - W * escala) / 2)
    offY = math.floor((h - H * escala) / 2)
end

function love.update(dt)
    dt = math.min(dt, 1 / 20)
    tiempo = tiempo + dt
    temblor = math.max(0, temblor - dt)
    finEspera = math.max(0, finEspera - dt)
    stickMenus()
    repetirMenus(dt)
    if estado == "jugando" then
        leerEntrada()
        actualizarJuego(dt)
    elseif estado == "final" then
        run.finalT = (run.finalT or 0) + dt
    end
    if estado ~= "jugando" then
        for i = #flot, 1, -1 do
            local f = flot[i]
            f.vida = f.vida - dt; f.y = f.y - 18 * dt
            if f.vida <= 0 then table.remove(flot, i) end
        end
    end
end

-- ------------------------------------------------------------------ dibujo
local function panel(x, y, w, h, borde)
    color(C.panel, 0.92)
    love.graphics.rectangle("fill", x, y, w, h)
    color(borde or C.oscuro)
    love.graphics.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1)
end

local COL_BOTON = {A = C.verde, B = C.rojo, START = C.amarillo, ["L1/R1"] = C.azul, ["+"] = C.gris}
local function botones(lista, y)
    local partes, ancho = {}, 0
    for k, b in ipairs(lista) do
        local wb, wt = textoAncho(b[1], 1) + 4, textoAncho(b[2], 1)
        partes[k] = {b[1], b[2], wb, wt}
        ancho = ancho + wb + 3 + wt + ((k > 1) and 9 or 0)
    end
    local x = math.floor((W - ancho) / 2)
    for k, p in ipairs(partes) do
        if k > 1 then x = x + 9 end
        local cb = COL_BOTON[p[1]] or C.gris
        color({cb[1] * 0.5, cb[2] * 0.5, cb[3] * 0.5}); love.graphics.rectangle("fill", x, y, p[3], 8)
        color(cb); love.graphics.rectangle("fill", x, y - 1, p[3], 8)
        texto(p[1], x + 2, y + 1, 1, C.fondo)
        x = x + p[3] + 3
        texto(p[2], x, y + 1, 1, C.blanco)
        x = x + p[4]
    end
end

local function letraSkin(id)
    local s = skinPorId(id) or SKINS[1]
    if s.id == "arcoiris" then return COLORES_ARCO[math.floor(tiempo * 8) % #COLORES_ARCO + 1] end
    return s.cuerpo
end

local function dibujarMaxi(x, y, cuadro, mira, letra, esc, idPers)
    esc = esc or 1
    -- local im = SPR_MAXI[letra or letraSkin(save.skin)][cuadro]
    local id = idPers or ((letra == nil) and save.skin or nil)
    local im = (id and SPR_PERS[id]) and SPR_PERS[id][cuadro] or SPR_MAXI[letra or letraSkin(save.skin)][cuadro]
    love.graphics.setColor(1, 1, 1, 1)
    if mira < 0 then
        love.graphics.draw(im, math.floor(x) + 8 * esc, math.floor(y), 0, -esc, esc)
    else
        love.graphics.draw(im, math.floor(x), math.floor(y), 0, esc, esc)
    end
end

local function dibujarFondo(m, desplaza)
    local M = MUNDOS[m]
    for i = 0, 9 do
        local f = i / 9
        love.graphics.setColor(M.cieloA[1] + (M.cieloB[1] - M.cieloA[1]) * f, M.cieloA[2] + (M.cieloB[2] - M.cieloA[2]) * f,
            M.cieloA[3] + (M.cieloB[3] - M.cieloA[3]) * f)
        love.graphics.rectangle("fill", 0, i * 20, W, 20)
    end
    local px = desplaza * 0.3
    if m == 1 then
        -- colinas lejanas
        for k = 0, 6 do
            local x = (k * 70 - px) % 420 - 60
            color(M.pasto, 0.45); love.graphics.circle("fill", x, 190, 52)
            color(M.pastoClaro, 0.3); love.graphics.circle("fill", x + 35, 200, 40)
        end
        for k = 0, 4 do
            local x = (k * 95 - px * 0.5) % 480 - 40
            color(C.blanco, 0.85)
            love.graphics.rectangle("fill", x, 30 + (k % 3) * 14, 26, 6)
            love.graphics.rectangle("fill", x + 5, 26 + (k % 3) * 14, 14, 4)
        end
    elseif m == 2 then
        -- cristales y estalactitas al fondo
        for k = 0, 9 do
            local x = (k * 45 - px) % 450 - 20
            color(M.ladrilloOsc, 0.7)
            love.graphics.polygon("fill", x, 30, x + 14, 30, x + 7, 52 + (k % 3) * 12)
            color(C.morado, 0.35)
            love.graphics.polygon("fill", x + 20, 200, x + 30, 150 - (k % 4) * 10, x + 40, 200)
        end
        for k = 0, 14 do
            local x = (k * 37 - px * 0.6) % 520 - 20
            color((k % 2 == 0) and C.cian or C.rosa, 0.25 + 0.2 * math.sin(tiempo * 2 + k))
            love.graphics.rectangle("fill", x, 60 + (k * 23) % 90, 2, 2)
        end
    elseif m == 4 then
        -- MaximotOS: volcanes al fondo y chispas de lava que suben
        for k = 0, 4 do
            local x = (k * 110 - px) % 550 - 60
            color(M.ladrilloOsc, 0.8)
            love.graphics.polygon("fill", x, 200, x + 45, 110 + (k % 2) * 20, x + 60, 110 + (k % 2) * 20, x + 105, 200)
            color(C.naranja, 0.5 + 0.3 * math.sin(tiempo * 3 + k))
            love.graphics.rectangle("fill", x + 45, 108 + (k % 2) * 20, 15, 3)
        end
        for k = 0, 30 do
            local x = (k * 37 - px * 0.6) % 420 - 10
            local y = 200 - ((tiempo * (20 + k % 5 * 6) + k * 23) % 200)
            color((k % 2 == 0) and C.naranja or C.amarillo, 0.6)
            love.graphics.rectangle("fill", x, y, 1, 1)
        end
    elseif m == 5 then
        -- MaximotOS: estrellas, un planeta con anillo y estrellas fugaces
        for k = 0, 50 do
            local x = (k * 53 - px * 0.2) % 420 - 10
            color(C.blanco, 0.3 + 0.3 * math.sin(tiempo * 2 + k))
            love.graphics.rectangle("fill", x, (k * 31) % 190, 1, 1)
        end
        local x = (150 - px * 0.15) % 320 - 60
        color(C.morado, 0.8); love.graphics.circle("fill", x, 60, 26)
        color(C.rosa, 0.5); love.graphics.circle("fill", x - 6, 54, 18)
        color(C.amarillo, 0.7); love.graphics.ellipse("line", x, 60, 42, 8)
        local fx = (tiempo * 120) % 600 - 100
        color(C.blanco, 0.9); love.graphics.rectangle("fill", fx, 20 + (math.floor(tiempo / 5) * 37) % 60, 2, 1)
        color(C.cian, 0.4); love.graphics.line(fx, 20.5 + (math.floor(tiempo / 5) * 37) % 60, fx - 14, 20.5 + (math.floor(tiempo / 5) * 37) % 60)
    else
        -- nubes grandes
        for k = 0, 5 do
            local x = (k * 80 - px) % 480 - 60
            local y = 40 + (k % 3) * 45
            color(C.blanco, 0.55)
            love.graphics.circle("fill", x, y, 14)
            love.graphics.circle("fill", x + 14, y - 5, 16)
            love.graphics.circle("fill", x + 30, y, 12)
            love.graphics.rectangle("fill", x - 2, y, 34, 10)
        end
    end
end

local function quadDe(ch, c, r)
    if ch == "#" then
        if esSolido(tileEn(c, r - 1)) then return "tierra" end
        return "pasto"
    elseif ch == "B" then return "ladrillo"
    elseif ch == "C" or ch == "X" or ch == "Y" then return "cristal"
    elseif ch == "c" then return "usado"
    elseif ch == "=" then return "plataforma"
    elseif ch == "^" then return "pinchos"
    elseif ch == "S" then return "resorte"
    elseif ch == "~" then return (math.floor(tiempo * 3) % 2 == 0) and "lava1" or "lava2"
    elseif ch == "o" then return (math.floor(tiempo * 5) % 2 == 0) and "chispa1" or "chispa2"
    elseif ch == "G" then return "gema"
    end
    return nil
end

local function dibujarNivel()
    local cx = math.floor(cam)
    dibujarFondo(nivel.mundo, cx)
    love.graphics.push()
    if temblor > 0 then love.graphics.translate(rnd(-2, 2), rnd(-1, 1)) end
    love.graphics.translate(-cx, 0)
    local A = atlasDe(nivel.mundo)
    local c1 = math.max(1, math.floor(cx / T))
    local c2 = math.min(nivel.ancho, c1 + math.ceil(W / T) + 1)
    local yaTiene = save.niveles[nivel.indice].gemas
    for r = 1, FILAS do
        for c = c1, c2 do
            local ch = nivel.mapa[r][c]
            local q = quadDe(ch, c, r)
            if q then
                if ch == "G" then
                    local k = nivel.gemaEn[r * 1000 + c]
                    love.graphics.setColor(1, 1, 1, (k and yaTiene[k]) and 0.4 or 1)
                    love.graphics.draw(A.img, A.q[q], (c - 1) * T, (r - 1) * T + math.floor(math.sin(tiempo * 3 + c) * 1.5))
                else
                    love.graphics.setColor(1, 1, 1, 1)
                    love.graphics.draw(A.img, A.q[q], (c - 1) * T, (r - 1) * T)
                end
            end
        end
    end
    -- brillo de los cristales
    local brillo = (tiempo * 0.7) % 1
    if brillo < 0.2 then
        love.graphics.setColor(1, 1, 1, 0.5 - brillo * 2.5)
        for r = 1, FILAS do
            for c = c1, c2 do
                local ch = nivel.mapa[r][c]
                if ch == "C" or ch == "X" or ch == "Y" then love.graphics.rectangle("fill", (c - 1) * T + 1, (r - 1) * T + 1, T - 2, T - 2) end
            end
        end
    end
    -- antenas (guardan el avance)
    for _, k in ipairs(nivel.checks) do
        color(C.gris); love.graphics.rectangle("fill", k.x + 4, k.y - 10, 2, 20)
        color(C.oscuro); love.graphics.rectangle("fill", k.x + 2, k.y + 8, 6, 2)
        local on = k.activo
        color(on and C.verde or C.rojo, (on and math.floor(tiempo * 4) % 2 == 0) and 0.6 or 1)
        love.graphics.circle("fill", k.x + 5, k.y - 12, 3)
        if on then
            color(C.verde, 0.4)
            love.graphics.circle("line", k.x + 5, k.y - 12, 5 + (tiempo * 8) % 4)
        end
    end
    -- portal
    if nivel.portal then
        local p = nivel.portal
        local pcx, pcy = p.x + 5, p.y + 10
        for k = 1, 6 do
            color(ARCOIRIS[(k + math.floor(tiempo * 8)) % 6 + 1])
            love.graphics.ellipse("line", pcx, pcy, 2 + k * 1.2, 4 + k * 1.6)
        end
        color(C.blanco, 0.5 + 0.4 * math.sin(tiempo * 6))
        love.graphics.ellipse("fill", pcx, pcy, 2, 4)
    end
    -- MaximotOS: puerta al tesoro (sale del bloque invisible)
    if nivel.puertaTesoro then
        local p = nivel.puertaTesoro
        color(C.marron); love.graphics.rectangle("fill", p.x, p.y, p.w, p.h)
        color(C.amarillo); love.graphics.rectangle("line", p.x + 0.5, p.y + 0.5, p.w - 1, p.h - 1)
        love.graphics.rectangle("fill", p.x + 6, p.y + 10, 2, 2)
        color(C.blanco, 0.5 + 0.5 * math.sin(tiempo * 6)); love.graphics.rectangle("fill", p.x + 4, p.y - 4, 2, 2)
    end
    -- MaximotOS: puerta secreta dorada (se ve solo de cerca)
    if nivel.puertaSecreta then
        local p = nivel.puertaSecreta
        -- local cerca = math.max(0, 1 - math.abs(j.x - p.x) / 70)
        local cerca = math.max(0, 1 - math.abs(j.x - p.x) / 45)
        if cerca > 0 then
            local pcx, pcy = p.x + 5, p.y + 10
            for k = 1, 5 do
                color(({C.amarillo, C.blanco, C.naranja or C.amarillo, C.amarillo, C.blanco})[(k + math.floor(tiempo * 10)) % 5 + 1], cerca)
                love.graphics.rectangle("line", pcx - 1 - k, pcy - 3 - k * 1.4, 2 + k * 2, 6 + k * 2.8)
            end
            color(C.amarillo, cerca * (0.5 + 0.4 * math.sin(tiempo * 8)))
            love.graphics.rectangle("fill", pcx - 2, pcy - 5, 4, 10)
        end
    end
    -- enemigos y objetos
    love.graphics.setColor(1, 1, 1, 1)
    for _, e in ipairs(ents) do
        local x, y = math.floor(e.x), math.floor(e.y)
        if e.tipo == "gota" then
            love.graphics.draw((math.floor(tiempo * 4) % 2 == 0) and SPR.gota1 or SPR.gota2, x, y)
        elseif e.tipo == "erizo" then
            local im = (math.floor(tiempo * 5) % 2 == 0) and SPR.erizo1 or SPR.erizo2
            if e.dir < 0 then love.graphics.draw(im, x + 8, y, 0, -1, 1) else love.graphics.draw(im, x, y) end
        elseif e.tipo == "dron" then
            love.graphics.draw((math.floor(tiempo * 12) % 2 == 0) and SPR.dron1 or SPR.dron2, x, y - 1)
        elseif e.tipo == "murcielago" then
            local a = math.floor(tiempo * 10) % 2 == 0
            if nivel.mundo == 5 then love.graphics.draw(a and SPR.platillo1 or SPR.platillo2, x, y)
            else love.graphics.draw(a and SPR.murci1 or SPR.murci2, x, y) end
        elseif e.tipo == "rana" then
            love.graphics.draw(e.suelo and SPR.rana1 or SPR.rana2, x, y)
        elseif e.tipo == "fuego" and not e.oculto then
            love.graphics.draw(SPR.fuego, x, y)
            color(C.naranja, 0.5); love.graphics.rectangle("fill", x + 2, y + 6, 2, 3)
            love.graphics.setColor(1, 1, 1, 1)
        elseif e.tipo == "meteoro" then
            color(C.amarillo, 0.5); love.graphics.rectangle("fill", x + 2, y - 6, 2, 6)
            color(C.naranja); love.graphics.circle("fill", x + 3, y + 3, 3.5)
            color(C.rojo); love.graphics.circle("fill", x + 3, y + 4, 1.5)
            love.graphics.setColor(1, 1, 1, 1)
        elseif e.tipo == "item" then
            -- love.graphics.draw((e.clase == "propulsor") and SPR.propulsor or SPR.escudo, x, y)
            if e.clase == "regalo" then   -- estrella grande que brilla
                color(ARCOIRIS[math.floor(tiempo * 10) % #ARCOIRIS + 1], 0.6)
                love.graphics.circle("fill", x + 3.5, y + 3.5, 7 + math.sin(tiempo * 6))
                love.graphics.setColor(1, 1, 1, 1)
                love.graphics.draw(SPR.estrella, x, y - math.abs(math.sin(tiempo * 4)) * 3)
            else
                love.graphics.draw(SPR[e.clase] or SPR.escudo, x, y)
            end
        elseif e.tipo == "onda" then
            color(C.amarillo); love.graphics.rectangle("fill", x, y + 2, e.w, e.h - 2)
            color(C.blanco); love.graphics.rectangle("fill", x + 2, y, e.w - 4, 2)
            love.graphics.setColor(1, 1, 1, 1)
        elseif e.tipo == "jefe" then
            local im = (e.hp <= 1) and SPR.voltioEnojado or SPR.voltio
            local tiembla = (e.fase == "prepara") and rnd(-1, 1) or 0
            if e.inv > 0 and math.floor(tiempo * 16) % 2 == 0 then love.graphics.setColor(1, 1, 1, 0.4) end
            love.graphics.draw(im, x - 1 + tiembla, y - 2)
            love.graphics.setColor(1, 1, 1, 1)
            if e.fase == "aturdido" then
                for k = 0, 2 do
                    color(C.amarillo)
                    love.graphics.rectangle("fill", x + 8 + math.cos(tiempo * 6 + k * 2.1) * 9, y - 6 + math.sin(tiempo * 6 + k * 2.1) * 2, 2, 2)
                end
                love.graphics.setColor(1, 1, 1, 1)
            end
        end
    end
    -- MAXI
    if not (j.inv > 0 and not j.muerto and math.floor(tiempo * 14) % 2 == 0) then
        local cuadro = "quieto"
        if j.muerto or not j.suelo then cuadro = "salto"
        elseif math.abs(j.vx) > 5 then
            cuadro = (math.floor(tiempo * (math.abs(j.vx) > 90 and 14 or 9)) % 2 == 0) and "paso1" or "paso2"
        end
        if j.poder == "propulsor" then
            color(C.gris); love.graphics.rectangle("fill", j.x + ((j.mira > 0) and -2 or 6), j.y + 5, 2, 4)
            if not j.suelo then
                color((math.floor(tiempo * 20) % 2 == 0) and C.amarillo or C.naranja)
                love.graphics.rectangle("fill", j.x + ((j.mira > 0) and -2 or 6), j.y + 9, 2, 2)
            end
        end
        if (j.estrella or 0) > 0 then   -- MaximotOS: brillo arcoiris
            color(ARCOIRIS[math.floor(tiempo * 16) % #ARCOIRIS + 1], 0.8)
            love.graphics.rectangle("fill", j.x - 2, j.y - 2, j.w + 4, j.h + 3)
        end
        dibujarMaxi(j.x - 1, j.y - 1, cuadro, j.mira)
        if (j.zapatos or 0) > 0 then
            color(C.rojo); love.graphics.rectangle("fill", j.x - 1, j.y + j.h - 1, j.w + 2, 2)
        end
        if (j.paraguas or 0) > 0 then
            color(C.rosa); love.graphics.rectangle("fill", j.x - 3, j.y - 6, j.w + 6, 2)
            love.graphics.rectangle("fill", j.x - 1, j.y - 8, j.w + 2, 2)
            color(C.marron); love.graphics.rectangle("fill", j.x + 3, j.y - 4, 1, 4)
        end
        if (j.trajeFuego or 0) > 0 or j.lava then
            color(C.naranja, 0.35 + 0.25 * math.sin(tiempo * 12)); love.graphics.rectangle("line", j.x - 1.5, j.y - 1.5, j.w + 3, j.h + 3)
        end
        if (j.jetT or 0) > 0 then
            color(C.gris); love.graphics.rectangle("fill", j.x + ((j.mira > 0) and -3 or 7), j.y + 2, 3, 5)
            if not j.suelo then
                color((math.floor(tiempo * 20) % 2 == 0) and C.amarillo or C.naranja)
                love.graphics.rectangle("fill", j.x + ((j.mira > 0) and -3 or 7), j.y + 7, 3, 3)
            end
        end
        if (j.iman or 0) > 0 then
            color(C.rojo, 0.35 + 0.2 * math.sin(tiempo * 10))
            love.graphics.circle("line", j.x + 3, j.y + 4, 14 + (tiempo * 20) % 6)
        end
        if j.escudo then
            color(C.cian, 0.5 + 0.3 * math.sin(tiempo * 8))
            love.graphics.circle("line", j.x + 3, j.y + 4, 8)
        end
    end
    -- particulas y textos
    for _, p in ipairs(parts) do
        color(p.col, math.min(1, p.vida * 3))
        love.graphics.rectangle("fill", math.floor(p.x), math.floor(p.y), 1, 1)
    end
    for _, f in ipairs(flot) do
        texto(f.s, f.x + 1, f.y + 1, 1, C.negro, math.min(1, f.vida * 2) * 0.8)
        texto(f.s, f.x, f.y, 1, f.col, math.min(1, f.vida * 2))
    end
    love.graphics.pop()
    -- MaximotOS: rayitas de viento
    if nivel.truco == "viento" and (nivel.vientoDir or 0) ~= 0 then
        color(C.blanco, 0.55)
        for k = 1, 16 do
            local x = ((k * 53 + tiempo * 160 * nivel.vientoDir) % (W + 40)) - 20
            local y = (k * 37) % (H - 20) + 14
            love.graphics.rectangle("fill", x, y, 8 + (k % 3) * 3, 1)
        end
    end
    -- MaximotOS: de noche solo ves cerca de ti
    -- if nivel.truco == "noche" then
    if nivel.truco == "noche" and not j.ve then   -- el personaje NOCHE ve en la oscuridad
        if not LUZ then
            local R = 120
            local d = love.image.newImageData(R * 2, R * 2)
            d:mapPixel(function(x, y)
                local dist = math.sqrt((x - R) ^ 2 + (y - R) ^ 2)
                return 0.02, 0.02, 0.08, math.max(0, math.min(1, (dist - 42) / 38)) * 0.93
            end)
            LUZ = love.graphics.newImage(d)
        end
        local lx, ly = math.floor(j.x + 3 - cx) - 120, math.floor(j.y + 4) - 120
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(LUZ, lx, ly)
        love.graphics.setColor(0.02, 0.02, 0.08, 0.93)
        if ly > 0 then love.graphics.rectangle("fill", 0, 0, W, ly) end
        if ly + 240 < H then love.graphics.rectangle("fill", 0, ly + 240, W, H - ly - 240) end
        if lx > 0 then love.graphics.rectangle("fill", 0, ly, lx, 240) end
        if lx + 240 < W then love.graphics.rectangle("fill", lx + 240, ly, W - lx - 240, 240) end
    end
    -- MaximotOS: en el agua todo se ve azul con burbujas
    if nivel.truco == "agua" then
        color(C.azul, 0.22); love.graphics.rectangle("fill", 0, 0, W, H)
        color(C.blanco, 0.5)
        for k = 1, 10 do
            love.graphics.circle("line", (k * 41 + math.sin(tiempo + k) * 6) % W, H - ((tiempo * 25 + k * 53) % H), 1.5)
        end
    end
end

local function dibujarHUD()
    color(C.negro, 0.55); love.graphics.rectangle("fill", 0, 0, W, 11)
    local A = atlasDe(nivel.mundo)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(A.img, A.q.chispa1, 1, 0)
    texto("x" .. run.chispas, 11, 3, 1, C.amarillo)
    for k = 1, 3 do
        local tiene = run.gemas[k] or save.niveles[nivel.indice].gemas[k]
        love.graphics.setColor(1, 1, 1, tiene and 1 or 0.25)
        if nivel.def.jefe then love.graphics.setColor(1, 1, 1, 0) end
        love.graphics.draw(A.img, A.q.gema, 46 + (k - 1) * 9, 0)
    end
    local cod = mundoDe(nivel.indice) .. "-" .. ((nivel.indice - 1) % 4 + 1)
    texto(cod, W - textoAncho(cod, 1) - 3, 3, 1, C.blanco)
    if j.poder == "propulsor" then texto("DOBLE", 80, 3, 1, C.cian) end
    if j.escudo then texto("ESCUDO", j.poder and 105 or 80, 3, 1, C.cian) end
    -- MaximotOS: letrero del truco del nivel
    if (run.trucoT or 0) > 0 and nivel.truco and not nivel.def.secreta and not nivel.def.volver then
        -- local s = TRUCO_TXT[nivel.truco]
        local s = nivel.def.reto and ("RETO: " .. (TRUCO_NOMBRE[nivel.truco] or "VIENTO") .. ", METEORITOS Y JEFE") or TRUCO_TXT[nivel.truco]
        local a = math.min(1, run.trucoT)
        color(C.negro, 0.6 * a); love.graphics.rectangle("fill", 0, 40, W, 16)
        textoCentro(s, 45, 1, C.amarillo, a)
    end
    -- MaximotOS: estrella guardada
    if save.reserva == "estrella" then
        local s = "L/R"
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(SPR.estrella, W - 26, 13)
        texto(s, W - 18, 14, 1, C.amarillo)
    end
    -- MaximotOS: power-ups con tiempo, abajo de la barra
    local px = 2
    for _, pw in ipairs({{"iman", "IMAN", C.rojo}, {"zapatos", "ZAPATOS", C.rojo}, {"estrella", "ESTRELLA", C.amarillo},
        {"paraguas", "PARAGUAS", C.rosa}, {"trajeFuego", "FUEGO", C.naranja}, {"jetT", "JETPACK", C.cian}}) do
        local v = j[pw[1]] or 0
        if v > 0 then
            local s = pw[2] .. " " .. math.ceil(v)
            texto(s, px + 1, 14, 1, C.negro); texto(s, px, 13, 1, pw[3])
            px = px + textoAncho(s, 1) + 6
        end
    end
    -- vida del jefe
    for _, e in ipairs(ents) do
        -- if e.tipo == "jefe" then
        if e.tipo == "jefe" and (not nivel.def.reto or math.abs(e.x - (cam + W / 2)) < W) then   -- MaximotOS: en el RETO sale al llegar
            -- MaximotOS: MEGA VOLTIO tiene 5 de vida
            local hpMax = nivel.def.hp or 3
            textoCentro(nivel.def.hp and "MEGA VOLTIO" or "VOLTIO", 14, 1, C.amarillo)
            for k = 1, hpMax do
                color((k <= e.hp) and C.rojo or C.oscuro)
                love.graphics.rectangle("fill", 100 - hpMax * 7 + (k - 1) * 14, 21, 12, 4)
            end
            if e.fase == "intro" then
                color(C.negro, 0.6); love.graphics.rectangle("fill", 0, 70, W, 40)
                textoArcoiris(nivel.def.hp and "MEGA VOLTIO!" or "VOLTIO!", 76, 3, true)
                textoCentro("SALTA SOBRE SU CABEZA " .. hpMax .. " VECES", 98, 1, C.blanco)
            end
        end
    end
end

local function dibujarMapa()
    local m = mundoDe(menu.mapa)
    dibujarFondo(m, tiempo * 20)
    local M = MUNDOS[m]
    -- piso
    color(M.pasto); love.graphics.rectangle("fill", 0, 122, W, 4)
    color(M.tierra); love.graphics.rectangle("fill", 0, 126, W, 74)
    -- barra superior
    color(C.negro, 0.6); love.graphics.rectangle("fill", 0, 0, W, 22)
    texto("MUNDO " .. m, 4, 3, 1, C.gris)
    texto(M.nombre, 4, 11, 2, C.amarillo)
    local A = atlasDe(m)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(A.img, A.q.chispa1, 120, 2)
    texto(tostring(save.chispas), 131, 5, 1, C.amarillo)
    love.graphics.draw(A.img, A.q.gema, 120, 11)
    texto(gemasTotales() .. "/" .. GEMAS_TOTAL, 131, 14, 1, C.cian)
    -- camino entre niveles
    local base = (m - 1) * 4
    for k = 1, 3 do
        local a, b = mapaNodos[base + k], mapaNodos[base + k + 1]
        for s = 0, 8 do
            local f = s / 8
            color((base + k < save.abierto) and C.blanco or C.oscuro, 0.8)
            love.graphics.rectangle("fill", math.floor(a.x + (b.x - a.x) * f) - 1, math.floor(a.y + (b.y - a.y) * f) - 1, 2, 2)
        end
    end
    for k = 1, 4 do
        local i = base + k
        local n = mapaNodos[i]
        local sv = save.niveles[i]
        local abierto = i <= save.abierto
        local sel = i == menu.mapa
        color(C.negro, 0.5); love.graphics.circle("fill", n.x, n.y + 2, 10)
        color(sv.hecho and C.amarillo or (abierto and C.blanco or C.oscuro))
        love.graphics.circle("fill", n.x, n.y, 10)
        color(sel and C.rojo or C.fondo)
        love.graphics.circle("line", n.x, n.y, sel and 11 + math.sin(tiempo * 6) or 10)
        local etiqueta = NIVELES[i].jefe and "V" or tostring(k)
        if not abierto then etiqueta = "-" end
        texto(etiqueta, n.x - math.floor(textoAncho(etiqueta, 2) / 2), n.y - 4, 2, C.fondo)
        if sel then dibujarMaxi(n.x - 4, n.y - 24 + math.abs(math.sin(tiempo * 5)) * -4, "quieto", 1) end
    end
    -- MaximotOS: NIVEL RETO del mundo
    local rm = save.retos and save.retos[m]
    if retoAbierto(m) then
        local s = rm and "RETO SUPERADO!  X: OTRA VEZ" or "X: NIVEL RETO (MAS DIFICIL)"
        textoCentro(s, 113, 1, rm and C.verde or ((math.floor(tiempo * 3) % 2 == 0) and C.rojo or C.amarillo))
    else
        textoCentro("TERMINA EL MUNDO Y SE ABRE EL RETO", 113, 1, C.gris)
    end
    -- panel del nivel elegido
    local i = menu.mapa
    local sv = save.niveles[i]
    panel(6, 132, 188, 44, C.amarillo)
    texto(m .. "-" .. ((i - 1) % 4 + 1), 11, 137, 1, C.gris)
    textoCentro(NIVELES[i].nombre, 137, 1, C.amarillo)
    if NIVELES[i].jefe then
        -- textoCentro("LA TORRE DE VOLTIO", 150, 1, C.blanco)
        textoCentro(NIVELES[i].hp and "VOLTIO REGRESO MAS FUERTE" or "LA TORRE DE VOLTIO", 150, 1, C.blanco)
        textoCentro(sv.hecho and "VENCIDO!" or "EL ULTIMO RETO", 162, 1, sv.hecho and C.verde or C.rojo)
    else
        texto("GEMAS", 11, 151, 1, C.gris)
        for k = 1, 3 do
            love.graphics.setColor(1, 1, 1, sv.gemas[k] and 1 or 0.25)
            love.graphics.draw(A.img, A.q.gema, 38 + (k - 1) * 11, 148)
        end
        texto("RECORD", 110, 151, 1, C.gris)
        texto(sv.mejor .. " CHISPAS", 110, 161, 1, C.amarillo)
        texto(sv.hecho and "COMPLETO" or "NUEVO", 11, 163, 1, sv.hecho and C.verde or C.blanco)
    end
    botones({{"A", "JUGAR"}, {"L1/R1", "MUNDO"}, {"B", "MENU"}}, 186)
end

local function dibujarTitulo()
    dibujarFondo(1, tiempo * 15)
    local M = MUNDOS[1]
    color(M.pasto); love.graphics.rectangle("fill", 0, 160, W, 4)
    color(M.tierra); love.graphics.rectangle("fill", 0, 164, W, 36)
    color(C.negro, 0.6); love.graphics.rectangle("fill", 20, 14, 160, 46)
    -- textoArcoiris("SALTO", 18, 4, true)
    -- textoCentro("MAXIMOT", 44, 2, C.amarillo)
    textoArcoiris("SALTA", 18, 4, true)   -- MaximotOS: nombre nuevo SALTABOT (Maximo lo pidio)
    textoCentro("BOT", 44, 2, C.amarillo)
    local salto = math.abs(math.sin(tiempo * 3)) * 18
    dibujarMaxi(W / 2 - 8, 140 - salto, (salto > 2) and "salto" or "quieto", 1, nil, 2)
    for i, op in ipairs(TITULO_OPS) do
        local sel = i == menu.titulo
        panel(60, 64 + (i - 1) * 15, 80, 13, sel and C.amarillo or C.oscuro)
        textoCentro(op, 68 + (i - 1) * 15, 1, sel and C.amarillo or C.blanco)
    end
    color(C.negro, 0.5); love.graphics.rectangle("fill", 0, 166, W, 20)
    textoCentro("VOLTIO APAGO LA ISLA PIXEL.", 168, 1, C.blanco)
    textoCentro("AYUDA A MAXI A LLEGAR A SU TORRE!", 176, 1, C.blanco)
    botones({{"+", "ELEGIR"}, {"A", "ACEPTAR"}}, 189)
end

local function dibujarColores()
    dibujarFondo(3, tiempo * 15)
    color(C.negro, 0.55); love.graphics.rectangle("fill", 0, 0, W, 20)
    -- textoCentro("COLORES DE MAXI", 3, 1, C.amarillo)
    -- textoCentro("PERSONAJES Y COLORES", 3, 1, C.amarillo)
    -- textoCentro("CHISPAS " .. save.chispas .. "   GEMAS " .. gemasTotales() .. "/" .. GEMAS_TOTAL, 12, 1, C.blanco)
    local sn, st = secretosTotales()
    -- textoCentro("CHISPAS " .. save.chispas .. "  GEMAS " .. gemasTotales() .. "/" .. GEMAS_TOTAL .. "  SECRETOS " .. sn .. "/" .. st, 12, 1, C.blanco)
    textoCentro("CHISPAS " .. save.chispas .. "  GEMAS " .. gemasTotales() .. "/" .. GEMAS_TOTAL .. "  SECRETOS " .. sn .. "/" .. st, 3, 1, C.blanco)
    local hb = HABILIDADES[SKINS[menu.colores].id] or HABILIDADES.clasico
    textoCentro("HABILIDAD: " .. hb.txt, 12, 1, C.cian)
    for k, s in ipairs(SKINS) do
        local x = 8 + ((k - 1) % 3) * 63
        -- local y = 26 + math.floor((k - 1) / 3) * 66   (antes 2 filas; ahora 3 para los personajes nuevos)
        local y = 23 + math.floor((k - 1) / 3) * 54
        local sel = k == menu.colores
        local tiene = save.skins[s.id]
        local puesto = save.skin == s.id
        -- panel(x, y, 58, 60, sel and C.amarillo or (puesto and C.verde or C.oscuro))
        panel(x, y, 58, 50, sel and C.amarillo or (puesto and C.verde or C.oscuro))
        local letra = (s.id == "arcoiris") and COLORES_ARCO[math.floor(tiempo * 8) % 6 + 1] or s.cuerpo
        -- dibujarMaxi(x + 17, y + 6 + ((sel and math.floor(tiempo * 4) % 2 == 0) and -1 or 0), "quieto", 1, letra, 3)
        dibujarMaxi(x + 17, y + 3 + ((sel and math.floor(tiempo * 4) % 2 == 0) and -1 or 0), "quieto", 1, letra, 3, s.id)
        -- texto(s.nombre, x + 29 - math.floor(textoAncho(s.nombre, 1) / 2), y + 39, 1, C.blanco)
        texto(s.nombre, x + 29 - math.floor(textoAncho(s.nombre, 1) / 2), y + 34, 1, C.blanco)
        local info, col
        if puesto then info, col = "PUESTO", C.verde
        elseif tiene then info, col = "TUYO", C.blanco
        elseif s.gemas then info, col = s.gemas .. " GEMAS", C.cian
        else info, col = s.costo .. " CH", (save.chispas >= s.costo) and C.amarillo or C.gris end
        -- texto(info, x + 29 - math.floor(textoAncho(info, 1) / 2), y + 49, 1, col)
        texto(info, x + 29 - math.floor(textoAncho(info, 1) / 2), y + 42, 1, col)
    end
    botones({{"+", "ELEGIR"}, {"A", "USAR/COMPRAR"}, {"B", "VOLVER"}}, 189)
end

local function dibujarAjustes()
    dibujarFondo(2, tiempo * 15)
    textoCentro("AJUSTES", 30, 2, C.amarillo)
    for i, op in ipairs(AJUSTES_OPS) do
        local sel = i == menu.ajustes
        local txt = op
        if op == "SONIDO" then txt = "SONIDO: " .. (save.sonido and "SI" or "NO") end
        if op == "BORRAR PROGRESO" and menu.borrar > 0 then txt = "SEGURO? A " .. (3 - menu.borrar) .. " VECES MAS" end
        panel(30, 60 + (i - 1) * 20, 140, 15, sel and ((op == "BORRAR PROGRESO") and C.rojo or C.amarillo) or C.oscuro)
        textoCentro(txt, 65 + (i - 1) * 20, 1, sel and C.amarillo or C.blanco)
    end
    textoCentro("CONTROLES", 130, 1, C.gris)
    textoCentro("A SALTAR - MANTEN PARA MAS ALTO", 140, 1, C.blanco)
    textoCentro("B CORRER   START PAUSA", 149, 1, C.blanco)
    textoCentro("SELECT + START SALIR", 158, 1, C.blanco)
    for _, f in ipairs(flot) do texto(f.s, f.x, f.y, 1, f.col, math.min(1, f.vida * 2)) end
    botones({{"A", "CAMBIAR"}, {"B", "VOLVER"}}, 186)
end

local function dibujarCompleto()
    color(C.negro, 0.65); love.graphics.rectangle("fill", 0, 0, W, H)
    textoArcoiris("NIVEL", 34, 3, true)
    textoArcoiris("COMPLETO!", 54, 3, true)
    panel(30, 82, 140, 70, C.amarillo)
    local A = atlasDe(nivel.mundo)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(A.img, A.q.chispa1, 40, 88)
    texto("CHISPAS  " .. run.chispas, 54, 91, 1, C.amarillo)
    texto("GEMAS", 40, 106, 1, C.gris)
    for k = 1, 3 do
        local tiene = run.gemas[k] or save.niveles[nivel.indice].gemas[k]
        love.graphics.setColor(1, 1, 1, tiene and 1 or 0.25)
        love.graphics.draw(A.img, A.q.gema, 80 + (k - 1) * 12, 103)
    end
    local t = math.floor(run.t)
    texto(string.format("TIEMPO   %d:%02d", math.floor(t / 60), t % 60), 40, 121, 1, C.blanco)
    texto("CAIDAS   " .. run.caidas, 40, 133, 1, (run.caidas == 0) and C.verde or C.blanco)
    if run.caidas == 0 then texto("PERFECTO!", 108, 133, 1, C.verde) end
    if run.secreto then textoCentro("ENCONTRASTE LA SALA SECRETA!", 158, 1, C.amarillo) end   -- MaximotOS
    if run.retoOK then textoCentro("RETO SUPERADO! +100 CHISPAS", 158, 1, C.amarillo) end
    if finEspera <= 0 then botones({{"A", "CONTINUAR"}}, 176) end
end

local function dibujarFinal()
    dibujarFondo(3, tiempo * 25)
    local t = run.finalT or 0
    color(C.negro, 0.45); love.graphics.rectangle("fill", 0, 0, W, H)
    textoArcoiris("GANASTE!", 20, 3, true)
    local salto = math.abs(math.sin(tiempo * 4)) * 10
    dibujarMaxi(W / 2 - 8, 58 - salto, "salto", 1, nil, 2)
    local lineas = {
        "VOLTIO FUE DERROTADO.",
        "LA ISLA PIXEL RECUPERO",
        "SUS COLORES.",
        "",
        "GEMAS " .. gemasTotales() .. "/" .. GEMAS_TOTAL .. "   CHISPAS " .. save.chispas,
        (gemasTotales() >= GEMAS_TOTAL) and "TODAS LAS GEMAS! MAXI ARCOIRIS LISTO" or "JUNTA LAS 33 GEMAS: MAXI ARCOIRIS",
        "",
        -- "SALTO MAXIMOT - HECHO PARA MAXIMOTOS",
        "SALTABOT - HECHO PARA MAXIMOTOS",
        "GRACIAS POR JUGAR!",
    }
    for k, l in ipairs(lineas) do
        if t > k * 0.25 then textoCentro(l, 88 + (k - 1) * 10, 1, (k >= 8) and C.amarillo or C.blanco) end
    end
    if t >= 2.5 then botones({{"A", "CONTINUAR"}}, 186) end
end

function love.draw()
    love.graphics.setCanvas(canvas)
    love.graphics.clear(C.fondo[1], C.fondo[2], C.fondo[3], 1)
    if estado == "jugando" or estado == "pausa" or estado == "completo" then
        dibujarNivel()
        dibujarHUD()
        if estado == "pausa" then
            color(C.negro, 0.65); love.graphics.rectangle("fill", 0, 0, W, H)
            textoCentro("PAUSA", 50, 3, C.amarillo)
            for i, op in ipairs(PAUSA_OPS) do
                local sel = i == menu.pausa
                panel(45, 80 + (i - 1) * 20, 110, 16, sel and C.amarillo or C.oscuro)
                textoCentro(op, 85 + (i - 1) * 20, 1, sel and C.amarillo or C.blanco)
            end
            textoCentro(NIVELES[nivel.indice].nombre, 150, 1, C.gris)
            botones({{"A", "OK"}, {"START", "SEGUIR"}}, 176)
        elseif estado == "completo" then
            dibujarCompleto()
        end
    elseif estado == "mapa" then dibujarMapa()
    elseif estado == "titulo" then dibujarTitulo()
    elseif estado == "colores" then dibujarColores()
    elseif estado == "ajustes" then dibujarAjustes()
    elseif estado == "final" then dibujarFinal()
    end
    love.graphics.setCanvas()
    love.graphics.clear(0, 0, 0, 1)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(canvas, offX, offY, 0, escala, escala)
end
