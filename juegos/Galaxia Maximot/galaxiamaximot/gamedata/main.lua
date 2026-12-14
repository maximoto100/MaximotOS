-- =====================================================================
-- GALAXIA MAXIMOT  -  juego de naves original para maximotOS (LOVE 11.x)
-- =====================================================================
-- Modos:   INFINITO  cada 30 seg sube la dificultad y sueltan mas mejoras
--          NIVELES   15 niveles con oleadas y un jefe al final de cada uno
-- Subes de nivel con experiencia (y con el tiempo) y eliges una mejora:
--          disparo extra, ayudantes, laser, misiles, iman, escudo...
-- Cada jefe da una LLAVE. Las llaves abren COFRES con naves, canones,
-- municiones y perks. En el HANGAR eliges con que jugar.
--
-- Consola: cruceta/stick mover, A disparar/aceptar, B bomba/atras,
--          Start pausa, Select+Start salir
-- PC:      WASD o flechas mover, espacio/Z/J disparar/aceptar, Q/X/K bomba/atras,
--          Enter pausa, Esc atras
-- =====================================================================

local W, H = 200, 200
local canvas
local escala, offX, offY = 4, 0, 0
local rnd = love.math.random
-- ajustes y estado interno juntos (Lua permite maximo 200 variables locales en el archivo)
local K = {}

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

-- letras que no estan en la fuente: minuscula -> mayuscula, otras -> espacio (con memoria)
K.cacheTexto, K.nCacheTexto = {}, 0
local function normalizar(s)
    local r = K.cacheTexto[s]
    if r then return r end
    r = (s:gsub(".", function(ch)
        if GLIFOS[ch] then return ch end
        local u = ch:upper()
        return GLIFOS[u] and u or " "
    end))
    if K.nCacheTexto > 3000 then K.cacheTexto, K.nCacheTexto = {}, 0 end
    K.cacheTexto[s] = r; K.nCacheTexto = K.nCacheTexto + 1
    return r
end

-- TEXTO HD: el juego se dibuja a la resolucion real de la pantalla (RES veces 200x200)
local RES = 1
local usaTeclado = false
-- fuente ARCADE 5x7 (propia del juego): cada letra en 7 filas, "#" = punto
local GLIFOS7 = {
    A = {".##.", "#..#", "#..#", "####", "#..#", "#..#", "#..#"},
    B = {"###.", "#..#", "#..#", "###.", "#..#", "#..#", "###."},
    C = {".##.", "#..#", "#...", "#...", "#...", "#..#", ".##."},
    D = {"###.", "#..#", "#..#", "#..#", "#..#", "#..#", "###."},
    E = {"####", "#...", "#...", "###.", "#...", "#...", "####"},
    F = {"####", "#...", "#...", "###.", "#...", "#...", "#..."},
    G = {".##.", "#..#", "#...", "#.##", "#..#", "#..#", ".###"},
    H = {"#..#", "#..#", "#..#", "####", "#..#", "#..#", "#..#"},
    I = {"###", ".#.", ".#.", ".#.", ".#.", ".#.", "###"},
    J = {"...#", "...#", "...#", "...#", "...#", "#..#", ".##."},
    K = {"#..#", "#..#", "#.#.", "##..", "#.#.", "#..#", "#..#"},
    L = {"#...", "#...", "#...", "#...", "#...", "#...", "####"},
    M = {"#...#", "##.##", "#.#.#", "#.#.#", "#...#", "#...#", "#...#"},
    N = {"#..#", "##.#", "##.#", "#.##", "#.##", "#..#", "#..#"},
    O = {".##.", "#..#", "#..#", "#..#", "#..#", "#..#", ".##."},
    P = {"###.", "#..#", "#..#", "###.", "#...", "#...", "#..."},
    Q = {".##.", "#..#", "#..#", "#..#", "#..#", "#.#.", ".#.#"},
    R = {"###.", "#..#", "#..#", "###.", "#.#.", "#..#", "#..#"},
    S = {".###", "#...", "#...", ".##.", "...#", "...#", "###."},
    T = {"#####", "..#..", "..#..", "..#..", "..#..", "..#..", "..#.."},
    U = {"#..#", "#..#", "#..#", "#..#", "#..#", "#..#", ".##."},
    V = {"#...#", "#...#", "#...#", "#...#", "#...#", ".#.#.", "..#.."},
    W = {"#...#", "#...#", "#...#", "#.#.#", "#.#.#", "##.##", "#...#"},
    X = {"#...#", "#...#", ".#.#.", "..#..", ".#.#.", "#...#", "#...#"},
    Y = {"#...#", "#...#", ".#.#.", "..#..", "..#..", "..#..", "..#.."},
    Z = {"####", "...#", "..#.", ".#..", "#...", "#...", "####"},
    ["0"] = {".##.", "#..#", "#.##", "#..#", "##.#", "#..#", ".##."},
    ["1"] = {".#.", "##.", ".#.", ".#.", ".#.", ".#.", "###"},
    ["2"] = {".##.", "#..#", "...#", "..#.", ".#..", "#...", "####"},
    ["3"] = {"###.", "...#", "...#", ".##.", "...#", "...#", "###."},
    ["4"] = {"..#.", ".##.", "#.#.", "#.#.", "####", "..#.", "..#."},
    ["5"] = {"####", "#...", "###.", "...#", "...#", "#..#", ".##."},
    ["6"] = {".##.", "#...", "#...", "###.", "#..#", "#..#", ".##."},
    ["7"] = {"####", "...#", "..#.", "..#.", ".#..", ".#..", ".#.."},
    ["8"] = {".##.", "#..#", "#..#", ".##.", "#..#", "#..#", ".##."},
    ["9"] = {".##.", "#..#", "#..#", ".###", "...#", "...#", ".##."},
    ["."] = {".", ".", ".", ".", ".", ".", "#"},
    ["!"] = {"#", "#", "#", "#", "#", ".", "#"},
    ["-"] = {"...", "...", "...", "###", "...", "...", "..."},
    [":"] = {".", "#", ".", ".", ".", "#", "."},
    ["x"] = {"...", "...", "#.#", ".#.", "#.#", "...", "..."},
    ["+"] = {"...", ".#.", ".#.", "###", ".#.", ".#.", "..."},
    ["/"] = {"..#", "..#", ".#.", ".#.", ".#.", "#..", "#.."},
    ["%"] = {"##.#", "##.#", "..#.", ".#..", ".#..", "#.##", "#.##"},
    [","] = {"..", "..", "..", "..", "..", ".#", "#."},
    ["?"] = {".##.", "#..#", "...#", "..#.", ".#..", "....", ".#.."},
    [">"] = {"...", "#..", ".#.", "..#", ".#.", "#..", "..."},
    ["<"] = {"...", "..#", ".#.", "#..", ".#.", "..#", "..."},
    [" "] = {"...", "...", "...", "...", "...", "...", "..."},
}

-- la fuente arcade se dibuja con puntos de 0.75 (pantalla 800x800: cada punto = 3x3 pixeles)
local FUENTE7
function K.punto(t) return (t or 1) * math.max(1, math.floor(0.75 * RES + 0.5)) / RES end
local function crearFuente7()
    local orden = {}
    for ch in pairs(GLIFOS7) do orden[#orden + 1] = ch end
    table.sort(orden)
    local ancho = 1
    for _, ch in ipairs(orden) do ancho = ancho + #GLIFOS7[ch][1] + 1 end
    local img = love.image.newImageData(ancho, 7)
    local x = 0
    local function separador() for yy = 0, 6 do img:setPixel(x, yy, 1, 0, 1, 1) end; x = x + 1 end
    separador()
    for _, ch in ipairs(orden) do
        local g = GLIFOS7[ch]
        for f = 1, 7 do
            for c = 1, #g[f] do
                if g[f]:sub(c, c) == "#" then img:setPixel(x + c - 1, f - 1, 1, 1, 1, 1) end
            end
        end
        x = x + #g[1]
        separador()
    end
    FUENTE7 = love.graphics.newImageFont(img, table.concat(orden), 1)
    FUENTE7:setFilter("nearest", "nearest")
end
local function textoAncho(s, t)
    s = tostring(s)
    if RES >= 3 and FUENTE7 then return math.max(0, FUENTE7:getWidth(normalizar(s)) - 1) * K.punto(t) end
    local w = 0
    for i = 1, #s do w = w + #glifo(s:sub(i, i))[1] + 1 end
    return math.max(0, w - 1) * (t or 1)
end

-- OPTIMIZACION: la fuente pixel se convierte una vez en una imagen (ImageFont);
-- asi cada texto es una sola llamada en vez de un rectangulo por cada punto
local FUENTE
local function crearFuente()
    local orden = {}
    for ch in pairs(GLIFOS) do orden[#orden + 1] = ch end
    table.sort(orden)
    local ancho = 1
    for _, ch in ipairs(orden) do ancho = ancho + #GLIFOS[ch][1] + 1 end
    local img = love.image.newImageData(ancho, 5)
    local x = 0
    local function separador() for yy = 0, 4 do img:setPixel(x, yy, 1, 0, 1, 1) end; x = x + 1 end
    separador()
    for _, ch in ipairs(orden) do
        local g = GLIFOS[ch]
        for f = 1, 5 do
            for c = 1, #g[f] do
                if g[f]:sub(c, c) == "1" then img:setPixel(x + c - 1, f - 1, 1, 1, 1, 1) end
            end
        end
        x = x + #g[1]
        separador()
    end
    FUENTE = love.graphics.newImageFont(img, table.concat(orden), 1)
    FUENTE:setFilter("nearest", "nearest")
end


local function texto(s, x, y, t, col, a)
    t = t or 1
    if col then color(col, a) end
    s = tostring(s)
    x = math.floor(x); y = math.floor(y)
    if RES >= 3 and FUENTE7 then
        if love.graphics.getFont() ~= FUENTE7 then love.graphics.setFont(FUENTE7) end
        -- 7 puntos de alto centrados en el espacio de 5 de la fuente vieja
        local p = K.punto(t)
        local yy = math.floor((y + (5 * t - 7 * p) / 2) * RES + 0.5) / RES
        love.graphics.print(normalizar(s), x, yy, 0, p, p)
        return
    end
    if FUENTE then
        if love.graphics.getFont() ~= FUENTE then love.graphics.setFont(FUENTE) end
        love.graphics.print(normalizar(s), x, y, 0, t, t)
        return
    end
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
        x = x + ((RES >= 3 and FUENTE7) and (textoAncho(ch, t) + K.punto(t)) or (#glifo(ch)[1] + 1) * t)
    end
end

-- ------------------------------------------------------------------ sprites
local PAL = {
    w = C.blanco, g = C.gris, r = C.rojo, o = C.naranja, y = C.amarillo,
    v = C.verde, a = C.azul, m = C.morado, p = C.rosa, c = C.cian,
    -- tonos oscuros (sombra) para dar volumen a los sprites
    W = {0.72, 0.75, 0.86}, G = {0.32, 0.32, 0.42}, R = {0.62, 0.1, 0.16}, O = {0.72, 0.36, 0.05},
    Y = {0.78, 0.6, 0.1}, V = {0.1, 0.5, 0.26}, A = {0.12, 0.28, 0.66}, M = {0.38, 0.2, 0.7},
    P = {0.66, 0.2, 0.5}, C = {0.1, 0.58, 0.68},
}

local function crearSprite(mapa)
    local h, w = #mapa, 0
    for _, fila in ipairs(mapa) do w = math.max(w, #fila) end
    local img = love.image.newImageData(w, h)
    for y = 1, h do
        for x = 1, #mapa[y] do
            local col = PAL[mapa[y]:sub(x, x)]
            if col then img:setPixel(x - 1, y - 1, col[1], col[2], col[3], 1) end
        end
    end
    local im = love.graphics.newImage(img)
    im:setFilter("nearest", "nearest")
    return im
end

local SPR = {}

-- ------------------------------------------------------------------ iconos del equipo (7x7)
local ICONO = {}

local function cargarIconos()
    local function i(mapa) return crearSprite(mapa) end
    ICONO.canon = {
        normal = i({"...y...", "..yyy..", "...y...", "..waw..", "..waw..", ".wwaww.", ".g...g."}),
        disperso = i({"y..y..y", ".y.y.y.", "..www..", "..waw..", ".wwaww.", "ww.a.ww", ".g...g."}),
        laser = i({"...c...", "...c...", "..cwc..", "...c...", "..waw..", ".wwaww.", ".g...g."}),
        misiles = i({"...w...", "..wrw..", "..www..", "..waw..", ".wwwww.", ".r.o.r.", "...o..."}),
    }
    ICONO.armadura = {
        chaleco = i({".g...g.", "ggg.ggg", "gvgggvg", "gvvgvvg", "gvvyvvg", "gvvgvvg", ".ggggg."}),
        ion = i({"ccccccc", "cwaaawc", "cwawawc", "cwaaawc", ".cwawc.", "..cwc..", "...c..."}),
        capa = i({".m...m.", ".mmymm.", "mmmmmmm", "mpmmmpm", "mpmmmpm", "mmm.mmm", "mm...mm"}),
        nucleo = i({"..ooo..", ".oyyyo.", "oyywyyo", "oywwwyo", "oyywyyo", ".oyyyo.", "..ooo.."}),
    }
    ICONO.municion = {
        normal = i({"...y...", "..yyy..", "..yyy..", "..ooo..", "..ooo..", "..ooo..", ".ggggg."}),
        perforante = i({"...w...", "...w...", "..www..", "..www..", "..ggg..", "..ggg..", ".ggggg."}),
        explosiva = i({"....y..", "...o...", "..rrr..", ".rrrrr.", ".rwrrr.", ".rrrrr.", "..rrr.."}),
        helada = i({"c..c..c", ".c.c.c.", "..ccc..", "cccwccc", "..ccc..", ".c.c.c.", "c..c..c"}),
    }
    ICONO.perk = {
        ninguno = i({"g.....g", ".g...g.", "..g.g..", "...g...", "..g.g..", ".g...g.", "g.....g"}),
        bombas = i({"....y..", "...o.y.", "..ggg..", ".ggggg.", ".gwggg.", ".ggggg.", "..ggg.."}),
        iman = i({"ww...ww", "rr...rr", "rr...rr", "rr...rr", "rrr.rrr", ".rrrrr.", "..rrr.."}),
        escudo = i({"..aaa..", ".a...a.", "a.w...a", "a.....a", "a.....a", ".a...a.", "..aaa.."}),
        suerte = i({".vv.vv.", "vvvvvvv", ".vvwvv.", "vvvvvvv", ".vv.vv.", "...v...", "....v.."}),
        revivir = i({".rr.rr.", "rrrrrrr", "rrrwrrr", "rrwwwrr", ".rrwrr.", "..rrr..", "...r..."}),
        sabio = i({"..yyy..", ".yywyy.", ".yyyyy.", ".yyyyy.", "..yyy..", "..ggg..", "..ggg.."}),
        criogeno = i({"c..y..c", ".c.w.c.", "..cwc..", "ywwywwy", "..cwc..", ".c.w.c.", "c..y..c"}),
    }
    -- MaximotOS: iconos de lo DIVINO SS nuevo
    ICONO.armadura.egida = i({"yyyyyyy", "ywwwwwy", "ywyyywy", "ywywywy", ".ywywy.", "..ywy..", "...y..."})
    ICONO.municion.estelar = i({"...w...", "..wyw..", "wwyyyww", ".yyyyy.", "..yoy..", ".yy.yy.", "y.....y"})
end

-- dibuja el icono centrado en (cx, cy) con escala esc; false si no hay icono
local function dibujarIcono(cat, id, cx, cy, esc)
    local im = ICONO[cat] and ICONO[cat][id]
    if not im then return false end
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(im, math.floor(cx - im:getWidth() * esc / 2), math.floor(cy - im:getHeight() * esc / 2), 0, esc, esc)
    return true
end

local function cargarSprites()
    -- naves: cada una con un tono oscuro (letra MAYUSCULA) para dar volumen y brillo blanco arriba
    SPR.maximot = crearSprite({
        "....w....",
        "...wcw...",
        "...wAw...",
        "..wwaww..",
        ".rWwawWr.",
        "rRwcwcwRr",
        "rR.WWW.Rr",
        "R..o.o..R",
    })
    SPR.halcon = crearSprite({
        "....c....",
        "....w....",
        "...cwc...",
        "..cCwCc..",
        ".cC.a.Cc.",
        "cC..A..Cc",
        "C...o...C",
    })
    SPR.tortuga = crearSprite({
        "...vvvvv...",
        "..vwVvVwv..",
        ".vVvvVvvVv.",
        "vvGvVwVvGvv",
        "VvGvvVvvGvV",
        ".VvVo.oVvV.",
        "..V.....V..",
    })
    SPR.fenix = crearSprite({
        "....y....",
        "...yry...",
        "o..rRr..o",
        "Oo.rwr.oO",
        "OoorRrooO",
        ".OorRroO.",
        "..o.y.o..",
    })
    SPR.titan = crearSprite({
        "....mmm....",
        "...mmwmm...",
        "..mMmwmMm..",
        "GmmMmmmMmmG",
        "GmmawamMmmG",
        "GMmmmmmmmMG",
        ".G.Mm.mM.G.",
        ".G.o...o.G.",
    })
    SPR.rayo = crearSprite({
        "....y....",
        "...ywy...",
        "...yaY...",
        "..y.w.Y..",
        ".y..w..Y.",
        "y...A...Y",
        "....o....",
    })
    SPR.escarabajo = crearSprite({
        "..A...A..",
        "...aaa...",
        "..aVvVa..",
        ".aVvwvVa.",
        "aVvvwvvVa",
        ".aVVvVVa.",
        "a.A.o.A.a",
    })
    SPR.cometa = crearSprite({
        "....w....",
        "...wcw...",
        "..wcCcw..",
        "..cCwCc..",
        "...CcC...",
        "..o.c.o..",
        ".o..o..o.",
    })
    SPR.fantasma = crearSprite({
        "...www...",
        "..wwwwW..",
        ".wwmwmwW.",
        ".wwwwwwW.",
        ".wwWwWwW.",
        ".wwgwgwW.",
        ".W.w.W.W.",
    })
    SPR.dragon = crearSprite({
        ".V.....V.",
        "vV..r..Vv",
        "vvVrRrVvv",
        ".vVrwrVv.",
        "..VrRrV..",
        "...RrR...",
        "...o.o...",
    })
    SPR.estrella = crearSprite({
        "....y....",
        "....w....",
        "...yYy...",
        "yyyYwYyyy",
        ".YyywyyY.",
        "..YyyyY..",
        ".yY.o.Yy.",
        "yY.....Yy",
    })
    SPR.pulsar = crearSprite({
        "....p....",
        "...pcp...",
        "..pPcPp..",
        ".pP.w.Pp.",
        "pP.pwp.Pp",
        "P..PpP..P",
        "...o.o...",
    })
    SPR.ayudante = crearSprite({
        "..c..",
        ".cwc.",
        "cCwCc",
        "C.o.C",
    })
    -- enemigos
    SPR.bicho = crearSprite({
        ".v.....v.",
        "..V...V..",
        ".vVvvvVv.",
        "vVwrvrwVv",
        "vvVvvvVvv",
        "V.v...v.V",
        "..V...V..",
    })
    SPR.zigzag = crearSprite({
        "..ppp..",
        ".pPpPp.",
        "pwPpPwp",
        "PpppppP",
        ".P.p.P.",
        "P.....P",
    })
    SPR.tirador = crearSprite({
        "...o...",
        "..oYo..",
        ".oywyo.",
        "OoooooO",
        "O.oOo.O",
        "...O...",
    })
    SPR.kamikaze = crearSprite({
        "R.....R",
        "rR...Rr",
        ".rrwrr.",
        "..rRr..",
        "...R...",
    })
    -- MaximotOS: sprites de los enemigos nuevos
    SPR.divisor = crearSprite({
        "..y...y..",
        "...Y.Y...",
        ".yyyyyyy.",
        "yYwyYywYy",
        "yyyyYyyyy",
        ".Y.yYy.Y.",
        "Y..Y.Y..Y",
        "...Y.Y...",
    })
    SPR.mini = crearSprite({
        "y...y",
        ".yYy.",
        "ywYwy",
        ".Y.Y.",
    })
    SPR.escudero = crearSprite({
        "ccccccccc",
        "cCcCcCcCc",
        ".aaaaaaa.",
        "aAwaAawAa",
        "aaaaAaaaa",
        ".A.aAa.A.",
        "..A...A..",
    })
    SPR.orbitador = crearSprite({
        "...ggg...",
        ".gGpppGg.",
        ".gpPwPpg.",
        "gpPwwwPpg",
        "gpPwwwPpg",
        "gpPPwPPpg",
        ".gpPPPpg.",
        ".gGpppGg.",
        "...ggg...",
    })
    SPR.ovni = crearSprite({
        "....www....",
        "...wcccw...",
        ".YyyyyyyyY.",
        "YyrYyoYryyY",
        ".YYYYYYYYY.",
        "..o..o..o..",
    })
    SPR.meteoro = crearSprite({
        "..GGG..",
        ".GgWgG.",
        "GgggGgG",
        "GgGgggG",
        "GggggOG",
        ".GgOoG.",
        "..GoG..",
    })
    SPR.tanque = crearSprite({
        "..mmmmmmm..",
        ".mMmmmmmMm.",
        "mmwwmMmwwmm",
        "mmwamMmwamm",
        "MmmmmmmmmmM",
        "M.mM.m.Mm.M",
        "M..M...M..M",
    })
    SPR.jefe = crearSprite({
        "......rrrrrrrrr......",
        "....rrrrrrrrrrrrr....",
        "...rrooooooooooorr...",
        "..rrooyyyyyyyyyoorr..",
        ".rrooywwyyyyywwyoorr.",
        "rrrooywwyyyyywwyoorrr",
        "rrroooyyyyyyyyyooorrr",
        "rr.rrooooooooooorr.rr",
        "r...rrr.rrrrr.rrr...r",
        "r....r...r.r...r....r",
        ".........r.r.........",
    })
    -- jefes: 3 formas que cambian de color en cada capitulo
    local formas = {
        {mapa = {
            "......rrrrrrrrr......",
            "....rrrrrrrrrrrrr....",
            "...rrooooooooooorr...",
            "..rrooyyyyyyyyyoorr..",
            ".rrooywwyyyyywwyoorr.",
            "rrrooywwyyyyywwyoorrr",
            "rrroooyyyyyyyyyooorrr",
            "rr.rrooooooooooorr.rr",
            "r...rrr.rrrrr.rrr...r",
            "r....r...r.r...r....r",
            ".........r.r.........",
        }, letra = "r"},
        {mapa = {
            "........ppppp........",
            ".....ppppppppppp.....",
            "...ppppwwwwwwwpppp...",
            "..pppwwwaaaaawwwppp..",
            ".ppppwwaaayaaawwpppp.",
            ".ppppwwwaaaaawwwpppp.",
            "..pppppwwwwwwwppppp..",
            "...p.p.ppppppp.p.p...",
            "..p..p..p...p..p..p..",
            ".p...p..p...p..p...p.",
            "p....p...p.p...p....p",
        }, letra = "p"},
        {mapa = {
            "g........ggg........g",
            "gg......gmmmg......gg",
            "ggg...gmmmmmmmg...ggg",
            ".gggggmmwmmmwmmggggg.",
            "..ggmmmwwmmmwwmmmgg..",
            "...gmmmmmmmmmmmmmg...",
            "....gmmmrmmmrmmmg....",
            ".....ggmmmmmmmgg.....",
            "......g.g.g.g.g......",
            ".....g..g.g.g..g.....",
            "....g...g...g...g....",
        }, letra = "m"},
    }
    local coloresJefe = {"v", "p", "o", "a", "r", "c", "m", "y", "g"}
    SPR.jefes = {}
    for n = 1, 9 do
        local f = formas[(n - 1) % 3 + 1]
        local mapa = {}
        for i, fila in ipairs(f.mapa) do mapa[i] = (fila:gsub(f.letra, coloresJefe[n])) end
        SPR.jefes[n] = crearSprite(mapa)
    end
    SPR.jefe = SPR.jefes[1]
    SPR.rey = crearSprite({
        "......y...y...y...y...y......",
        "......yy.yyy.yyy.yyy.yy......",
        "......yyyyyyyyyyyyyyyyy......",
        "....mmmmmmmmmmmmmmmmmmmmm....",
        "..mmmmmwwwmmmmmmmmmwwwmmmmm..",
        ".mmmmmwrrwwmmmmmmmwwrrwmmmmm.",
        "mmmmmmwwwmmmmmmmmmmmwwwmmmmmm",
        "mmgmmmmmmmmmmmmmmmmmmmmmmmgmm",
        "mmggmmmmmmrrrrrrrrrmmmmmmggmm",
        ".mmggmmmmrwrwrwrwrwrmmmmggmm.",
        "..mmgggmmmmmmmmmmmmmmmgggmm..",
        "...m..ggg.mmmmmmmmm.ggg..m...",
        "..m...g.g..m.m.m.m..g.g...m..",
        ".m....g.g...........g.g....m.",
        "m.....g.g...........g.g.....m",
    })
    SPR.corona = crearSprite({
        "...y.y.y...",
        "...yyyyy...",
        "....ywy....",
        "...yyryy...",
        "..yyyyyyy..",
        ".yyywwwyyy.",
        "yyy.yyy.yyy",
        "y...o.o...y",
    })
    -- MaximotOS: nave DIVINA SS
    SPR.supernova = crearSprite({
        ".....w.....",
        "....wyw....",
        "...ywcwy...",
        "m.yywcwyy.m",
        "myyyywyyyym",
        "mYy.ywy.yYm",
        ".m..yYy..m.",
        "....o.o....",
    })
    SPR.cofre = crearSprite({
        ".ooooooooooo.",
        "oyyyyyyyyyyyo",
        "oyoooooooooyo",
        "ooooooooooooo",
        "oyyyyywyyyyyo",
        "oyoooowooooyo",
        "oyoooooooooyo",
        "ooooooooooooo",
    })
    SPR.llave = crearSprite({
        ".yy.....",
        "y..yyyyy",
        "y..y.y.y",
        ".yy.....",
    })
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
    SFX.disparo   = generar(0.07, function(t, p) return cuadrada(900 - 600 * p, t) end, 0.08)
    SFX.explosion = generar(0.3, function() return rnd() * 2 - 1 end, 0.3)
    SFX.golpe     = generar(0.04, function(t) return cuadrada(220, t) end, 0.1)
    SFX.objeto    = generar(0.22, function(t, p)
        local notas = {523, 659, 784, 1046}
        return cuadrada(notas[math.min(4, math.floor(p * 4) + 1)], t)
    end, 0.15)
    SFX.nivel     = generar(0.5, function(t, p)
        local notas = {392, 523, 659, 784, 1046, 1318}
        return cuadrada(notas[math.min(6, math.floor(p * 6) + 1)], t)
    end, 0.18)
    SFX.bomba     = generar(0.8, function(t, p) return (rnd() * 2 - 1) * (1 - p) + cuadrada(60, t) * 0.5 end, 0.4)
    SFX.muerte    = generar(0.7, function(t, p) return cuadrada(400 - 350 * p, t) end, 0.25)
    SFX.jefe      = generar(0.6, function(t, p) return cuadrada(110 + 40 * math.sin(p * 30), t) end, 0.25)
    SFX.laser     = generar(0.35, function(t, p) return cuadrada(1400 - 900 * p, t) * 0.6 + (rnd() - 0.5) * 0.4 end, 0.12)
    SFX.menu      = generar(0.04, function(t) return cuadrada(660, t) end, 0.08)
    SFX.xp        = generar(0.05, function(t, p) return cuadrada(1200 + 600 * p, t) end, 0.06)
    SFX.cofre     = generar(1.0, function(t, p)
        local notas = {523, 587, 659, 698, 784, 880, 988, 1046}
        return cuadrada(notas[math.min(8, math.floor(p * 8) + 1)], t)
    end, 0.15)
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

local function cargarMusica()
    local _ = false
    -- MENU: alegre, Do mayor
    MUS.menu = componer(112,
        {0,_,4,_,7,_,4,_, 5,_,9,_,12,_,9,_, 7,_,4,_,0,_,4,_, 2,_,_,_,_,_,_,_,
         0,_,4,_,7,_,12,_, 11,_,7,_,4,_,7,_, 5,_,4,_,2,_,_,_, 0,_,_,_,_,_,_,_},
        523.25,
        {0,_,12,_,0,_,12,_, 5,_,17,_,5,_,17,_, 0,_,12,_,0,_,12,_, 7,_,19,_,7,_,19,_,
         0,_,12,_,0,_,12,_, 7,_,19,_,7,_,19,_, 5,_,17,_,5,_,17,_, 0,_,12,_,0,_,12,_},
        130.81, false)
    -- BATALLA: energica, La menor
    MUS.batalla = componer(150,
        {0,_,0,3,_,5,_,7, _,5,3,_,0,_,_,_, -2,_,-2,0,_,3,_,5, _,3,0,_,-2,_,_,_,
         0,_,0,3,_,5,_,7, _,10,8,_,7,_,5,_, 3,_,5,_,7,_,3,_, 0,_,_,_,_,_,_,_},
        440,
        {0,0,12,0,0,12,0,12, 0,0,12,0,0,12,0,12, -4,-4,8,-4,-4,8,-4,8, -2,-2,10,-2,-2,10,-2,10},
        110, true)
    -- JEFE: tenso y rapido
    MUS.jefe = componer(170,
        {0,1,0,_,0,1,0,_, 3,1,0,_,-1,_,_,_, 0,1,0,_,0,1,0,_, 6,5,3,1,0,_,_,_,
         12,_,11,_,10,_,9,_, 8,_,7,_,6,_,5,_, 3,1,0,_,3,1,0,_, 6,_,5,_,3,_,1,_},
        440,
        {0,12,0,12,0,12,0,12, 1,13,1,13,0,12,0,12},
        55, true)
    -- MaximotOS: mas canciones de batalla, una distinta segun el planeta (antes siempre la misma)
    -- BATALLA 2: rapida y alegre, Re mayor
    MUS.batalla2 = componer(160,
        {0,_,4,7,_,4,9,_, 7,_,4,_,2,_,_,_, 0,_,4,7,_,12,11,_, 9,_,7,_,_,_,_,_,
         5,_,9,12,_,9,14,_, 12,_,9,_,7,_,_,_, 4,_,7,_,9,_,11,_, 12,_,_,_,_,_,_,_},
        587.33,
        {0,0,12,0,7,7,19,7, 5,5,17,5,7,7,19,7},
        146.83, true)
    -- BATALLA 3: misteriosa, Mi menor
    MUS.batalla3 = componer(132,
        {0,_,3,_,7,_,10,_, 8,_,7,_,3,_,_,_, 0,_,3,_,7,_,12,_, 10,_,8,_,7,_,_,_,
         5,_,8,_,12,_,8,_, 7,_,3,_,2,_,_,_, 0,_,2,3,_,2,0,_, -1,_,_,_,_,_,_,_},
        329.63,
        {0,_,0,_,0,_,0,12, -4,_,-4,_,-4,_,-4,8, -2,_,-2,_,-2,_,-2,10, -5,_,-5,_,-1,_,-1,11},
        82.41, true)
    -- BATALLA 4: heroica, Sol mayor
    MUS.batalla4 = componer(144,
        {7,_,_,7,9,_,11,_, 12,_,11,_,9,_,7,_, 4,_,_,4,7,_,9,_, 7,_,_,_,_,_,_,_,
         7,_,_,7,9,_,11,_, 12,_,14,_,16,_,14,_, 12,_,11,_,9,_,11,_, 12,_,_,_,_,_,_,_},
        392,
        {0,7,12,7,0,7,12,7, -3,4,9,4,-3,4,9,4, -7,0,5,0,-7,0,5,0, -5,2,7,2,-5,2,7,2},
        98, true)
    -- JEFE 2: pesado, Re menor
    MUS.jefe2 = componer(180,
        {0,_,0,_,3,_,0,_, 6,_,5,_,3,_,0,_, 0,_,0,_,3,_,0,_, 8,_,7,_,6,_,5,_,
         12,_,10,_,8,_,7,_, 6,_,5,_,3,_,2,_, 0,1,0,1,0,1,0,1, 0,_,_,_,_,_,_,_},
        293.66,
        {0,0,0,12,0,0,0,12, 1,1,1,13,1,1,1,13},
        73.42, true)
    -- FINAL: triunfal
    MUS.final = componer(100,
        {0,_,_,4,_,_,7,_, 12,_,_,_,11,_,12,_, 14,_,_,12,_,_,11,_, 12,_,_,_,_,_,_,_,
         9,_,_,7,_,_,5,_, 4,_,_,_,5,_,7,_, 9,_,7,_,5,_,4,_, 0,_,_,_,_,_,_,_},
        523.25,
        {0,_,7,_,12,_,7,_, 0,_,7,_,12,_,7,_, 5,_,12,_,17,_,12,_, 7,_,14,_,19,_,14,_},
        130.81, true)
end

local function musica(nombre)
    local src = nombre and MUS[nombre] or nil
    if src == musicaActual then return end
    if musicaActual then musicaActual:stop() end
    musicaActual = src
    if src then src:setVolume(0.7); src:play() end
end

-- ------------------------------------------------------------------ catalogos (se desbloquean en cofres)
-- cada nave tiene una ventaja y una desventaja
-- calor = cuanto se calienta el canon, caparazon = probabilidad de bloquear un golpe
local NAVES = {
    maximot = {nombre = "MAXIMOT", desc = "EQUILIBRADA",                vel = 85,  vidas = 3, dano = 1,    multi = 1},
    halcon  = {nombre = "HALCON",  desc = "MUY RAPIDA, PERO 2 VIDAS",   vel = 120, vidas = 2, dano = 1,    multi = 1},
    tortuga = {nombre = "TORTUGA", desc = "LENTA, CAPARAZON BLOQUEA 35%", vel = 58, vidas = 5, dano = 1,   multi = 1, caparazon = 0.35},
    fenix   = {nombre = "FENIX",   desc = "DOBLE DISPARO, -20% DANO",   vel = 90,  vidas = 3, dano = 0.8,  multi = 2},
    titan   = {nombre = "TITAN",   desc = "DANO X2, LENTA, TIRA LENTO", vel = 68,  vidas = 4, dano = 2,    multi = 1, cad = 1.25},
    rayo       = {nombre = "RAYO",       desc = "LA MAS VELOZ, PERO 2 VIDAS",  vel = 145, vidas = 2, dano = 1,    multi = 1, cad = 0.85},
    escarabajo = {nombre = "ESCARABAJO", desc = "AYUDANTE, -15% DANO",         vel = 80,  vidas = 4, dano = 0.85, multi = 1, ayudante = 1},
    cometa     = {nombre = "COMETA",     desc = "TIRA RAPIDO, SE CALIENTA",    vel = 95,  vidas = 3, dano = 0.8,  multi = 1, cad = 0.6, calor = 1.4},
    fantasma   = {nombre = "FANTASMA",   desc = "INVISIBLE AL GOLPE, 2 VIDAS", vel = 100, vidas = 2, dano = 1,    multi = 1, fantasma = true},
    dragon     = {nombre = "DRAGON",     desc = "TRIPLE, SE CALIENTA MAS",     vel = 80,  vidas = 3, dano = 0.9,  multi = 3, calor = 1.3},
    estrella   = {nombre = "ESTRELLA",   desc = "IMAN +20% EXP, -15% DANO",    vel = 90,  vidas = 3, dano = 0.85, multi = 1, iman = 60, xp = 1.2},
    pulsar     = {nombre = "PULSAR",     desc = "LASER, PERO 2 VIDAS",         vel = 90,  vidas = 2, dano = 1,    multi = 1, laser = 1},
    corona     = {nombre = "CORONA",     desc = "SECRETA: DEL CAMPEON",        vel = 115, vidas = 5, dano = 1.5,  multi = 2, cad = 0.85, iman = 30, secreta = true},
    -- MaximotOS (idea de Maximo): nave DIVINA SS, solo en cofres MAXIMOT y GALAXIA
    supernova  = {nombre = "SUPERNOVA",  desc = "DIVINA: TRIPLE, VELOZ, 5 VIDAS", vel = 125, vidas = 5, dano = 1.8, multi = 3, cad = 0.8, iman = 40, caparazon = 0.2, divino = true},
}
-- ARMAS y ARMADURAS tienen rareza: C, B, A, S, S UNICO (desbloquea su poder especial),
-- y las rarisimas MITICO, CELESTIAL y DIVINO SS (la maxima)
local CANONES = {
    normal   = {nombre = "BLASTER",  desc = "DISPARO RECTO",      unico = "+2 BALAS"},
    disperso = {nombre = "DISPERSO", desc = "ABANICO ANCHO",      unico = "+3 BALAS"},
    laser    = {nombre = "LASER",    desc = "RAPIDO Y ATRAVIESA", unico = "ATRAVIESA TODO"},
    misiles  = {nombre = "MISILES",  desc = "BUSCAN ENEMIGOS",    unico = "MISILES EXPLOSIVOS"},
}
local ARMADURAS = {
    chaleco = {nombre = "CHALECO",    desc = "VIDAS EXTRA",          unico = "+ESCUDO AL EMPEZAR"},
    ion     = {nombre = "ESCUDO ION", desc = "ESCUDO AUTOMATICO",    unico = "ESCUDO MAS LARGO"},
    capa    = {nombre = "CAPA",       desc = "MAS INVENCIBILIDAD",   unico = "ESQUIVA 25% BALAS"},
    nucleo  = {nombre = "NUCLEO",     desc = "BOMBAS QUE SE RECARGAN", unico = "BOMBA CADA 15 SEG"},
    -- MaximotOS (idea de Maximo): escudo DIVINO SS, siempre sale en la rareza maxima
    egida   = {nombre = "EGIDA",      desc = "ESCUDO DIVINO CADA 4 SEG", unico = "ESQUIVA 35% BALAS", divino = true},
}
local RAREZA = {
    {n = "C",       col = C.gris,    mult = 1.0},
    {n = "B",       col = C.verde,   mult = 1.2},
    {n = "A",       col = C.azul,    mult = 1.45},
    {n = "S",       col = C.naranja, mult = 1.75},
    {n = "S UNICO", col = C.rosa,    mult = 2.2,  corto = "SU", arco = true},
    {n = "MITICO",    col = C.rojo,     mult = 2.7, corto = "MIT"},
    {n = "CELESTIAL", col = C.cian,     mult = 3.3, corto = "CEL"},
    {n = "DIVINO SS", col = C.amarillo, mult = 4.2, corto = "SS", divino = true},
}
local R_UNICO, R_MAX = 5, #RAREZA
-- repetidos que hacen falta para subir desde cada rareza (las altas cuestan mas)
local REPETIDOS = {3, 3, 3, 3, 5, 7, 10}
-- oro brillante para DIVINO SS
local DORADO = {C.amarillo, C.blanco, C.amarillo, C.naranja}
local CON_RAREZA = {canon = true, armadura = true}
local MUNICIONES = {
    normal     = {nombre = "NORMAL",     desc = "SIN EFECTO",          col = C.amarillo},
    perforante = {nombre = "PERFORANTE", desc = "ATRAVIESA 2 ENEMIGOS", col = C.blanco},
    explosiva  = {nombre = "EXPLOSIVA",  desc = "DANO EN AREA",        col = C.naranja},
    helada     = {nombre = "HELADA",     desc = "CONGELA ENEMIGOS",    col = C.cian},
    -- MaximotOS (idea de Maximo): municion DIVINA SS
    estelar    = {nombre = "ESTELAR",    desc = "ATRAVIESA, EXPLOTA Y CONGELA", col = C.amarillo, divino = true},
}
local PERKS = {
    ninguno = {nombre = "NINGUNO", desc = "SIN PERK"},
    bombas  = {nombre = "BOMBERO", desc = "+2 BOMBAS AL EMPEZAR"},
    iman    = {nombre = "IMAN",    desc = "ATRAE TODO DE LEJOS"},
    escudo  = {nombre = "ESCUDO",  desc = "EMPIEZAS CON ESCUDO"},
    suerte  = {nombre = "SUERTE",  desc = "+50% OBJETOS"},
    revivir = {nombre = "REVIVIR", desc = "REVIVES 1 VEZ"},
    sabio   = {nombre = "SABIO",   desc = "+30% EXPERIENCIA"},
    -- perk DIVINO SS: solo sale en el cofre MAXIMOT (0.5%)
    criogeno = {nombre = "CRIOGENO", desc = "CANON -70% CALOR, ENFRIA X2", unico = "CANON -70% CALOR, ENFRIA X2", divino = true},
}
local ORDEN = {
    nave     = {"maximot", "halcon", "tortuga", "fenix", "titan", "rayo", "escarabajo", "cometa", "fantasma", "dragon", "estrella", "pulsar", "corona", "supernova"},
    canon    = {"normal", "disperso", "laser", "misiles"},
    armadura = {"chaleco", "ion", "capa", "nucleo", "egida"},
    municion = {"normal", "perforante", "explosiva", "helada", "estelar"},
    perk     = {"ninguno", "bombas", "iman", "escudo", "suerte", "revivir", "sabio", "criogeno"},
}
local CATALOGO = {nave = NAVES, canon = CANONES, armadura = ARMADURAS, municion = MUNICIONES, perk = PERKS}
local NOMBRE_CAT = {nave = "NAVE", canon = "ARMA", armadura = "ARMADURA", municion = "MUNICION", perk = "PERK"}
local CATEGORIAS = {"nave", "canon", "armadura", "municion", "perk"}

-- ------------------------------------------------------------------ guardado
local save

local function porDefecto()
    return {
        llaves = 0, nivelMax = 1, recordInfinito = 0, mejorTiempo = 0, recordNiveles = 0,
        oro = 0, cuentaXP = 0, cuentaNivel = 1, sonido = true, musica = true,
        talentos = {},
        tiene = {nave = {maximot = true}, canon = {normal = true}, armadura = {chaleco = true}, municion = {normal = true}, perk = {ninguno = true}},
        equipo = {nave = "maximot", canon = "normal", armadura = "chaleco", municion = "normal", perk = "ninguno"},
        rareza = {canon = {normal = 1}, armadura = {chaleco = 1}},
        fragmentos = {canon = {}, armadura = {}},
        -- prestigio: sube cuando el arma/armadura ya es DIVINO SS (10 niveles) o con perks repetidos (5)
        prestigio = {canon = {}, armadura = {}, perk = {}},
        fragPrestigio = {canon = {}, armadura = {}},
        -- MaximotOS: logros y cuentas para los logros
        logros = {},
        cuenta = {enemigos = 0, jefes = 0, ovnis = 0, meteoros = 0, mejorCombo = 0},
    }
end

local function rarezaDe(cat, id)
    if not CON_RAREZA[cat] then return nil end
    local r = tonumber(save.rareza[cat] and save.rareza[cat][id]) or 1
    return math.max(1, math.min(R_MAX, math.floor(r)))
end

K.PRESTIGIO_MAX, K.PRESTIGIO_PERK_MAX = 10, 5
local function prestigioDe(cat, id)
    local t = save.prestigio and save.prestigio[cat]
    local maxp = (cat == "perk") and K.PRESTIGIO_PERK_MAX or K.PRESTIGIO_MAX
    return math.max(0, math.min(maxp, math.floor(tonumber(t and t[id]) or 0)))
end
-- con prestigio el arma o armadura evoluciona: EVO (5) y OMEGA (10)
local function nombreEvo(cat, id)
    local item = CATALOGO[cat][id]
    local p = prestigioDe(cat, id)
    if cat ~= "perk" and p >= 10 then return item.nombre .. " OMEGA"
    elseif cat ~= "perk" and p >= 5 then return item.nombre .. " EVO" end
    return item.nombre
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
    love.filesystem.write("guardado.lua", "return " .. serializar(save))
end

local function cargarGuardado()
    save = porDefecto()
    if love.filesystem.getInfo("guardado.lua") then
        local ok, datos = pcall(function() return love.filesystem.load("guardado.lua")() end)
        if ok and type(datos) == "table" then
            for k, v in pairs(datos) do
                if type(v) == "table" and type(save[k]) == "table" then
                    for k2, v2 in pairs(v) do save[k][k2] = v2 end
                else
                    save[k] = v
                end
            end
        end
    end
end

-- ------------------------------------------------------------------ estado general
local estado = "lobby"   -- lobby | jugando | pausa | mejora | gameover | victoria
local tiempo = 0
local temblor = 0
local pausaSel = 1
local cofre = nil        -- animacion de cofre {t, premio}
local mejoraOpciones, mejoraSel, mejoraEspera = {}, 1, 0

local j, run
local balas, balasEnemigas, enemigos, objetos, particulas, textos, estrellas
local jefeActivo

-- ------------------------------------------------------------------ utilidades
local function choca(a, b)
    return math.abs(a.x - b.x) * 2 < (a.w + b.w) and math.abs(a.y - b.y) * 2 < (a.h + b.h)
end

K.PARTICULAS_MAX = 350
local function explotar(x, y, n, colores)
    colores = colores or ARCOIRIS
    -- limite de particulas para que la consola no se alente con muchas explosiones juntas
    n = math.min(n, K.PARTICULAS_MAX - #particulas)
    for _ = 1, n do
        local ang = rnd() * math.pi * 2
        local v = 20 + rnd() * 60
        particulas[#particulas + 1] = {
            x = x, y = y, vx = math.cos(ang) * v, vy = math.sin(ang) * v,
            vida = 0.3 + rnd() * 0.5, col = colores[rnd(#colores)],
        }
    end
end

local function flotante(s, x, y, col)
    textos[#textos + 1] = {s = s, x = x, y = y, vida = 0.9, col = col or C.amarillo}
end

local function aviso(s1, s2, dur)
    run.aviso = {s1 = s1, s2 = s2, t = dur or 2.2}
end

local function crearEstrellas()
    estrellas = {}
    for i = 1, 70 do
        local capa = rnd(1, 3)
        estrellas[i] = {
            x = rnd() * W, y = rnd() * H, v = 8 * capa + rnd() * 6, capa = capa,
            col = ARCOIRIS[rnd(#ARCOIRIS)],
        }
    end
end

-- dificultad actual (1, 2, 3...)
local function dificultad()
    if run.modo == "infinito" then return run.tier end
    -- return run.nivel
    -- MaximotOS (idea de Maximo): en MODO DIFICIL el planeta 1 es como el planeta 10
    return run.nivel + (run.dificil and 9 or 0)
end

-- ------------------------------------------------------------------ nueva partida
local function nuevaPartida(modo, nivel, dificil)
    local eq = save.equipo
    local nave = NAVES[eq.nave] or NAVES.maximot
    local tl = save.talentos
    local rArma, rArm = rarezaDe("canon", eq.canon), rarezaDe("armadura", eq.armadura)
    local pArma, pArm, pPerk = prestigioDe("canon", eq.canon), prestigioDe("armadura", eq.armadura), prestigioDe("perk", eq.perk)
    j = {
        x = W / 2, y = H - 24, w = 7, h = 6,
        nave = eq.nave, canon = eq.canon, municion = eq.municion, perk = eq.perk, armadura = eq.armadura,
        rArma = rArma, rArmadura = rArm, armaUnica = (rArma >= R_UNICO), armaduraUnica = (rArm >= R_UNICO),
        velBase = nave.vel * (1 + 0.06 * (tl.motor or 0)), vidas = nave.vidas + (tl.salud or 0),
        danoBase = nave.dano * RAREZA[rArma].mult * (1 + 0.15 * (tl.ataque or 0)) * (1 + 0.12 * pArma),
        multi = nave.multi + math.floor(pArma / 3), pArma = pArma, pArm = pArm, pPerk = pPerk,
        bombas = 2, cadencia = 0, escudo = 0, rapido = 0, poder = 0, invencible = 2,
        nivel = 1, xp = 0, xpSig = 8, xpTiempo = 0,
        -- mejoras dentro de la partida
        m = {disparo = 0, ayudante = 0, laser = 0, cadencia = 0, velocidad = 0, dano = 0, iman = 0, misil = 0, enfriador = 0, teledirigida = 0, tamano = 0},  -- tamano: idea de Maximo
        timerAyudante = 0, timerMisil = 0, laserCarga = 0, laserActivo = 0, calor = 0, sobrecalentado = 0,
        timerArmadura = 0, evo = {}, pres = {}, presTotal = 0,
        revivir = (eq.perk == "revivir") and (1 + math.floor(pPerk / 3)) or 0,
        cadNave = nave.cad or 1, imanNave = nave.iman or 0, xpNave = nave.xp or 1, fantasma = nave.fantasma,
        calorNave = nave.calor or 1, caparazon = nave.caparazon or 0,
    }
    j.m.ayudante = nave.ayudante or 0
    j.m.laser = nave.laser or 0
    if j.armaUnica and (j.canon == "normal" or j.canon == "disperso") then
        j.multi = j.multi + ((j.canon == "normal") and 2 or 3)
    end
    -- armadura
    if j.armadura == "chaleco" then
        j.vidas = j.vidas + ({1, 1, 2, 2, 3, 3, 4, 5})[rArm]
        if j.armaduraUnica then j.escudo = 12 end
    elseif j.armadura == "nucleo" then
        j.bombas = j.bombas + ({1, 1, 2, 2, 3, 3, 4, 5})[rArm]
    end
    if j.perk == "bombas" then j.bombas = j.bombas + 2 + pPerk end
    if j.perk == "escudo" then j.escudo = 20 + 5 * pPerk end
    -- prestigio de armadura: +1 vida cada 3 niveles y escudo al empezar desde EVO
    j.vidas = j.vidas + math.floor(pArm / 3)
    if pArm >= 5 then j.escudo = math.max(j.escudo, 8 + pArm) end
    balas, balasEnemigas, enemigos, objetos, particulas, textos = {}, {}, {}, {}, {}, {}
    jefeActivo = nil
    run = {
        modo = modo, t = 0, tier = 1, puntos = 0, jefes = 0,
        timerSalida = 1.5, jefePendiente = false,
        nivel = nivel or 1, oleada = 0, oleadasNivel = 0, porSalir = 0, nivelListo = 0,
        aviso = nil, nuevoRecord = false,
        dificil = (modo == "niveles") and dificil or nil,
    }
    if modo == "infinito" then
        aviso("MODO INFINITO", "CADA 30 SEG MAS DIFICIL", 2.5)
    elseif run.dificil then
        aviso("MODO DIFICIL", "PLANETA " .. run.nivel .. " - MUCHO CUIDADO", 2.5)
    end
    estado = "jugando"
end

local function stats()
    local vel = j.velBase * (1 + 0.12 * j.m.velocidad) * (j.evo.velocidad and 1.3 or 1)
    local dano = (j.danoBase + j.m.dano * 0.5) * (j.evo.dano and 1.3 or 1) * (1 + 0.04 * j.presTotal)
    local multi = j.multi + j.m.disparo + ((j.poder > 0) and 1 or 0)
    -- cada bala extra dispara un poco mas lento (+7% por nivel)
    local cad = 0.16 * (0.85 ^ j.m.cadencia) * (1 + 0.07 * j.m.disparo)
    if j.canon == "disperso" then cad = cad * 1.15
    elseif j.canon == "laser" then cad = cad * 0.6
    elseif j.canon == "misiles" then cad = cad * 1.4 end
    cad = cad * j.cadNave
    if j.rapido > 0 then cad = cad * 0.75 end
    local iman = 18 + 25 * j.m.iman + ((j.perk == "iman") and (60 + 20 * j.pPerk) or 0) + 10 * (save.talentos.iman or 0) + j.imanNave
    if j.evo.iman then iman = 999 end
    return vel, dano, math.min(9, multi), cad, iman
end

-- ------------------------------------------------------------------ mejoras al subir de nivel
local MEJORAS = {
    {id = "disparo",   nombre = "DISPARO +1", desc = "+1 BALA, DISPARA MAS LENTO", max = 6,  col = C.rojo},
    {id = "ayudante",  nombre = "AYUDANTE",   desc = "USA TUS MEJORAS",     max = 2,  col = C.cian},
    {id = "laser",     nombre = "LASER",      desc = "RAYO AUTOMATICO",     max = 4,  col = C.azul},
    {id = "misil",     nombre = "MISILES",    desc = "MISILES QUE PERSIGUEN", max = 4, col = C.naranja},
    {id = "cadencia",  nombre = "CADENCIA",   desc = "MAS RAPIDO, CALIENTA MAS", max = 6,  col = C.amarillo},
    {id = "dano",      nombre = "DANO +",     desc = "BALAS MAS FUERTES",   max = 7,  col = C.rosa},
    {id = "velocidad", nombre = "VELOCIDAD",  desc = "TE MUEVES MAS RAPIDO", max = 4, col = C.verde},
    {id = "iman",      nombre = "IMAN",       desc = "ATRAE OBJETOS",       max = 4,  col = C.morado},
    -- MaximotOS (idea de Maximo): balas mas grandes y fuertes; al evolucionar atraviesan enemigos
    {id = "tamano",    nombre = "BALAS GRANDES", desc = "MAS GRANDES Y FUERTES", max = 4, col = C.naranja},
    {id = "vida",      nombre = "VIDA +1",    desc = "UNA VIDA EXTRA",      max = 99, col = C.verde, rara = 0.25},
    {id = "escudo",    nombre = "ESCUDO",     desc = "ESCUDO 12 SEG",       max = 99, col = C.cian},
    -- MUY RARA: solo aparece en el 6% de las subidas de nivel
    {id = "teledirigida", nombre = "TELEDIRIGIDAS", desc = "TUS BALAS PERSIGUEN ENEMIGOS", max = 3, col = C.cian, rara = 0.4},
    {id = "enfriador", nombre = "ENFRIADOR",  desc = "CANON -45% CALOR",    max = 1,  col = C.cian, rara = 0.06},
}

-- al llegar al maximo, la mejora puede EVOLUCIONAR (una vez) y despues subir de PRESTIGIO (5 veces)
local EVOLUCION = {
    disparo   = "TUS BALAS ATRAVIESAN +1",
    ayudante  = "AYUDANTES DANO X2",
    laser     = "LASER MAS ANCHO Y LARGO",
    misil     = "4 MISILES EXPLOSIVOS",
    cadencia  = "CANON -30% CALOR",
    dano      = "DANO X1.3",
    velocidad = "+30% VELOCIDAD",
    iman      = "ATRAE TODA LA PANTALLA",
    -- teledirigida = "BALAS BUSCADORAS +20% DANO",
    teledirigida = "SON MISILES! +35% DANO",
    tamano    = "BALAS GIGANTES ATRAVIESAN",
}
K.PRESTIGIO_MEJORA = 5

local function abrirMejoras()
    local disponibles = {}
    for _, mj in ipairs(MEJORAS) do
        local nivelActual = j.m[mj.id] or 0
        if nivelActual < mj.max then
            if not mj.rara or rnd() < mj.rara then disponibles[#disponibles + 1] = mj end
        elseif EVOLUCION[mj.id] and not j.evo[mj.id] then
            disponibles[#disponibles + 1] = {id = mj.id, evo = true, nombre = mj.nombre .. " EVO", desc = EVOLUCION[mj.id], max = 99, col = C.amarillo}
        elseif EVOLUCION[mj.id] and (j.pres[mj.id] or 0) < K.PRESTIGIO_MEJORA then
            local n = (j.pres[mj.id] or 0) + 1
            disponibles[#disponibles + 1] = {id = mj.id, pres = n, nombre = mj.nombre .. " P" .. n, desc = "PRESTIGIO: +4% DANO TOTAL", max = 99, col = C.amarillo}
        end
    end
    mejoraOpciones = {}
    for _ = 1, 3 do
        if #disponibles == 0 then break end
        local i = rnd(#disponibles)
        mejoraOpciones[#mejoraOpciones + 1] = table.remove(disponibles, i)
    end
    mejoraSel = 1
    mejoraEspera = 0.25
    estado = "mejora"
    sonar(SFX.nivel)
end

local function aplicarMejora(mj)
    if mj.evo then
        j.evo[mj.id] = true
        flotante("EVOLUCION!", j.x - 18, j.y - 14, C.amarillo)
    elseif mj.pres then
        j.pres[mj.id] = mj.pres
        j.presTotal = j.presTotal + 1
        flotante("PRESTIGIO!", j.x - 18, j.y - 14, C.amarillo)
    elseif mj.id == "vida" then
        j.vidas = math.min(9, j.vidas + 1)
    elseif mj.id == "escudo" then
        j.escudo = 12
    else
        j.m[mj.id] = (j.m[mj.id] or 0) + 1
    end
    j.invencible = math.max(j.invencible, 1)
    estado = "jugando"
end

local function ganarXP(n)
    if j.perk == "sabio" then n = n * (1.3 + 0.07 * j.pPerk) end
    n = n * (1 + 0.1 * (save.talentos.sabiduria or 0)) * j.xpNave
    j.xp = j.xp + n
    if j.xp >= j.xpSig and estado == "jugando" then
        j.xp = j.xp - j.xpSig
        j.nivel = j.nivel + 1
        -- cada nivel cuesta mas orbes que el anterior, y cada vez sube mas
        j.xpSig = math.floor(8 * 1.17 ^ (j.nivel - 1) + 6 * (j.nivel - 1))
        abrirMejoras()
    end
end

-- ------------------------------------------------------------------ objetos que sueltan los aliens
local OBJ = {
    P = {col = C.rojo,     nombre = "PODER"},
    S = {col = C.cian,     nombre = "ESCUDO"},
    R = {col = C.amarillo, nombre = "RAPIDO"},
    B = {col = C.naranja,  nombre = "BOMBA"},
    V = {col = C.verde,    nombre = "VIDA"},
    X = {col = C.azul,     nombre = "+XP"},
    G = {col = C.morado,   nombre = ""},       -- gema: puntos y experiencia
    E = {col = C.verde,    nombre = ""},       -- orbe de experiencia que sueltan los enemigos
}

-- los enemigos sueltan orbes de XP: hay que recogerlos para subir de nivel
K.ORBE_VIDA, K.ORBES_MAX = 5, 70
K.orbesEnPantalla = 0
local function soltarXP(x, y, total, atraer)
    local n = math.max(1, math.min(8, math.ceil(total / 3)))
    local v = total / n
    for _ = 1, n do
        if K.orbesEnPantalla >= K.ORBES_MAX and not atraer then
            -- demasiados orbes: la XP se suma a uno que ya esta (no se pierde y no se alenta el juego)
            for k = #objetos, 1, -1 do
                local o = objetos[k]
                if o.tipo == "E" and not o.muerto then o.xp = o.xp + v; o.tam = 3; break end
            end
        else
            K.orbesEnPantalla = K.orbesEnPantalla + 1
            objetos[#objetos + 1] = {x = x + rnd(-4, 4), y = y + rnd(-3, 3), w = 6, h = 6, vy = 6, vx = rnd(-14, 14),
                                     tipo = "E", xp = v, t = 0, atraer = atraer, tam = (v >= 3) and 3 or 2}
        end
    end
end

local function multiplicadorObjetos()
    local m = 1
    if run.modo == "infinito" then m = math.min(3, 1 + 0.2 * (run.tier - 1))
    else m = 1 + 0.08 * (run.nivel - 1) end
    if j.perk == "suerte" then m = m * (1.5 + 0.1 * j.pPerk) end
    return m * (1 + 0.1 * (save.talentos.fortuna or 0))
end

local function soltarObjeto(x, y, forzar)
    local tipo = forzar
    if not tipo then
        local m = multiplicadorObjetos()
        local r = rnd()
        -- vida extra: rara (0.3%, la suerte casi no la sube); los jefes siempre sueltan una
        if rnd() < 0.003 * math.min(m, 1.5) then tipo = "V"
        -- objetos que salen flotando: raros (cerca de 1 de cada 15 enemigos en total)
        elseif r < 0.015 * m then tipo = "P"
        elseif r < 0.030 * m then tipo = "S"
        elseif r < 0.045 * m then tipo = "R"
        elseif r < 0.057 * m then tipo = "B"
        elseif r < 0.067 * m then tipo = "X"
        elseif r < 0.55 then tipo = "G" end
    end
    if tipo then
        objetos[#objetos + 1] = {x = x, y = y, w = 7, h = 7, vy = 26, tipo = tipo, t = 0}
    end
end

local function recoger(o)
    sonar((o.tipo == "E") and SFX.xp or SFX.objeto)
    if o.tipo == "P" then
        -- PODER: +1 bala por 8 s (ya no es permanente, y no alenta el disparo)
        j.poder = 8
    elseif o.tipo == "S" then j.escudo = math.max(j.escudo, 6)
    elseif o.tipo == "R" then j.rapido = 6
    elseif o.tipo == "B" then j.bombas = math.min(9, j.bombas + 1)
    elseif o.tipo == "V" then j.vidas = math.min(9, j.vidas + 1)
    elseif o.tipo == "X" then ganarXP(j.xpSig * 0.25)
    elseif o.tipo == "G" then run.puntos = run.puntos + 50; ganarXP(1)
    elseif o.tipo == "E" then ganarXP(o.xp or 1)
    end
    if OBJ[o.tipo].nombre ~= "" then flotante(OBJ[o.tipo].nombre, o.x - 8, o.y - 6, OBJ[o.tipo].col) end
end

-- ------------------------------------------------------------------ enemigos
local DEF = {
    bicho    = {w = 9,  h = 7, vida = 1, puntos = 100, vel = 22, xp = 1},
    zigzag   = {w = 7,  h = 6, vida = 1, puntos = 150, vel = 30, xp = 1},
    tirador  = {w = 7,  h = 6, vida = 2, puntos = 200, vel = 26, xp = 2},
    kamikaze = {w = 7,  h = 5, vida = 1, puntos = 250, vel = 35, xp = 2},
    tanque   = {w = 11, h = 7, vida = 6, puntos = 400, vel = 14, xp = 4},
    -- MaximotOS: enemigos nuevos (para que no sea siempre lo mismo)
    divisor   = {w = 9, h = 8, vida = 3, puntos = 300, vel = 20, xp = 3},   -- al morir se parte en 2 minis
    mini      = {w = 5, h = 4, vida = 1, puntos = 80,  vel = 45, xp = 1},
    escudero  = {w = 9, h = 7, vida = 5, puntos = 350, vel = 18, xp = 3},   -- se para y dispara rafagas de 3
    orbitador = {w = 9, h = 9, vida = 4, puntos = 400, vel = 12, xp = 4},   -- da vueltas y suelta anillos
    -- MaximotOS: sorpresas
    ovni      = {w = 11, h = 6, vida = 10, puntos = 2000, vel = 38, xp = 6},  -- OVNI DORADO: cruza y escapa, suelta tesoro
    meteoro   = {w = 7, h = 7, vida = 2, puntos = 60, vel = 75, xp = 1},      -- LLUVIA DE METEORITOS
}
-- MaximotOS: modo NIVELES con 15 planetas (antes 10). El ultimo es el del REY ALIEN.
local NIVELES_MAX = 15

-- MaximotOS: cada segundo de la partida se pone un poquito mas dificil (Maximo lo pidio).
-- +0.3% por segundo: al minuto 1 los enemigos son 18% mas duros, a los 5 min 90%; tope 2.5x
local function presion() return math.min(2.5, 1 + (run.t or 0) * 0.003) end

-- MaximotOS: que tan fuerte es tu nave ahora (dano por bala y cuantas balas). 1 = nave inicial.
-- Los jefes usan esto completo y los enemigos normales un poco (raiz), para que las mejoras se sigan sintiendo.
local function fuerzaJugador()
    if not j or not j.danoBase then return 1 end
    local _, dano, multi = stats()
    return math.max(1, dano * (1 + 0.15 * ((multi or 1) - 1)))
end

local function crearEnemigo(tipo)
    local d = DEF[tipo]
    local dif = dificultad()
    local p = presion()
    enemigos[#enemigos + 1] = {
        tipo = tipo, spr = SPR[tipo], w = d.w, h = d.h,
        x = 12 + rnd() * (W - 24), y = -8,
        -- vida = d.vida * (1 + 0.18 * (dif - 1)), puntos = d.puntos, xp = d.xp,
        -- vel = d.vel * (1 + 0.06 * (dif - 1)), t = rnd() * 6, fase = rnd() * 6,
        -- vida = d.vida * (1 + 0.18 * (dif - 1)) * p, puntos = d.puntos, xp = d.xp,
        -- MaximotOS: mas vida en cada nivel (+25% por nivel en vez de 18%) y segun lo fuerte de tu nave
        vida = d.vida * (1 + 0.25 * (dif - 1)) * p * math.sqrt(fuerzaJugador()), puntos = d.puntos, xp = d.xp,
        vel = d.vel * (1 + 0.06 * (dif - 1)) * (1 + (p - 1) * 0.4), t = rnd() * 6, fase = rnd() * 6,
        recarga = 1 + rnd() * 2, golpe = 0, lento = 0,
        paradaY = 25 + rnd() * 50, vx = 0, vy = 0, lanzado = false,
    }
end

local function tipoAleatorio()
    local dif = dificultad()
    -- MaximotOS: los enemigos nuevos van apareciendo en los planetas mas lejanos
    local r2 = rnd()
    if dif >= 3 and r2 < 0.10 then return "divisor" end
    if dif >= 5 and r2 < 0.18 then return "escudero" end
    if dif >= 7 and r2 < 0.25 then return "orbitador" end
    local r = rnd()
    if dif >= 3 and r < 0.12 then return "tanque" end
    if dif >= 2 and r < 0.25 then return "kamikaze" end
    if dif >= 2 and r < 0.45 then return "tirador" end
    if r < 0.7 then return "zigzag" end
    return "bicho"
end

local NOMBRES_JEFE = {"CANGREJO VERDE", "MEDUSA ROSA", "CALAVERA DE FUEGO", "CANGREJO DE HIELO", "MEDUSA ROJA",
    "CALAVERA CIAN", "CANGREJO MORADO", "MEDUSA DORADA", "CALAVERA DEL VACIO"}

local function crearJefe()
    run.jefes = run.jefes + 1
    local n = (run.modo == "niveles") and run.nivel or run.jefes
    -- local vida = 50 + 35 * n
    -- MaximotOS (Maximo dijo que se ponia cada vez mas facil): cada jefe +30% de vida por nivel,
    -- y ademas crece con lo fuerte que sea tu nave (arma, rareza y mejoras)
    -- en MODO DIFICIL el jefe tiene la vida de un jefe 9 planetas mas adelante
    local nv = n + ((run.modo == "niveles" and run.dificil) and 9 or 0)
    local vida = math.floor((50 + 35 * nv) * (1 + 0.3 * (nv - 1)) * fuerzaJugador())
    jefeActivo = {
        tipo = "jefe", spr = SPR.jefes[(n - 1) % 9 + 1], w = 21, h = 11,
        x = W / 2, y = -20, vida = vida, vidaMax = vida, xp = 20,
        puntos = 3000 * n, t = 0, recarga = 1.5, golpe = 0, lento = 0, entrando = true, n = n,
    }
    -- if run.modo == "niveles" and n >= 10 then
    if run.modo == "niveles" and n >= NIVELES_MAX then
        local e = jefeActivo
        e.rey, e.spr, e.w, e.h = true, SPR.rey, 29, 15
        e.vida, e.vidaMax, e.puntos, e.invocar = vida * 2, vida * 2, 50000, 6
        aviso("JEFE FINAL", "EL REY ALIEN", 3)
    else
        aviso(NOMBRES_JEFE[(n - 1) % 9 + 1], "DERROTALO Y GANA UNA LLAVE", 2.5)
    end
    enemigos[#enemigos + 1] = jefeActivo
    sonar(SFX.jefe)
end

local function dispararEnemigo(e, ang, vel)
    balasEnemigas[#balasEnemigas + 1] = {
        x = e.x, y = e.y + (e.h or 6) / 2, w = 3, h = 3,
        vx = math.cos(ang) * vel, vy = math.sin(ang) * vel,
    }
end

local function anguloAlJugador(e) return math.atan2(j.y - e.y, j.x - e.x) end

-- ------------------------------------------------------------------ MaximotOS: LOGROS, COMBO y sorpresas
-- Cada logro se gana una sola vez y da oro (o llaves). Sale un aviso en la partida.
local LOGROS = {
    {id = "enemigos100",  nombre = "CAZADOR",          premio = 200,  cond = function(c) return c.enemigos >= 100 end},
    {id = "enemigos1000", nombre = "EXTERMINADOR",     premio = 1000, cond = function(c) return c.enemigos >= 1000 end},
    {id = "enemigos5000", nombre = "LEYENDA GALACTICA", llaves = 5,   cond = function(c) return c.enemigos >= 5000 end},
    {id = "jefes5",       nombre = "MATA JEFES",       premio = 500,  cond = function(c) return c.jefes >= 5 end},
    {id = "jefes25",      nombre = "REY DE JEFES",     llaves = 3,    cond = function(c) return c.jefes >= 25 end},
    {id = "combo25",      nombre = "COMBO X25",        premio = 300,  cond = function(c) return c.mejorCombo >= 25 end},
    {id = "combo100",     nombre = "COMBO X100",       llaves = 2,    cond = function(c) return c.mejorCombo >= 100 end},
    {id = "ovni1",        nombre = "CAZA OVNIS",       premio = 400,  cond = function(c) return c.ovnis >= 1 end},
    {id = "ovni10",       nombre = "EXPERTO EN OVNIS", llaves = 3,    cond = function(c) return c.ovnis >= 10 end},
    {id = "meteoros50",   nombre = "ROMPE ROCAS",      premio = 300,  cond = function(c) return c.meteoros >= 50 end},
    {id = "meteoros500",  nombre = "ESCUDO PLANETARIO", llaves = 2,   cond = function(c) return c.meteoros >= 500 end},
}
local function revisarLogros()
    local c = save.cuenta
    for _, L in ipairs(LOGROS) do
        if not save.logros[L.id] and L.cond(c) then
            save.logros[L.id] = true
            if L.llaves then save.llaves = save.llaves + L.llaves else save.oro = save.oro + L.premio end
            if run then aviso("LOGRO: " .. L.nombre, L.llaves and ("+" .. L.llaves .. " LLAVES") or ("+" .. L.premio .. " ORO"), 2.5) end
            sonar(SFX.cofre)
            guardar()
        end
    end
end

-- COMBO: cada enemigo que matas seguido (sin que pasen 2.5 seg ni te peguen) suma.
-- Mas combo = mas puntos, y en x10, x25, x50, x100 te da oro extra al terminar.
local function sumarCombo(e)
    run.combo = (run.combo or 0) + 1
    run.comboT = 2.5
    local mult = math.min(4, 1 + math.floor(run.combo / 10) * 0.5)
    run.puntos = run.puntos + math.floor(e.puntos * (mult - 1))
    if run.combo > save.cuenta.mejorCombo then save.cuenta.mejorCombo = run.combo end
    for _, hito in ipairs({10, 25, 50, 100, 200}) do
        if run.combo == hito then
            run.oroCombo = (run.oroCombo or 0) + hito * 2
            flotante("COMBO X" .. hito .. "! +" .. hito * 2 .. " ORO", math.max(2, e.x - 30), e.y - 8, C.naranja)
            sonar(SFX.xp)
        end
    end
end

local function matarEnemigo(e)
    if e.muerto then return end
    e.muerto = true
    run.puntos = run.puntos + e.puntos
    -- MaximotOS: combo, cuentas para logros y tesoros de sorpresas
    sumarCombo(e)
    local c = save.cuenta
    c.enemigos = c.enemigos + 1
    if e == jefeActivo then c.jefes = c.jefes + 1 end
    if e.tipo == "meteoro" then c.meteoros = c.meteoros + 1 end
    if e.tipo == "ovni" then
        c.ovnis = c.ovnis + 1
        for i = 1, 10 do soltarObjeto(e.x + rnd(-15, 15), e.y + rnd(-4, 4), (i <= 1) and "P" or "G") end
        run.oroCombo = (run.oroCombo or 0) + 150
        if rnd() < 0.3 then
            save.llaves = save.llaves + 1
            aviso("OVNI DERRIBADO!", "+150 ORO Y UNA LLAVE!", 2.5)
        else
            aviso("OVNI DERRIBADO!", "+150 ORO", 2)
        end
        explotar(e.x, e.y, 40, {C.amarillo, C.naranja, C.blanco})
    end
    revisarLogros()
    sonar(SFX.explosion)
    if e == jefeActivo then
        explotar(e.x, e.y, 90)
        temblor = 0.6
        for i = 1, 8 do soltarObjeto(e.x + rnd(-20, 20), e.y + rnd(-5, 5), (i <= 2) and "P" or "G") end
        soltarObjeto(e.x, e.y, "V")
        jefeActivo = nil
        save.llaves = save.llaves + 1
        guardar()
        aviso("LLAVE +1!", "ABRE COFRES EN EL MENU", 2.5)
        flotante("+" .. e.puntos, e.x - 12, e.y, C.amarillo)
        if run.modo == "niveles" then run.nivelListo = 3 end
    else
        explotar(e.x, e.y, 12)
        temblor = math.max(temblor, 0.08)
        soltarObjeto(e.x, e.y)
        -- el DIVISOR se parte en 2 minis rapidos
        if e.tipo == "divisor" then
            for k = -1, 1, 2 do
                crearEnemigo("mini")
                local m = enemigos[#enemigos]
                m.x, m.y = e.x + k * 5, e.y
                m.vx = k * 40
            end
        end
    end
    -- el jefe suelta su XP y vuela sola hacia ti
    soltarXP(e.x, e.y, e.xp, e == jefeActivo or e.jefe)
end

local function danar(e, d)
    if e.muerto or e.entrando then return end   -- los jefes no reciben dano mientras entran
    e.vida = e.vida - d
    e.golpe = 0.06
    if e.vida <= 0 then matarEnemigo(e) end
end

-- ------------------------------------------------------------------ disparos del jugador
local function nuevaBala(x, y, vx, vy, dano, extra)
    local b = {x = x, y = y, w = 2, h = 5, vx = vx, vy = vy, dano = dano, golpeados = {}, perfora = (j.evo.disparo and 1 or 0)}
    local mun = j.municion
    if mun == "perforante" then b.perfora = 2
    elseif mun == "explosiva" then b.explosiva = true
    elseif mun == "helada" then b.helada = true
    elseif mun == "estelar" then b.perfora = 3; b.explosiva = true; b.helada = true end   -- DIVINA SS
    b.col = MUNICIONES[mun].col
    -- mejora TELEDIRIGIDAS: las balas giran hacia el enemigo mas cercano (mas fuerte con cada nivel)
    local tele = j.m.teledirigida or 0
    if tele > 0 then
        b.homing = true; b.tele = true
        b.giro = 0.9 + 0.9 * tele + (j.evo.teledirigida and 4 or 0)
        -- if j.evo.teledirigida then b.dano = b.dano * 1.2; b.col = C.cian end
        -- MaximotOS: al EVOLUCIONAR, tus balas se vuelven MISILES TELEDIRIGIDOS (idea de Maximo)
        if j.evo.teledirigida then
            b.dano = b.dano * 1.35; b.col = C.naranja
            b.misil = true; b.w = 3; b.h = 6
        end
    end
    if extra then for k, v in pairs(extra) do b[k] = v end end
    -- mejora BALAS GRANDES: +50% de tamano y +20% de dano por nivel; EVO: atraviesan 3 enemigos mas
    local tam = j.m.tamano or 0
    if tam > 0 then
        b.esc = 1 + 0.5 * tam
        b.w = math.ceil(b.w * b.esc); b.h = math.ceil(b.h * b.esc)
        b.dano = b.dano * (1 + 0.2 * tam)
    end
    if j.evo.tamano then b.perfora = b.perfora + 3 end
    balas[#balas + 1] = b
    return b
end

local function disparar()
    local _, dano, multi = stats()
    if j.canon == "normal" then
        for i = 1, multi do
            local off = (i - (multi + 1) / 2)
            nuevaBala(j.x + off * 4, j.y - 4, off * 10, -200, dano)
        end
    elseif j.canon == "disperso" then
        local n = multi + 1
        for i = 1, n do
            local ang = -math.pi / 2 + (i - (n + 1) / 2) * 0.22
            nuevaBala(j.x, j.y - 4, math.cos(ang) * 180, math.sin(ang) * 180, dano * 0.8)
        end
    elseif j.canon == "laser" then
        for i = 1, multi do
            local off = (i - (multi + 1) / 2)
            local b = nuevaBala(j.x + off * 3, j.y - 5, 0, -320, dano * 0.7)
            b.perfora = b.perfora + (j.armaUnica and 99 or 2)
            b.h = 8; b.w = 1; b.col = j.armaUnica and C.rosa or C.cian
        end
    elseif j.canon == "misiles" then
        for i = 1, multi do
            local off = (i - (multi + 1) / 2)
            local b = nuevaBala(j.x + off * 5, j.y - 4, off * 30, -110, dano * 1.3, {homing = true, w = 3, h = 4})
            if j.armaUnica then b.explosiva = true; b.col = C.rosa end
        end
    end
    sonar(SFX.disparo)
end

local function enemigoMasCercano(x, y)
    local mejor, md = nil, math.huge
    for _, e in ipairs(enemigos) do
        if not e.muerto and e.y > 0 then
            local d = (e.x - x) ^ 2 + (e.y - y) ^ 2
            if d < md then mejor, md = e, d end
        end
    end
    return mejor
end

local function usarBomba()
    if estado ~= "jugando" or j.bombas <= 0 then return end
    j.bombas = j.bombas - 1
    sonar(SFX.bomba)
    temblor = 0.5
    balasEnemigas = {}
    local _, dano = stats()
    for _, e in ipairs(enemigos) do danar(e, 10 * dano) end
    for _ = 1, 60 do explotar(rnd() * W, rnd() * H, 1, {C.blanco, C.amarillo, C.naranja}) end
    j.invencible = math.max(j.invencible, 1)
end

local finEspera = 0
local function terminarPartida()
    estado = "gameover"
    finEspera = 0.7
    if run.modo == "infinito" then
        if run.puntos > save.recordInfinito then save.recordInfinito = run.puntos; run.nuevoRecord = true end
        if run.t > save.mejorTiempo then save.mejorTiempo = run.t end
    else
        if run.puntos > save.recordNiveles then save.recordNiveles = run.puntos; run.nuevoRecord = true end
    end
    -- recompensas de cuenta (una sola vez por partida)
    if not run.recompensado then
        run.recompensado = true
        local oro = math.floor(run.puntos / 40) + run.jefes * 60
        oro = oro + (run.oroCombo or 0)   -- MaximotOS: oro de combos y OVNIS
        if run.modo == "niveles" then oro = oro + (run.nivel - 1) * 30 end
        run.oroGanado = oro
        save.oro = save.oro + oro
        run.xpCuenta = math.floor(run.t * 1.5) + run.jefes * 40 + j.nivel * 5
        save.cuentaXP = save.cuentaXP + run.xpCuenta
        run.subioCuenta = 0
        run.llavesCuenta, run.oroCuenta = 0, 0
        while save.cuentaXP >= 100 + 60 * (save.cuentaNivel - 1) do
            save.cuentaXP = save.cuentaXP - (100 + 60 * (save.cuentaNivel - 1))
            save.cuentaNivel = save.cuentaNivel + 1
            -- save.llaves = save.llaves + 1
            -- MaximotOS (idea de Maximo): mas recompensas por cada nivel de cuenta:
            -- 1 llave + oro (mas oro en niveles altos), y cada 5 niveles 2 llaves extra
            local llaves = 1 + ((save.cuentaNivel % 5 == 0) and 2 or 0)
            local oroN = 150 + 25 * save.cuentaNivel
            save.llaves = save.llaves + llaves
            save.oro = save.oro + oroN
            run.llavesCuenta = run.llavesCuenta + llaves
            run.oroCuenta = run.oroCuenta + oroN
            run.subioCuenta = run.subioCuenta + 1
        end
    end
    guardar()
end

local function perderVida()
    if j.invencible > 0 then return end
    -- caparazon (TORTUGA): a veces el golpe no hace dano
    if j.caparazon > 0 and rnd() < j.caparazon then
        j.invencible = 0.8
        sonar(SFX.golpe)
        flotante("BLOQUEADO", j.x - 18, j.y - 12, C.verde)
        explotar(j.x, j.y, 6, {C.verde, C.blanco})
        return
    end
    if j.escudo > 0 then
        j.escudo = 0
        j.invencible = 1
        sonar(SFX.golpe)
        explotar(j.x, j.y, 10, {C.cian, C.blanco})
        return
    end
    sonar(SFX.muerte)
    explotar(j.x, j.y, 40, {C.blanco, C.rojo, C.naranja})
    temblor = 0.4
    j.vidas = j.vidas - 1
    if (run.combo or 0) >= 5 then flotante("COMBO PERDIDO", j.x - 24, j.y - 14, C.rojo) end
    run.combo = 0   -- MaximotOS: si te pegan se pierde el combo
    j.m.disparo = math.max(0, j.m.disparo - 1)
    j.invencible = 2.5
    if j.armadura == "capa" then j.invencible = j.invencible + ({0.5, 0.8, 1.1, 1.5, 2, 2.4, 2.8, 3.5})[j.rArmadura] end
    if j.fantasma then j.invencible = j.invencible + 1.5 end
    balasEnemigas = {}
    if j.vidas <= 0 then
        if j.revivir > 0 then
            j.revivir = j.revivir - 1
            j.vidas = 2
            aviso("REVIVISTE!", "PERK REVIVIR", 2)
        else
            terminarPartida()
        end
    end
end

-- ------------------------------------------------------------------ control de oleadas
local function actualizarOleadas(dt)
    if run.modo == "infinito" then
        local tier = math.floor(run.t / 30) + 1
        if tier > run.tier then
            run.tier = tier
            aviso("DIFICULTAD " .. tier, "MAS ENEMIGOS Y MAS MEJORAS!", 2.2)
            if tier % 4 == 0 then run.jefePendiente = true end
        end
        if jefeActivo then
            run.timerSalida = run.timerSalida - dt * 0.3     -- pocos enemigos con el jefe
        else
            if run.jefePendiente then
                run.jefePendiente = false
                crearJefe()
                return
            end
            -- run.timerSalida = run.timerSalida - dt
            run.timerSalida = run.timerSalida - dt * presion()   -- MaximotOS: salen mas seguido con el tiempo
        end
        if run.timerSalida <= 0 then
            crearEnemigo(tipoAleatorio())
            run.timerSalida = math.max(0.18, 0.95 - 0.07 * (run.tier - 1))
        end
    else
        -- modo niveles
        if run.nivelListo > 0 then
            run.nivelListo = run.nivelListo - dt
            if run.nivelListo <= 0 then
                -- if run.nivel >= 10 then
                --     save.nivelMax = 10
                if run.nivel >= NIVELES_MAX then
                    if run.dificil then
                        save.nivelMaxDif = NIVELES_MAX
                        if not save.ganoDificil then save.ganoDificil = true; save.llaves = save.llaves + 10 end
                    else
                        save.nivelMax = NIVELES_MAX
                        save.dificilAbierto = true   -- ganaste los 15 planetas: se abre el MODO DIFICIL
                    end
                    terminarPartida()
                    run.primeraVez = not save.tiene.nave.corona
                    if run.primeraVez then
                        save.tiene.nave.corona = true
                        save.llaves = save.llaves + 3
                        guardar()
                    end
                    run.finalT = 0
                    estado = "final"
                    return
                end
                run.nivel = run.nivel + 1
                -- save.nivelMax = math.max(save.nivelMax, run.nivel)
                if run.dificil then save.nivelMaxDif = math.max(save.nivelMaxDif or 1, run.nivel)
                else save.nivelMax = math.max(save.nivelMax, run.nivel) end
                guardar()
                run.oleada = 0
                run.oleadasNivel = 0
                run.porSalir = 0
                run.timerSalida = 1.5
                aviso("NIVEL " .. run.nivel, "TUS MEJORAS SE QUEDAN", 2.5)
            end
            return
        end
        if run.oleadasNivel == 0 then
            -- run.oleadasNivel = 2 + math.ceil(run.nivel / 2)
            run.oleadasNivel = 2 + run.nivel   -- MaximotOS (idea de Maximo): nivel 1 = 3 oleadas, 2 = 4, 3 = 5 ... 10 = 12
            run.oleada = 0
        end
        -- run.timerSalida = run.timerSalida - dt
        run.timerSalida = run.timerSalida - dt * presion()   -- MaximotOS: salen mas seguido con el tiempo
        if run.porSalir > 0 then
            if run.timerSalida <= 0 then
                crearEnemigo(tipoAleatorio())
                run.porSalir = run.porSalir - 1
                run.timerSalida = math.max(0.2, 0.7 - run.nivel * 0.045)
            end
        elseif #enemigos == 0 and not jefeActivo and run.timerSalida <= 0 then
            if run.oleada < run.oleadasNivel then
                run.oleada = run.oleada + 1
                run.porSalir = 12 + run.nivel * 3 + run.oleada * 3   -- oleadas mas llenas (antes 8 + 2n + 2o)
                run.timerSalida = 1.2
                aviso("NIVEL " .. run.nivel, "OLEADA " .. run.oleada .. "/" .. run.oleadasNivel, 1.8)
            else
                crearJefe()
            end
        end
    end
end

-- ------------------------------------------------------------------ actualizar partida
local function actualizarEnemigo(e, dt)
    local dtm = (e.lento > 0) and dt * 0.45 or dt
    e.lento = math.max(0, e.lento - dt)
    e.t = e.t + dt
    e.golpe = math.max(0, e.golpe - dt)
    local dif = dificultad()

    if e == jefeActivo then
        if e.entrando then
            e.y = e.y + 20 * dt
            if e.y >= 34 then e.entrando = false end
            return
        end
        if e.rey and not e.furia and e.vida < e.vidaMax / 2 then
            e.furia = true
            balasEnemigas = {}
            temblor = 0.8
            aviso("EL REY SE ENFURECE!", "CUIDADO CON SUS ALIADOS", 2.5)
            sonar(SFX.jefe)
        end
        e.x = W / 2 + math.sin(e.t * (e.furia and 1.4 or 0.8)) * 70
        if e.furia then
            e.invocar = e.invocar - dtm
            if e.invocar <= 0 then
                e.invocar = 5
                for _ = 1, 2 do
                    crearEnemigo("kamikaze")
                    local k = enemigos[#enemigos]
                    k.x, k.y = e.x + rnd(-15, 15), e.y + 8
                end
            end
        end
        e.recarga = e.recarga - dtm * (e.furia and 1.5 or 1)
        if e.recarga <= 0 then
            local patron = math.floor(e.t / 4) % 4
            if patron == 0 then
                for k = -2, 2 do dispararEnemigo(e, math.pi / 2 + k * 0.25, 55 + e.n * 4) end
                e.recarga = 1.1
            elseif patron == 1 then
                for k = 0, 11 do dispararEnemigo(e, k * math.pi / 6 + e.t, 45) end
                e.recarga = 1.3
            elseif patron == 2 then
                dispararEnemigo(e, anguloAlJugador(e), 90)
                e.recarga = 0.25
            else
                dispararEnemigo(e, math.pi / 2 + math.sin(e.t * 6) * 0.9, 70)
                e.recarga = 0.1
            end
            if e.furia and rnd() < 0.3 then
                -- espiral de la furia
                for k = 0, 5 do dispararEnemigo(e, k * math.pi / 3 - e.t * 2, 50) end
            end
            e.recarga = e.recarga * math.max(0.55, 1 - e.n * 0.04)
        end
        return
    end

    if e.tipo == "bicho" then
        e.y = e.y + e.vel * dtm
        e.x = e.x + math.sin(e.t * 2 + e.fase) * 20 * dtm
    elseif e.tipo == "zigzag" then
        e.y = e.y + e.vel * dtm
        e.x = e.x + math.sin(e.t * 4 + e.fase) * 70 * dtm
    elseif e.tipo == "tirador" then
        if e.y < e.paradaY then
            e.y = e.y + e.vel * dtm
        else
            e.x = e.x + math.sin(e.t + e.fase) * 25 * dtm
            if e.t > 8 then e.y = e.y + e.vel * 1.5 * dtm end
        end
        e.recarga = e.recarga - dtm
        if e.recarga <= 0 and e.y > 5 then
            dispararEnemigo(e, anguloAlJugador(e), 60 + dif * 4)
            e.recarga = math.max(0.7, 2.2 - dif * 0.1)
        end
    elseif e.tipo == "kamikaze" then
        if not e.lanzado then
            e.y = e.y + e.vel * dtm
            if e.y > 30 + e.fase * 4 then
                e.lanzado = true
                local a = anguloAlJugador(e)
                e.vx, e.vy = math.cos(a) * e.vel * 3, math.sin(a) * e.vel * 3
            end
        else
            e.x = e.x + e.vx * dtm
            e.y = e.y + e.vy * dtm
        end
    elseif e.tipo == "tanque" then
        e.y = e.y + e.vel * dtm
        e.recarga = e.recarga - dtm
        if e.recarga <= 0 then
            for k = -1, 1 do dispararEnemigo(e, math.pi / 2 + k * 0.4, 50 + dif * 2) end
            e.recarga = 2
        end
    -- MaximotOS: OVNI DORADO cruza de lado a lado tirando balas, y METEORITOS que caen
    elseif e.tipo == "ovni" then
        e.x = e.x + e.vx * dtm
        e.y = 18 + math.sin(e.t * 3) * 4
        e.recarga = e.recarga - dtm
        if e.recarga <= 0 then
            dispararEnemigo(e, anguloAlJugador(e), 55)
            e.recarga = 1.2
        end
    elseif e.tipo == "meteoro" then
        e.x = e.x + (e.vx or 0) * dtm
        e.y = e.y + e.vel * dtm
    -- MaximotOS: enemigos nuevos
    elseif e.tipo == "divisor" then
        e.y = e.y + e.vel * dtm
        e.x = e.x + math.sin(e.t * 1.5 + e.fase) * 30 * dtm
    elseif e.tipo == "mini" then
        -- salen disparados de lado y luego bajan en zigzag rapido
        e.vx = (e.vx or 0) * (1 - 2 * dtm)
        e.x = e.x + (e.vx + math.sin(e.t * 6 + e.fase) * 50) * dtm
        e.y = e.y + e.vel * dtm
    elseif e.tipo == "escudero" then
        if e.y < e.paradaY then
            e.y = e.y + e.vel * dtm
        else
            e.x = e.x + math.sin(e.t * 0.8 + e.fase) * 35 * dtm
            if e.t > 10 then e.y = e.y + e.vel * 2 * dtm end
        end
        e.recarga = e.recarga - dtm
        if e.recarga <= 0 and e.y > 5 then
            -- rafaga de 3 balas hacia ti
            local a = anguloAlJugador(e)
            for k = -1, 1 do dispararEnemigo(e, a + k * 0.12, 70 + dif * 3) end
            e.recarga = math.max(1.2, 2.8 - dif * 0.1)
        end
    elseif e.tipo == "orbitador" then
        -- baja despacio dando vueltas
        e.cy = (e.cy or e.y) + e.vel * dtm
        e.cx = e.cx or e.x
        e.x = e.cx + math.cos(e.t * 2 + e.fase) * 22
        e.y = e.cy + math.sin(e.t * 2 + e.fase) * 12
        e.recarga = e.recarga - dtm
        if e.recarga <= 0 and e.y > 5 then
            for k = 0, 5 do dispararEnemigo(e, k * math.pi / 3 + e.t, 40 + dif * 2) end
            e.recarga = 3
        end
    end
    -- if e.tipo ~= "kamikaze" then e.x = math.max(4, math.min(W - 4, e.x)) end
    if e.tipo ~= "kamikaze" and e.tipo ~= "ovni" then e.x = math.max(4, math.min(W - 4, e.x)) end
    -- tambien por arriba: un kamikaze lanzado hacia arriba se quedaba vivo fuera de pantalla
    -- y la oleada nunca terminaba
    if e.y > H + 10 or e.x < -15 or e.x > W + 15 or (e.lanzado and e.y < -15) then e.muerto = true; e.escapo = true end
end

local function actualizarPartida(dt)
    run.t = run.t + dt
    -- MaximotOS: el combo se acaba si pasan 2.5 seg sin matar
    if (run.comboT or 0) > 0 then
        run.comboT = run.comboT - dt
        if run.comboT <= 0 then run.combo = 0 end
    end
    -- MaximotOS: OVNI DORADO sorpresa (cada 40 a 75 seg, nunca con jefe)
    run.ovniT = (run.ovniT or (25 + rnd() * 20)) - dt
    if run.ovniT <= 0 then
        run.ovniT = 40 + rnd() * 35
        if not jefeActivo then
            crearEnemigo("ovni")
            local o = enemigos[#enemigos]
            local izq = rnd() < 0.5
            o.x, o.y = izq and -8 or W + 8, 18
            o.vx = (izq and 1 or -1) * o.vel
            o.recarga = 1.5
            aviso("OVNI DORADO!", "DERRIBALO ANTES DE QUE ESCAPE", 2)
            sonar(SFX.jefe)
        end
    end
    -- MaximotOS: LLUVIA DE METEORITOS (desde el planeta 2, cada 50 a 90 seg, 7 seg de lluvia)
    if dificultad() >= 2 or run.modo == "infinito" then
        run.meteoroT = (run.meteoroT or (45 + rnd() * 30)) - dt
        if run.meteoroT <= 0 and not jefeActivo and (run.lluvia or 0) <= 0 then
            run.meteoroT = 50 + rnd() * 40
            run.lluvia = 7
            run.lluviaSig = 0
            aviso("LLUVIA DE METEORITOS!", "ROMPELOS O ESQUIVALOS", 2)
            temblor = 0.3
        end
        if (run.lluvia or 0) > 0 then
            run.lluvia = run.lluvia - dt
            run.lluviaSig = run.lluviaSig - dt
            if run.lluviaSig <= 0 then
                run.lluviaSig = 0.28
                crearEnemigo("meteoro")
                local m = enemigos[#enemigos]
                m.vx = rnd(-15, 15)
            end
        end
    end
    local vel, dano, _, cad, iman = stats()

    -- mover nave
    local mx, my = 0, 0
    if love.keyboard.isDown("left", "a") then mx = mx - 1 end
    if love.keyboard.isDown("right", "d") then mx = mx + 1 end
    if love.keyboard.isDown("up", "w") then my = my - 1 end
    if love.keyboard.isDown("down", "s") then my = my + 1 end
    for _, js in ipairs(love.joystick.getJoysticks()) do
        if js:isGamepad() then
            if js:isGamepadDown("dpleft") then mx = mx - 1 end
            if js:isGamepadDown("dpright") then mx = mx + 1 end
            if js:isGamepadDown("dpup") then my = my - 1 end
            if js:isGamepadDown("dpdown") then my = my + 1 end
            local ax, ay = js:getGamepadAxis("leftx"), js:getGamepadAxis("lefty")
            if math.abs(ax) > 0.3 then mx = mx + ax end
            if math.abs(ay) > 0.3 then my = my + ay end
        end
    end
    mx = math.max(-1, math.min(1, mx)); my = math.max(-1, math.min(1, my))
    j.x = math.max(5, math.min(W - 5, j.x + mx * vel * dt))
    j.y = math.max(22, math.min(H - 8, j.y + my * vel * dt))

    -- disparo principal
    local dispara = love.keyboard.isDown("z", "space", "j")
    for _, js in ipairs(love.joystick.getJoysticks()) do
        if js:isGamepad() and (js:isGamepadDown("a") or js:isGamepadDown("rightshoulder")) then dispara = true end
    end
    -- calor del canon: dejar el boton apretado sin parar lo sobrecalienta (unos 3 seg);
    -- soltarlo un momento entre disparos lo enfria, asi que disparar a toques no se calienta
    j.cadencia = j.cadencia - dt
    if j.sobrecalentado > 0 then
        j.sobrecalentado = j.sobrecalentado - dt
        j.calor = math.max(0, j.calor - dt / 0.75 * ((j.perk == "criogeno") and 2 or 1))
        if j.sobrecalentado <= 0 then j.sobrecalentado = 0; j.calor = 0 end
    elseif dispara then
        if j.cadencia <= 0 then
            disparar()
            j.cadencia = cad
            -- cada nivel de CADENCIA calienta el canon un 18% mas rapido
            local calorTiro = 0.35 * cad * (1 + 0.18 * j.m.cadencia)
            if j.perk == "criogeno" then calorTiro = calorTiro * math.max(0.15, 0.3 - 0.03 * j.pPerk) end
            if j.m.enfriador > 0 then calorTiro = calorTiro * 0.55 end
            if j.evo.cadencia then calorTiro = calorTiro * 0.7 end
            calorTiro = calorTiro * j.calorNave
            j.calor = j.calor + calorTiro
            if j.calor >= 1 then
                j.calor = 1; j.sobrecalentado = (j.perk == "criogeno") and 0.375 or 0.75
                flotante("SOBRECALENTADO", j.x - 26, j.y - 14, C.naranja)
                sonar(SFX.golpe)
            end
        end
    else
        j.calor = math.max(0, j.calor - 2.5 * dt * ((j.perk == "criogeno") and 2 or 1))
    end

    -- ayudantes: usan tus mejoras (cadencia, disparo +1, dano, municion y tipo de canon)
    if j.m.ayudante > 0 then
        j.timerAyudante = j.timerAyudante - dt
        if j.timerAyudante <= 0 then
            j.timerAyudante = math.max(0.12, 0.35 * cad / 0.16)
            local lados = {-14, 14}
            local n = 1 + math.floor(j.m.disparo / 2)
            local danoAy = dano * (j.evo.ayudante and 2 or 1)
            for i = 1, j.m.ayudante do
                for k = 1, n do
                    local off = k - (n + 1) / 2
                    local hx = j.x + lados[i] + off * 3
                    if j.canon == "laser" then
                        local b = nuevaBala(hx, j.y, 0, -300, danoAy * 0.45)
                        b.perfora = b.perfora + 1; b.h = 7; b.w = 1; b.col = C.cian
                    elseif j.canon == "misiles" then
                        nuevaBala(hx, j.y, off * 20, -110, danoAy * 0.8, {homing = true, w = 3, h = 4})
                    elseif j.canon == "disperso" then
                        nuevaBala(hx, j.y, off * 40 + (i == 1 and -15 or 15), -180, danoAy * 0.5)
                    else
                        nuevaBala(hx, j.y, off * 8, -190, danoAy * 0.6)
                    end
                end
            end
        end
    end

    -- misiles automaticos
    if j.m.misil > 0 then
        j.timerMisil = j.timerMisil - dt
        if j.timerMisil <= 0 then
            j.timerMisil = 2.4 - 0.5 * j.m.misil
            nuevaBala(j.x - 4, j.y, -40, -60, dano * 2, {homing = true, w = 3, h = 4, col = C.naranja, perfora = 0, explosiva = true})
            nuevaBala(j.x + 4, j.y, 40, -60, dano * 2, {homing = true, w = 3, h = 4, col = C.naranja, perfora = 0, explosiva = true})
            if j.evo.misil then
                nuevaBala(j.x - 6, j.y + 2, -80, -30, dano * 2, {homing = true, w = 3, h = 4, col = C.amarillo, perfora = 0, explosiva = true})
                nuevaBala(j.x + 6, j.y + 2, 80, -30, dano * 2, {homing = true, w = 3, h = 4, col = C.amarillo, perfora = 0, explosiva = true})
            end
        end
    end

    -- laser automatico
    if j.m.laser > 0 then
        if j.laserActivo > 0 then
            j.laserActivo = j.laserActivo - dt
            local ancho = 2 + 2 * j.m.laser + (j.evo.laser and 3 or 0)
            for _, e in ipairs(enemigos) do
                if not e.muerto and e.y < j.y and math.abs(e.x - j.x) < (ancho + e.w) / 2 then
                    danar(e, 14 * j.m.laser * dano * dt)
                end
            end
        else
            j.laserCarga = j.laserCarga + dt
            if j.laserCarga >= 4.2 - 0.8 * j.m.laser then
                j.laserCarga = 0
                j.laserActivo = (0.5 + 0.15 * j.m.laser) * (j.evo.laser and 1.6 or 1)
                sonar(SFX.laser)
            end
        end
    end

    -- armaduras con efecto por tiempo
    -- if j.armadura == "ion" or j.armadura == "nucleo" then
    if j.armadura == "ion" or j.armadura == "nucleo" or j.armadura == "egida" then
        j.timerArmadura = j.timerArmadura + dt
        -- if j.armadura == "ion" then
        if j.armadura == "ion" or j.armadura == "egida" then
            -- local cada = ({20, 17, 14, 11, 8, 7, 6, 5})[j.rArmadura]
            local cada = (j.armadura == "egida") and 4 or ({20, 17, 14, 11, 8, 7, 6, 5})[j.rArmadura]
            if j.timerArmadura >= cada and j.escudo <= 0 then
                j.timerArmadura = 0
                -- j.escudo = j.armaduraUnica and 10 or 6
                j.escudo = (j.armadura == "egida") and 6 or (j.armaduraUnica and 10 or 6)
                flotante("ESCUDO", j.x - 10, j.y - 10, C.cian)
            end
        else
            local cada = ({60, 50, 40, 30, 15, 12, 10, 8})[j.rArmadura]
            if j.timerArmadura >= cada then
                j.timerArmadura = 0
                j.bombas = math.min(9, j.bombas + 1)
                flotante("+BOMBA", j.x - 10, j.y - 10, C.naranja)
            end
        end
    end

    -- temporizadores
    j.escudo = math.max(0, j.escudo - dt)
    j.poder = math.max(0, j.poder - dt)
    j.rapido = math.max(0, j.rapido - dt)
    j.invencible = math.max(0, j.invencible - dt)

    -- experiencia por tiempo (subes de nivel tambien solo por aguantar)
    j.xpTiempo = j.xpTiempo + dt
    if j.xpTiempo >= 3 then j.xpTiempo = 0; ganarXP(1) end
    if estado ~= "jugando" then return end

    actualizarOleadas(dt)

    -- balas del jugador
    for _, b in ipairs(balas) do
        if b.homing then
            b.buscar = (b.buscar or 0) - dt
            if b.buscar <= 0 or (b.obj and b.obj.muerto) then
                b.obj = enemigoMasCercano(b.x, b.y); b.buscar = 0.12
            end
            local obj = b.obj
            if b.tele and not b.velH then b.velH = math.sqrt(b.vx * b.vx + b.vy * b.vy) end
            if obj and not obj.muerto then
                local a = math.atan2(obj.y - b.y, obj.x - b.x)
                local v = b.velH or 170
                local g = math.min(1, (b.giro or 5) * dt)
                b.vx = b.vx + (math.cos(a) * v - b.vx) * g
                b.vy = b.vy + (math.sin(a) * v - b.vy) * g
            elseif not b.tele then
                b.vy = b.vy - 200 * dt
            end
        end
        b.x = b.x + b.vx * dt
        b.y = b.y + b.vy * dt
        if b.y < -8 or b.y > H + 8 or b.x < -8 or b.x > W + 8 then b.muerto = true end
    end

    -- enemigos
    for _, e in ipairs(enemigos) do
        if not e.muerto then
            actualizarEnemigo(e, dt)
            for _, b in ipairs(balas) do
                if not b.muerto and not e.muerto and not b.golpeados[e] and choca(b, e) then
                    b.golpeados[e] = true
                    sonar(SFX.golpe)
                    if b.helada then e.lento = 2 end
                    if b.explosiva then
                        explotar(b.x, b.y, 6, {C.naranja, C.amarillo})
                        for _, otro in ipairs(enemigos) do
                            if otro ~= e and (otro.x - b.x) ^ 2 + (otro.y - b.y) ^ 2 < 18 ^ 2 then danar(otro, b.dano * 0.5) end
                        end
                    end
                    danar(e, b.dano)
                    if b.perfora > 0 then b.perfora = b.perfora - 1 else b.muerto = true end
                end
            end
            if not e.muerto and choca(e, j) then
                if e ~= jefeActivo then matarEnemigo(e) end
                perderVida()
            end
        end
    end

    -- balas enemigas
    for _, b in ipairs(balasEnemigas) do
        b.x = b.x + b.vx * dt
        b.y = b.y + b.vy * dt
        if b.x < -5 or b.x > W + 5 or b.y < -5 or b.y > H + 5 then
            b.muerto = true
        elseif choca(b, {x = j.x, y = j.y, w = 3, h = 3}) then
            b.muerto = true
            -- if j.armadura == "capa" and j.armaduraUnica and j.invencible <= 0 and rnd() < 0.25 then
            if ((j.armadura == "capa" and j.armaduraUnica and rnd() < 0.25) or (j.armadura == "egida" and rnd() < 0.35)) and j.invencible <= 0 then
                flotante("ESQUIVO", j.x - 12, j.y - 10, C.rosa)
            else
                perderVida()
            end
        end
    end

    -- objetos con iman
    for _, o in ipairs(objetos) do
        o.t = o.t + dt
        local dx, dy = j.x - o.x, j.y - o.y
        local dist = math.sqrt(dx * dx + dy * dy)
        local radio = (o.tipo == "G") and iman + 15 or (o.tipo == "E") and iman + 25 or iman
        if (dist < radio or (o.atraer and o.t > 0.4)) and dist > 0 then
            local rap = (o.tipo == "E") and (140 + 200 * math.min(o.t, 1)) or 120
            o.x = o.x + dx / dist * rap * dt
            o.y = o.y + dy / dist * rap * dt
        else
            if o.vx then o.x = math.max(3, math.min(W - 3, o.x + o.vx * dt)); o.vx = o.vx * (1 - 3 * dt) end
            o.y = o.y + o.vy * dt
        end
        if choca(o, j) then
            o.muerto = true
            recoger(o)
        elseif o.y > H + 8 or (o.tipo == "E" and o.t > K.ORBE_VIDA and not o.atraer) then
            o.muerto = true
        end
    end

    -- limpiar muertos
    local function limpiar(lista)
        local n = 0
        for i = 1, #lista do
            if not lista[i].muerto then n = n + 1; lista[n] = lista[i] end
        end
        for i = #lista, n + 1, -1 do lista[i] = nil end
    end
    limpiar(balas); limpiar(enemigos); limpiar(balasEnemigas); limpiar(objetos)
    local nOrbes = 0
    for k = 1, #objetos do if objetos[k].tipo == "E" then nOrbes = nOrbes + 1 end end
    K.orbesEnPantalla = nOrbes

    if run.aviso then
        run.aviso.t = run.aviso.t - dt
        if run.aviso.t <= 0 then run.aviso = nil end
    end
end

-- ------------------------------------------------------------------ cofres
-- prob = probabilidad (%) de cada rareza: C, B, A, S, S UNICO, MITICO, CELESTIAL, DIVINO SS
-- perkDivino = probabilidad (%) del perk DIVINO SS CRIOGENO
local TIPOS_COFRE = {
    {nombre = "BRONCE",  col = C.naranja,  base = C.naranja,  filo = C.rojo,     oro = 300, llaves = 0, prob = {72, 24, 4, 0, 0, 0, 0, 0}},
    {nombre = "PLATA",   col = C.blanco,   base = C.gris,     filo = C.blanco,   oro = 900, llaves = 0, prob = {0, 58, 35, 6.5, 0.5, 0, 0, 0}},
    {nombre = "DORADO",  col = C.amarillo, base = C.amarillo, filo = C.naranja,  oro = 0,   llaves = 1, prob = {0, 0, 55, 40, 4.5, 0.4, 0.1, 0}},
    -- perkDivino ahora es la probabilidad de CUALQUIER cosa DIVINA SS que te falte
    -- (perk CRIOGENO, nave SUPERNOVA, escudo EGIDA, municion ESTELAR). Antes 0.3 y 2.
    {nombre = "MAXIMOT", col = C.rosa,     base = C.morado,   filo = C.rosa,     oro = 0,   llaves = 3, prob = {0, 0, 0, 75, 21, 3, 0.9, 0.1}, perkDivino = 0.8},
    -- el mejor: caro, pero casi siempre da algo raro
    {nombre = "GALAXIA", col = C.cian,     base = C.azul,     filo = C.cian,     oro = 0,   llaves = 6, prob = {0, 0, 0, 0, 40, 35, 18, 7}, perkDivino = 4},
}

local function puedeAbrir(tc) return save.oro >= tc.oro and save.llaves >= tc.llaves end

local function sortearRareza(prob)
    local r, acc = rnd() * 100, 0
    for i = 1, R_MAX do
        acc = acc + (prob[i] or 0)
        if r < acc then return i end
    end
    for i = R_MAX, 1, -1 do if (prob[i] or 0) > 0 then return i end end
    return 1
end

local function premiosSinRareza()
    local lista = {}
    for _, cat in ipairs({"nave", "municion", "perk"}) do
        for _, id in ipairs(ORDEN[cat]) do
            local secreta = cat == "nave" and NAVES[id].secreta
            -- local divino = cat == "perk" and PERKS[id].divino
            local divino = CATALOGO[cat][id].divino   -- lo DIVINO SS solo sale por su propia suerte
            if not save.tiene[cat][id] and not secreta and not divino then lista[#lista + 1] = {cat = cat, id = id} end
        end
    end
    return lista
end

-- MaximotOS: todo lo DIVINO SS que todavia no tienes (de cualquier categoria)
local function divinosQueFaltan()
    local lista = {}
    for _, cat in ipairs(CATEGORIAS) do
        for _, id in ipairs(ORDEN[cat]) do
            if CATALOGO[cat][id].divino and not save.tiene[cat][id] then lista[#lista + 1] = {cat = cat, id = id} end
        end
    end
    return lista
end

local function contarObjetos()
    local tiene, total = 0, 0
    for cat, ids in pairs(ORDEN) do
        for _, id in ipairs(ids) do
            total = total + 1
            if save.tiene[cat][id] then tiene = tiene + 1 end
        end
    end
    return tiene, total
end

local function abrirCofre(tc)
    if cofre then return end
    if not puedeAbrir(tc) then sonar(SFX.golpe); return end
    save.oro = save.oro - tc.oro
    save.llaves = save.llaves - tc.llaves

    local p
    local sinRareza = premiosSinRareza()
    -- perk repetido (12%): sube su prestigio
    local perkPres
    if rnd() < 0.12 then
        local lista = {}
        for _, id in ipairs(ORDEN.perk) do
            if id ~= "ninguno" and save.tiene.perk[id] and prestigioDe("perk", id) < K.PRESTIGIO_PERK_MAX then lista[#lista + 1] = id end
        end
        if #lista > 0 then perkPres = lista[rnd(#lista)] end
    end
    if perkPres then
        local n = prestigioDe("perk", perkPres) + 1
        save.prestigio.perk[perkPres] = n
        p = {cat = "perk", id = perkPres, tipo = "prestigioPerk", prestigio = n, rareza = PERKS[perkPres].divino and R_MAX or nil}
    -- elseif tc.perkDivino and not save.tiene.perk.criogeno and rnd() < tc.perkDivino / 100 then
    --     p = {cat = "perk", id = "criogeno", tipo = "nuevo", rareza = R_MAX}
    --     save.tiene.perk.criogeno = true
    elseif tc.perkDivino and #divinosQueFaltan() > 0 and rnd() < tc.perkDivino / 100 then
        -- algo DIVINO SS que todavia no tienes (MAXIMOT 0.8%, GALAXIA 4%)
        local lista = divinosQueFaltan()
        local d = lista[rnd(#lista)]
        p = {cat = d.cat, id = d.id, tipo = "nuevo", rareza = R_MAX}
        save.tiene[d.cat][d.id] = true
        if CON_RAREZA[d.cat] then save.rareza[d.cat][d.id] = R_MAX end
    elseif #sinRareza > 0 and rnd() < 0.35 then
        -- nave, municion o perk nuevo
        p = sinRareza[rnd(#sinRareza)]
        p.tipo = "nuevo"
        save.tiene[p.cat][p.id] = true
    else
        -- arma o armadura con rareza
        local cat = (rnd() < 0.5) and "canon" or "armadura"
        -- local id = ORDEN[cat][rnd(#ORDEN[cat])]
        -- (la EGIDA divina no sale aqui hasta que ya la tengas; despues sus repetidos suben su prestigio)
        local ids = {}
        for _, x in ipairs(ORDEN[cat]) do
            if not CATALOGO[cat][x].divino or save.tiene[cat][x] then ids[#ids + 1] = x end
        end
        local id = ids[rnd(#ids)]
        local r = sortearRareza(tc.prob)
        local actual = save.tiene[cat][id] and rarezaDe(cat, id) or nil
        p = {cat = cat, id = id, rareza = r, antes = actual}
        if not actual then
            p.tipo = "nuevo"
            save.tiene[cat][id] = true
            save.rareza[cat][id] = r
        elseif r > actual then
            p.tipo = "mejora"
            save.rareza[cat][id] = r
            save.fragmentos[cat][id] = 0
        elseif actual >= R_MAX then
            p.rareza = R_MAX
            local pr = prestigioDe(cat, id)
            if pr >= K.PRESTIGIO_MAX then
                p.tipo = "maximo"
                local reembolso = math.floor(tc.oro / 2) + tc.llaves * 200
                save.oro = save.oro + reembolso
                p.oro = reembolso
            else
                -- ya es DIVINO SS: los repetidos llenan su PRESTIGIO
                save.fragPrestigio[cat] = save.fragPrestigio[cat] or {}
                local f = (tonumber(save.fragPrestigio[cat][id]) or 0) + 1
                local necesita = 3 + pr
                p.necesita = necesita
                if f >= necesita then
                    save.prestigio[cat][id] = pr + 1
                    save.fragPrestigio[cat][id] = 0
                    p.tipo = "prestigio"; p.prestigio = pr + 1
                else
                    save.fragPrestigio[cat][id] = f
                    p.tipo = "fragPrestigio"; p.frag = f
                end
            end
        else
            local f = (tonumber(save.fragmentos[cat][id]) or 0) + 1
            local necesita = REPETIDOS[actual]
            p.necesita = necesita
            -- antes se fusionaba solo al juntar los repetidos; ahora lo haces tu en EQUIPO > FUSIONAR
            -- if f >= necesita then
            --     p.tipo = "fusion"
            --     save.rareza[cat][id] = actual + 1
            --     save.fragmentos[cat][id] = 0
            --     p.rareza = actual + 1
            -- else
                p.tipo = "fragmento"
                save.fragmentos[cat][id] = f
                p.frag = f
                p.rareza = actual
                p.listo = f >= necesita
            -- end
        end
    end
    guardar()
    cofre = {t = 0, premio = p, tc = tc}
    sonar(SFX.cofre)
end

-- MaximotOS (idea de Maximo): abrir de una vez todos los cofres de este tipo que te alcancen
-- (con llaves u oro), hasta 10 seguidos, y ver todos los premios juntos
local function abrirVarios(tc)
    if cofre then return end
    if not puedeAbrir(tc) then sonar(SFX.golpe); return end
    local premios = {}
    while puedeAbrir(tc) and #premios < 10 do
        cofre = nil
        abrirCofre(tc)
        if cofre and cofre.premio then premios[#premios + 1] = cofre.premio end
    end
    cofre = {t = 0, tc = tc, varios = premios}
    -- la rareza mas alta que salio, para los rayos
    local mejor
    for _, p in ipairs(premios) do if p.rareza and (not mejor or p.rareza > mejor) then mejor = p.rareza end end
    cofre.premio = mejor and {rareza = mejor} or nil
    cofre.mejor = mejor
end

-- ------------------------------------------------------------------ talentos permanentes (se compran con oro)
local TALENTOS = {
    {id = "ataque",    nombre = "ATAQUE",    desc = "+15% DANO",     max = 5, col = C.rojo},
    {id = "salud",     nombre = "VITALIDAD", desc = "+1 VIDA",       max = 3, col = C.verde},
    {id = "motor",     nombre = "MOTOR",     desc = "+6% VELOCIDAD", max = 5, col = C.cian},
    {id = "iman",      nombre = "IMAN",      desc = "+10 ALCANCE",   max = 5, col = C.morado},
    {id = "sabiduria", nombre = "SABIDURIA", desc = "+10% EXP",      max = 5, col = C.azul},
    {id = "fortuna",   nombre = "FORTUNA",   desc = "+10% OBJETOS",  max = 5, col = C.amarillo},
}

local function costoTalento(t)
    local nv = save.talentos[t.id] or 0
    return math.floor(150 * (nv + 1) ^ 1.5 / 10) * 10
end

local function comprarTalento(t)
    local nv = save.talentos[t.id] or 0
    if nv >= t.max then sonar(SFX.golpe); return end
    local costo = costoTalento(t)
    if save.oro < costo then sonar(SFX.golpe); return end
    save.oro = save.oro - costo
    save.talentos[t.id] = nv + 1
    guardar()
    sonar(SFX.nivel)
end

local function hayTalentoBarato()
    for _, t in ipairs(TALENTOS) do
        if (save.talentos[t.id] or 0) < t.max and save.oro >= costoTalento(t) then return true end
    end
    return false
end

-- ------------------------------------------------------------------ menu principal (lobby)
local TABS = {"COFRES", "EQUIPO", "JUGAR", "TALENTOS", "AJUSTES"}
local PLANETAS = {
    {nombre = "LUNA VERDE",        col = C.verde},
    {nombre = "NEBULOSA ROSA",     col = C.rosa},
    {nombre = "CINTURON NARANJA",  col = C.naranja},
    {nombre = "MAR AZUL",          col = C.azul},
    {nombre = "DESIERTO ROJO",     col = C.rojo},
    {nombre = "HIELO CIAN",        col = C.cian},
    {nombre = "JUNGLA MORADA",     col = C.morado},
    {nombre = "VOLCAN AMARILLO",   col = C.amarillo},
    {nombre = "AGUJERO NEGRO",     col = C.gris},
    -- {nombre = "CORAZON MAXIMOT",   col = C.blanco},
    -- MaximotOS: 5 planetas nuevos antes del final
    {nombre = "PLANETA CRISTAL",   col = C.cian},
    {nombre = "MUNDO TORMENTA",    col = C.azul},
    {nombre = "LUNA DE LAVA",      col = C.naranja},
    {nombre = "BOSQUE ESTELAR",    col = C.verde},
    {nombre = "REINO FANTASMA",    col = C.rosa},
    {nombre = "CORAZON MAXIMOT",   col = C.blanco},
}
local CLIMA = {"esporas", "nebulosa", "brasas", "lluvia", "brasas", "nieve", "esporas", "brasas", "vacio",
    "nieve", "rayos", "brasas", "esporas", "fantasmas", "nebulosa"}
local function temaFondo()
    if not run or estado == "lobby" or estado == "final" then return nil end
    local n = (run.modo == "niveles") and run.nivel or (((run.tier or 1) - 1) % #PLANETAS + 1)
    n = math.max(1, math.min(#PLANETAS, n))
    return n, PLANETAS[n].col, CLIMA[n] or "nebulosa"
end

local lob = {tab = 3, foco = "contenido", tarjeta = 0, equipoSel = 1, talentoSel = 1, cofreSel = 1, ajusteSel = 1, ayuda = false}

-- local function tarjetaAbierta(i) return i == 0 or i <= save.nivelMax end
-- local function tarjetaMax() return math.min(10, save.nivelMax + 1) end
-- MaximotOS: ahora son 15 planetas. Si ya le ganaste al rey en el 10 (tienes la nave CORONA), se abre el 11.
local function tarjetaAbierta(i)
    if save.nivelMax == 10 and save.tiene.nave.corona then save.nivelMax = 11 end
    if lob.dificil then return i >= 1 and i <= (save.nivelMaxDif or 1) end
    return i == 0 or i <= save.nivelMax
end
local function tarjetaMax() return math.min(NIVELES_MAX, (lob.dificil and (save.nivelMaxDif or 1) or save.nivelMax) + 1) end -- se ve el siguiente capitulo bloqueado, no mas

-- ------------------------------------------------------------------ FUSIONAR (idea de Maximo)
-- En EQUIPO, el boton Y abre la lista de tus armas y armaduras. Con los repetidos que juntas en
-- los cofres las subes de rareza (C > B > A > S ...). Si te faltan repetidos, puedes completarlos con oro.
local function listaFusion()
    local l = {}
    for _, cat in ipairs({"canon", "armadura"}) do
        for _, id in ipairs(ORDEN[cat]) do
            if save.tiene[cat][id] then l[#l + 1] = {cat = cat, id = id} end
        end
    end
    return l
end

-- rareza, repetidos que tienes, repetidos que hacen falta, oro para completar los que faltan
local function infoFusion(it)
    local r = rarezaDe(it.cat, it.id)
    if r >= R_MAX then return r, 0, 0, 0 end
    local f = tonumber(save.fragmentos[it.cat][it.id]) or 0
    local n = REPETIDOS[r]
    return r, f, n, math.max(0, n - f) * 150 * r
end

local function hayFusion()
    for _, it in ipairs(listaFusion()) do
        local r, f, n = infoFusion(it)
        if r < R_MAX and f >= n then return true end
    end
    return false
end

local function fusionar(it)
    if not it then return end
    local r, f, n, costo = infoFusion(it)
    if r >= R_MAX or (f < n and save.oro < costo) then sonar(SFX.golpe); return end
    if f < n then save.oro = save.oro - costo; f = n end
    save.fragmentos[it.cat][it.id] = f - n      -- los repetidos que sobran se quedan para la siguiente
    save.rareza[it.cat][it.id] = r + 1
    guardar()
    lob.fusionAnim = {cat = it.cat, id = it.id, r = r + 1}
    sonar(SFX.cofre)
end

-- jugar la tarjeta elegida (y recordarla para la proxima vez)
local ultimaPartida = nil
local function jugarTarjeta(i)
    if not tarjetaAbierta(i) then sonar(SFX.golpe); return end
    save.ultimaTarjeta = i
    guardar()
    sonar(SFX.objeto)
    -- ultimaPartida = (i == 0) and {"infinito"} or {"niveles", i}
    ultimaPartida = (i == 0) and {"infinito"} or {"niveles", i, lob.dificil}
    nuevaPartida(ultimaPartida[1], ultimaPartida[2], ultimaPartida[3])
end

local function cambiarTab(d)
    local nuevo = math.max(1, math.min(#TABS, lob.tab + d))
    if nuevo ~= lob.tab then lob.tab = nuevo; sonar(SFX.menu) end
end

local function cambiarEquipo(cat, d)
    local propios = {}
    for _, id in ipairs(ORDEN[cat]) do if save.tiene[cat][id] then propios[#propios + 1] = id end end
    local idx = 1
    for i, id in ipairs(propios) do if id == save.equipo[cat] then idx = i end end
    idx = idx + d
    if idx < 1 then idx = #propios elseif idx > #propios then idx = 1 end
    save.equipo[cat] = propios[idx]
    guardar()
    sonar(SFX.menu)
end

local function accionLobby(a)
    if cofre then
        if a == "aceptar" or a == "atras" or a == "start" then
            -- A durante la animacion la salta; A otra vez cierra
            if cofre.t < 1.2 then cofre.t = 1.2 else cofre = nil end
        end
        return
    end
    if lob.ayuda then
        if a == "aceptar" or a == "atras" or a == "start" then lob.ayuda = false end
        return
    end
    -- pantalla FUSIONAR
    if lob.fusion then
        if lob.fusionAnim then
            if a == "aceptar" or a == "atras" or a == "start" then lob.fusionAnim = nil end
            return
        end
        local l = listaFusion()
        if a == "arriba" then lob.fusionSel = (lob.fusionSel - 2) % #l + 1; sonar(SFX.menu)
        elseif a == "abajo" then lob.fusionSel = lob.fusionSel % #l + 1; sonar(SFX.menu)
        elseif a == "aceptar" then fusionar(l[lob.fusionSel])
        elseif a == "atras" or a == "fusionar" then lob.fusion = false; sonar(SFX.menu) end
        return
    end
    if a == "fusionar" and lob.foco == "contenido" and TABS[lob.tab] == "EQUIPO" then
        lob.fusion = true; lob.fusionSel = 1; sonar(SFX.menu); return
    end
    -- MaximotOS: pantalla de LOGROS: cualquier boton la cierra; Y en AJUSTES la abre
    if lob.logros then
        if a == "atras" or a == "aceptar" or a == "fusionar" or a == "start" then lob.logros = false; sonar(SFX.menu) end
        return
    end
    if a == "fusionar" and lob.foco == "contenido" and TABS[lob.tab] == "AJUSTES" then
        lob.logros = true; sonar(SFX.menu); return
    end
    -- MaximotOS: boton Y en JUGAR cambia entre NORMAL y MODO DIFICIL (cuando ya ganaste los 15 planetas)
    if a == "fusionar" and lob.foco == "contenido" and TABS[lob.tab] == "JUGAR" then
        if not save.dificilAbierto then sonar(SFX.golpe); return end
        lob.dificil = not lob.dificil
        lob.tarjeta = lob.dificil and math.max(1, math.min(NIVELES_MAX, save.nivelMaxDif or 1)) or math.min(NIVELES_MAX, save.nivelMax)
        sonar(SFX.menu); return
    end
    if a == "tabIzq" then cambiarTab(-1); return end
    if a == "tabDer" then cambiarTab(1); return end
    -- START desde cualquier pestana: a jugar directo
    if a == "start" then lob.tab = 3; lob.foco = "contenido"; jugarTarjeta(lob.tarjeta); return end

    if lob.foco == "barra" then
        if a == "izq" then cambiarTab(-1)
        elseif a == "der" then cambiarTab(1)
        elseif a == "arriba" or a == "aceptar" then lob.foco = "contenido"; sonar(SFX.menu) end
        return
    end
    if a == "atras" then lob.foco = "barra"; sonar(SFX.menu); return end

    local tab = TABS[lob.tab]
    if tab == "JUGAR" then
        if a == "izq" then lob.tarjeta = math.max(lob.dificil and 1 or 0, lob.tarjeta - 1); sonar(SFX.menu)   -- en DIFICIL no hay infinito
        elseif a == "der" then
            if lob.tarjeta < tarjetaMax() then lob.tarjeta = lob.tarjeta + 1; sonar(SFX.menu) end
        elseif a == "abajo" then lob.foco = "barra"
        elseif a == "aceptar" then jugarTarjeta(lob.tarjeta) end
    elseif tab == "EQUIPO" then
        if a == "arriba" then lob.equipoSel = math.max(1, lob.equipoSel - 1); sonar(SFX.menu)
        elseif a == "abajo" then
            if lob.equipoSel == #CATEGORIAS then lob.foco = "barra" else lob.equipoSel = lob.equipoSel + 1 end
            sonar(SFX.menu)
        elseif a == "izq" then cambiarEquipo(CATEGORIAS[lob.equipoSel], -1)
        elseif a == "der" or a == "aceptar" then cambiarEquipo(CATEGORIAS[lob.equipoSel], 1) end
    elseif tab == "TALENTOS" then
        local s = lob.talentoSel
        if a == "izq" and s % 2 == 0 then lob.talentoSel = s - 1; sonar(SFX.menu)
        elseif a == "der" and s % 2 == 1 then lob.talentoSel = s + 1; sonar(SFX.menu)
        elseif a == "arriba" and s > 2 then lob.talentoSel = s - 2; sonar(SFX.menu)
        elseif a == "abajo" then
            if s > 4 then lob.foco = "barra" else lob.talentoSel = s + 2 end
            sonar(SFX.menu)
        elseif a == "aceptar" then comprarTalento(TALENTOS[s]) end
    elseif tab == "COFRES" then
        -- fila de arriba: 1 2 3 ; fila de abajo: 4 5
        local s, n = lob.cofreSel, #TIPOS_COFRE
        if a == "izq" and s ~= 1 and s ~= 4 then lob.cofreSel = s - 1; sonar(SFX.menu)
        elseif a == "der" and s ~= 3 and s < n then lob.cofreSel = s + 1; sonar(SFX.menu)
        elseif a == "arriba" and s > 3 then lob.cofreSel = (s == 4) and 1 or 3; sonar(SFX.menu)
        elseif a == "abajo" then
            if s > 3 then lob.foco = "barra" else lob.cofreSel = (s == 1) and 4 or 5 end
            sonar(SFX.menu)
        elseif a == "aceptar" then abrirCofre(TIPOS_COFRE[s])
        elseif a == "fusionar" then abrirVarios(TIPOS_COFRE[s]) end   -- boton Y: abrir todos los que alcancen
    elseif tab == "AJUSTES" then
        if a == "arriba" then lob.ajusteSel = math.max(1, lob.ajusteSel - 1); sonar(SFX.menu)
        elseif a == "abajo" then
            if lob.ajusteSel == 4 then lob.foco = "barra" else lob.ajusteSel = lob.ajusteSel + 1 end
            sonar(SFX.menu)
        elseif a == "aceptar" or a == "izq" or a == "der" then
            if lob.ajusteSel == 1 then
                save.sonido = not save.sonido
                love.audio.setVolume(save.sonido and 1 or 0)
                guardar()
                sonar(SFX.menu)
            elseif lob.ajusteSel == 2 then
                save.musica = not save.musica
                if not save.musica then musica(nil) end
                guardar()
                sonar(SFX.menu)
            elseif lob.ajusteSel == 3 and a == "aceptar" then
                lob.ayuda = true
            elseif lob.ajusteSel == 4 and a == "aceptar" then
                love.event.quit()
            end
        end
    end
end

-- ------------------------------------------------------------------ entrada unificada (teclado y mando)
local ultimo = {}
local function accion(a)
    -- evita dobles (mando y teclado a la vez)
    local ahora = love.timer.getTime()
    if ultimo[a] and ahora - ultimo[a] < 0.08 then return end
    ultimo[a] = ahora

    if estado == "lobby" then
        accionLobby(a)

    elseif estado == "jugando" then
        if a == "start" then pausaSel = 1; estado = "pausa"
        elseif a == "bomba" then usarBomba() end

    elseif estado == "pausa" then
        if a == "arriba" or a == "abajo" then pausaSel = 3 - pausaSel; sonar(SFX.menu)
        elseif a == "start" or a == "atras" then estado = "jugando"
        elseif a == "aceptar" then
            if pausaSel == 1 then estado = "jugando" else terminarPartida() end
        end

    elseif estado == "mejora" then
        if mejoraEspera > 0 then return end
        if a == "izq" or a == "arriba" then mejoraSel = (mejoraSel - 2) % #mejoraOpciones + 1; sonar(SFX.menu)
        elseif a == "der" or a == "abajo" then mejoraSel = mejoraSel % #mejoraOpciones + 1; sonar(SFX.menu)
        elseif a == "aceptar" or a == "start" then
            if mejoraOpciones[mejoraSel] then aplicarMejora(mejoraOpciones[mejoraSel]) else estado = "jugando" end
            sonar(SFX.objeto)
        end

    elseif estado == "final" then
        if run.finalT > 2 and (a == "aceptar" or a == "start" or a == "atras") then estado = "victoria" end

    elseif estado == "gameover" or estado == "victoria" then
        if finEspera > 0 then return end
        if estado == "gameover" and ultimaPartida and (a == "aceptar" or a == "start") then
            -- reintentar al instante, mismo modo y capitulo
            sonar(SFX.objeto)
            nuevaPartida(ultimaPartida[1], ultimaPartida[2], ultimaPartida[3])
        elseif a == "aceptar" or a == "start" or a == "atras" then
            estado = "lobby"
            lob.foco = "contenido"
            lob.tab = 3
            if run.modo == "niveles" then lob.tarjeta = math.min(NIVELES_MAX, save.nivelMax) end
        end
    end
end

-- TECLADO DE PC (la consola manda z, x, enter, esc, q, e y flechas)
--   mover: WASD o flechas      disparar / aceptar: ESPACIO, J o Z
--   bomba: SHIFT, K o X        atras / pausa: ESC o BORRAR
--   jugar / pausa: ENTER       pestanas: Q y E       pantalla completa: F11
K.TECLAS_PC = {w = true, a = true, s = true, d = true, space = true, j = true, k = true, lshift = true, rshift = true, backspace = true, p = true, f11 = true}
function love.keypressed(k)
    if K.TECLAS_PC[k] then usaTeclado = true end
    if k == "f11" then love.window.setFullscreen(not love.window.getFullscreen()); love.resize(love.graphics.getDimensions()); return end
    if k == "up" or k == "w" then accion("arriba")
    elseif k == "down" or k == "s" then accion("abajo")
    elseif k == "left" or k == "a" then accion("izq")
    elseif k == "right" or k == "d" then accion("der")
    elseif k == "z" or k == "space" or k == "j" then accion("aceptar")
    elseif k == "lshift" or k == "rshift" or k == "k" then
        if estado == "jugando" then accion("bomba") end
    elseif k == "x" then
        if estado == "jugando" then accion("bomba") else accion("atras") end
    elseif k == "backspace" then
        if estado == "jugando" then accion("start") else accion("atras") end
    elseif k == "p" then
        if estado == "jugando" or estado == "pausa" then accion("start") end
    elseif k == "q" then
        if estado == "jugando" then accion("bomba") else accion("tabIzq") end
    elseif k == "e" then
        if estado ~= "jugando" then accion("tabDer") end
    elseif k == "f" then
        if estado == "lobby" then accion("fusionar") end   -- FUSIONAR en la PC
    elseif k == "return" or k == "kpenter" then accion("start")
    elseif k == "escape" then
        if estado == "jugando" then accion("start") else accion("atras") end
    end
end

function love.gamepadpressed(js, b)
    usaTeclado = false
    if b == "dpup" then accion("arriba")
    elseif b == "dpdown" then accion("abajo")
    elseif b == "dpleft" then accion("izq")
    elseif b == "dpright" then accion("der")
    elseif b == "a" then accion("aceptar")
    elseif b == "b" then
        if estado == "jugando" then accion("bomba") else accion("atras") end
    elseif b == "leftshoulder" then
        if estado == "jugando" then accion("bomba") else accion("tabIzq") end
    elseif b == "rightshoulder" then
        if estado ~= "jugando" then accion("tabDer") end
    elseif b == "y" or b == "x" then
        if estado == "lobby" then accion("fusionar") end   -- FUSIONAR (X o Y, por si la consola los tiene al reves)
    elseif b == "start" then
        if js:isGamepadDown("back") then love.event.quit() else accion("start") end
    end
end

-- stick izquierdo en menus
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
                if math.abs(ay) > math.abs(ax) then
                    accion(ay < 0 and "arriba" or "abajo")
                else
                    accion(ax < 0 and "izq" or "der")
                end
            end
        end
    end
end

-- mantener presionada una direccion en los menus la repite (rapido para recorrer listas)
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
    if estado ~= rep.estado then
        -- al cambiar de pantalla (ej. subir de nivel mientras te mueves) hay que soltar primero
        rep.estado = estado; rep.dir = d; rep.soltar = d ~= nil
    end
    if estado == "jugando" or estado == "final" then return end
    if rep.soltar then
        if d then return end
        rep.soltar = false
    end
    if d ~= rep.dir then rep.dir = d; rep.t = 0.32; return end -- el primer toque ya lo atendio el evento
    if not d then return end
    rep.t = rep.t - dt
    if rep.t <= 0 then
        rep.t = 0.08
        ultimo[d] = nil
        accion(d)
    end
end

-- ------------------------------------------------------------------ LOVE
function love.load()
    crearFuente()
    crearFuente7()
    love.graphics.setDefaultFilter("nearest", "nearest")
    love.mouse.setVisible(false)
    canvas = love.graphics.newCanvas(W, H)
    cargarSprites()
    cargarIconos()
    cargarSonidos()
    cargarMusica()
    cargarGuardado()
    love.audio.setVolume(save.sonido and 1 or 0)
    -- el menu abre en el ultimo capitulo que jugaste
    local ut = save.ultimaTarjeta or 0
    lob.tarjeta = tarjetaAbierta(ut) and ut or 0
    crearEstrellas()
    balas, balasEnemigas, enemigos, objetos, particulas, textos = {}, {}, {}, {}, {}, {}
    love.resize(love.graphics.getDimensions())
end

function love.resize(w, h)
    local s = math.min(w / W, h / H)
    -- escala = (s >= 1) and math.floor(s) or s  -- antes: solo saltos exactos (en 720 quedaba un cuadro de 600 con bordes negros)
    escala = s  -- MaximotOS: llena toda la pantalla (720 / 200 = 3.6)
    -- resolucion interna = la de la pantalla (hasta 6x), asi el texto se ve nitido
    -- local nuevo = (escala >= 2) and math.min(6, math.floor(escala)) or 1
    local nuevo = (escala >= 2) and math.min(6, escala) or 1  -- MaximotOS: se dibuja directo a la resolucion de la pantalla
    if nuevo ~= RES or not canvas then
        RES = nuevo
        canvas = love.graphics.newCanvas(math.floor(W * RES + 0.5), math.floor(H * RES + 0.5))
    end
    offX = math.floor((w - W * escala) / 2)
    offY = math.floor((h - H * escala) / 2)
end

function love.update(dt)
    dt = math.min(dt, 1 / 20)
    tiempo = tiempo + dt
    temblor = math.max(0, temblor - dt)
    stickMenus()
    repetirMenus(dt)
    finEspera = math.max(0, finEspera - dt)

    -- musica segun lo que pasa en pantalla
    if not save.musica then musica(nil)
    elseif estado == "jugando" or estado == "pausa" or estado == "mejora" then
        -- musica(jefeActivo and "jefe" or "batalla")
        -- MaximotOS: la cancion cambia segun el planeta
        local nt = temaFondo() or 1
        local BAT = {"batalla", "batalla2", "batalla3", "batalla4"}
        musica(jefeActivo and ((nt % 2 == 0) and "jefe2" or "jefe") or BAT[(nt - 1) % #BAT + 1])
    elseif estado == "final" or estado == "victoria" then musica("final")
    else musica("menu") end
    if musicaActual then musicaActual:setVolume((estado == "pausa") and 0.25 or 0.7) end

    for _, s in ipairs(estrellas) do
        s.y = s.y + s.v * dt * ((estado == "jugando") and 1 or 0.4)
        if s.y > H then s.y = 0; s.x = rnd() * W end
    end

    if estado == "jugando" then
        actualizarPartida(dt)
    elseif estado == "mejora" then
        mejoraEspera = math.max(0, mejoraEspera - dt)
    elseif estado == "final" then
        run.finalT = run.finalT + dt
    elseif estado == "lobby" and cofre then
        cofre.t = cofre.t + dt
    end

    if estado ~= "pausa" and estado ~= "mejora" then
        local n = 0
        for i = 1, #particulas do
            local p = particulas[i]
            p.x = p.x + p.vx * dt
            p.y = p.y + p.vy * dt
            p.vida = p.vida - dt
            if p.vida > 0 then n = n + 1; particulas[n] = p end
        end
        for i = #particulas, n + 1, -1 do particulas[i] = nil end
        local m = 0
        for i = 1, #textos do
            local t = textos[i]
            t.y = t.y - 15 * dt
            t.vida = t.vida - dt
            if t.vida > 0 then m = m + 1; textos[m] = t end
        end
        for i = #textos, m + 1, -1 do textos[i] = nil end
    end
end

-- ------------------------------------------------------------------ dibujo
local function dibujarSprite(img, x, y, destello)
    love.graphics.setColor(1, 1, 1, 1)
    local px, py = math.floor(x - img:getWidth() / 2), math.floor(y - img:getHeight() / 2)
    love.graphics.draw(img, px, py)
    if destello then
        love.graphics.setBlendMode("add")
        love.graphics.draw(img, px, py)
        love.graphics.draw(img, px, py)
        love.graphics.setBlendMode("alpha")
    end
end

-- MaximotOS (Maximo dijo que se veia siempre igual): cada planeta tiene su propio fondo.
-- clima: lluvia, nieve, brasas, esporas, rayos o fantasmas. En modo infinito cambia cada nivel.
local function dibujarFondoPlaneta()
    local n, col, clima = temaFondo()
    if not n then return end
    local t = tiempo
    -- cielo teñido del color del planeta
    color({col[1] * 0.12, col[2] * 0.12, col[3] * 0.16})
    love.graphics.rectangle("fill", 0, 0, W, H)
    -- nubes de nebulosa que se mueven lento
    for k = 1, 5 do
        local x = (k * 61 + t * (3 + k)) % (W + 80) - 40
        local y = (k * 47 + t * 6) % (H + 80) - 40
        color(col, 0.05)
        love.graphics.circle("fill", x, y, 26 + k * 6)
        love.graphics.circle("fill", x + 14, y + 8, 18 + k * 4)
    end
    -- el planeta grande al fondo, bajando muy despacio
    local py = ((t * 2) % (H + 140)) - 70
    local px = 40 + (n * 53) % 120
    local r = 28 + (n % 3) * 6
    color({col[1] * 0.3, col[2] * 0.3, col[3] * 0.35}, 0.9)
    love.graphics.circle("fill", px, py, r)
    color({col[1] * 0.45, col[2] * 0.45, col[3] * 0.5}, 0.9)
    love.graphics.circle("fill", px - r * 0.15, py - r * 0.15, r * 0.8)
    color(C.blanco, 0.08)
    love.graphics.circle("fill", px - r * 0.35, py - r * 0.35, r * 0.3)
    if n % 2 == 0 then
        color(col, 0.25)
        love.graphics.ellipse("line", px, py, r + 14, 5)
    end
    if clima == "vacio" then
        -- agujero negro que gira
        for k = 5, 1, -1 do
            color(k % 2 == 0 and C.morado or C.gris, 0.12)
            love.graphics.circle("line", W / 2, 70, k * 9 + math.sin(t * 2 + k) * 2)
        end
        return
    end
    -- clima del planeta (sin guardar nada: la posicion sale del tiempo)
    for k = 1, 36 do
        local bx, by = (k * 37) % W, (k * 53) % H
        if clima == "lluvia" then
            local x, y = (bx - t * 20) % W, (by + t * 160 + k * 7) % H
            color(C.azul, 0.35); love.graphics.rectangle("fill", x, y, 1, 4)
        elseif clima == "nieve" then
            local x, y = (bx + math.sin(t + k) * 6) % W, (by + t * 18) % H
            color(C.blanco, 0.45); love.graphics.rectangle("fill", x, y, 1, 1)
        elseif clima == "brasas" then
            local x, y = (bx + math.sin(t * 2 + k) * 4) % W, (by - t * 25) % H
            color((k % 2 == 0) and C.naranja or C.amarillo, 0.5); love.graphics.rectangle("fill", x, y, 1, 1)
        elseif clima == "esporas" then
            local x, y = (bx + math.sin(t * 0.7 + k) * 10) % W, (by + t * 8) % H
            color(col, 0.4); love.graphics.circle("fill", x, y, 1 + (k % 2))
        elseif clima == "fantasmas" and k <= 6 then
            local x, y = (bx + t * 10) % (W + 20) - 10, (by + math.sin(t + k) * 8) % H
            color(C.blanco, 0.07 + 0.05 * math.sin(t * 2 + k))
            love.graphics.circle("fill", x, y, 6); love.graphics.rectangle("fill", x - 6, y, 12, 7)
        elseif clima == "nebulosa" and k <= 12 then
            local x, y = (bx + t * 5) % W, (by + t * 12) % H
            color(ARCOIRIS[k % 6 + 1], 0.3); love.graphics.rectangle("fill", x, y, 1, 1)
        end
    end
    -- tormenta: un rayo de vez en cuando
    if clima == "rayos" and (t % 4) < 0.12 then
        color(C.blanco, 0.18); love.graphics.rectangle("fill", 0, 0, W, H)
        color(C.cian, 0.7)
        local x = (math.floor(t / 4) * 71) % W
        local y = 0
        for _ = 1, 6 do
            local nx, ny = x + rnd(-10, 10), y + 18
            love.graphics.line(x, y, nx, ny); x, y = nx, ny
        end
    end
end

local function dibujarEstrellas()
    dibujarFondoPlaneta()
    for _, s in ipairs(estrellas) do
        color(s.capa == 3 and s.col or C.gris, 0.35 + s.capa * 0.2)
        love.graphics.rectangle("fill", math.floor(s.x), math.floor(s.y), 1, s.capa == 3 and 2 or 1)
    end
end

local function panel(x, y, w, h, borde)
    color(C.panel, 0.92)
    love.graphics.rectangle("fill", x, y, w, h)
    color(borde or C.oscuro)
    love.graphics.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1)
end

-- guia de botones: cada boton como una teclita de color + lo que hace
local COL_BOTON = {A = C.verde, B = C.rojo, START = C.amarillo, ["L1/R1"] = C.azul, ["+"] = C.gris, Y = C.morado}
-- en PC se muestran las teclas; con mando (o en la consola) los botones
usaTeclado = (love.system.getOS() ~= "Linux")
K.TECLA = {A = "ESPACIO", B = "ESC", START = "ENTER", ["+"] = "WASD", X = "X", Y = "F", L1 = "Q", R1 = "E", ["L1/R1"] = "Q/E", ["L1 R1"] = "Q E"}

local function botones(lista, y)
    local partes, ancho = {}, 0
    for k, b in ipairs(lista) do
        local etiqueta = usaTeclado and K.TECLA[b[1]] or b[1]
        local wb, wt = textoAncho(etiqueta, 1) + 4, textoAncho(b[2], 1)
        partes[k] = {etiqueta, b[2], wb, wt, b[1]}
        ancho = ancho + wb + 3 + wt + ((k > 1) and 9 or 0)
    end
    local x = math.floor((W - ancho) / 2)
    for k, p in ipairs(partes) do
        if k > 1 then x = x + 9 end
        local cb = COL_BOTON[p[5]] or C.gris
        color({cb[1] * 0.5, cb[2] * 0.5, cb[3] * 0.5}); love.graphics.rectangle("fill", x, y, p[3], 8)
        color(cb); love.graphics.rectangle("fill", x, y - 1, p[3], 8)
        texto(p[1], x + 2, y + 1, 1, C.fondo)
        x = x + p[3] + 3
        texto(p[2], x, y + 1, 1, C.blanco)
        x = x + p[4]
    end
end

local function dibujarHUD()
    local _, _, multi = stats()
    texto(string.format("%07d", run.puntos), 2, 2, 1, C.blanco)
    if run.modo == "infinito" then
        local m = math.floor(run.t / 60)
        local s = math.floor(run.t % 60)
        textoCentro(string.format("%d:%02d  D%d", m, s, run.tier), 2, 1, C.gris)
    else
        textoCentro("NIVEL " .. run.nivel, 2, 1, C.gris)
    end
    for i = 1, math.min(j.vidas, 6) do
        local x = W - 5 - (i - 1) * 6
        color(C.rojo)
        love.graphics.polygon("fill", x, 2, x - 2, 7, x + 2, 7)
    end
    -- segunda linea
    texto("NV" .. j.nivel, 2, 10, 1, C.verde)
    local x = 22
    if multi > 1 then texto("x" .. multi, x, 10, 1, C.rojo); x = x + 12 end
    if j.escudo > 0 then texto("ESC", x, 10, 1, C.cian); x = x + 14 end
    if j.rapido > 0 then texto("RAP", x, 10, 1, C.amarillo); x = x + 14 end
    if j.poder > 0 then texto("POD", x, 10, 1, C.rojo); x = x + 14 end
    for i = 1, math.min(j.bombas, 9) do
        color(C.naranja)
        love.graphics.circle("fill", W - 4 - (i - 1) * 5, 12, 2)
    end
    -- llaves
    if save.llaves > 0 then
        love.graphics.setColor(1, 1, 1)
        love.graphics.draw(SPR.llave, W - 20, 17)
        texto(save.llaves, W - 10, 17, 1, C.amarillo)
    end
    -- barra de experiencia
    color(C.oscuro)
    love.graphics.rectangle("fill", 0, H - 2, W, 2)
    color(C.verde)
    love.graphics.rectangle("fill", 0, H - 2, W * math.min(1, j.xp / j.xpSig), 2)
    -- vida del jefe
    if jefeActivo and not jefeActivo.entrando then
        color(C.oscuro)
        love.graphics.rectangle("fill", 40, 19, W - 80, 3)
        color(C.rojo)
        love.graphics.rectangle("fill", 40, 19, (W - 80) * math.max(0, jefeActivo.vida) / jefeActivo.vidaMax, 3)
    end
end

local function dibujarPartida()
    -- objetos
    for _, o in ipairs(objetos) do
        local ob = OBJ[o.tipo]
        local brillo = 0.75 + 0.25 * math.sin(o.t * 10)
        color(ob.col, brillo)
        if o.tipo == "E" and not (o.t > K.ORBE_VIDA - 1.5 and math.floor(o.t * 10) % 2 == 0) then
            local r = o.tam or 2
            color(C.verde, 0.35)
            love.graphics.circle("fill", o.x, o.y, r + 1.5)
            color(C.verde)
            love.graphics.circle("fill", o.x, o.y, r)
            color(C.blanco, brillo)
            love.graphics.rectangle("fill", math.floor(o.x - 1), math.floor(o.y - 1), 1, 1)
        elseif o.tipo == "E" then
            -- parpadeo: este cuadro no se dibuja
        elseif o.tipo == "G" then
            love.graphics.polygon("fill", o.x, o.y - 3, o.x + 3, o.y, o.x, o.y + 3, o.x - 3, o.y)
        else
            love.graphics.rectangle("fill", o.x - 4, o.y - 4, 9, 9)
            color(C.fondo)
            love.graphics.rectangle("fill", o.x - 3, o.y - 3, 7, 7)
            texto(o.tipo, o.x - 1, o.y - 2, 1, ob.col)
        end
    end

    -- enemigos
    for _, e in ipairs(enemigos) do
        dibujarSprite(e.spr, e.x, e.y, e.golpe > 0 or (e.furia and math.floor(tiempo * 6) % 4 == 0))
        if e.lento > 0 then
            color(C.cian, 0.5)
            love.graphics.rectangle("line", math.floor(e.x - e.w / 2) - 0.5, math.floor(e.y - e.h / 2) - 0.5, e.w + 1, e.h + 1)
        end
    end

    -- MaximotOS: contador de COMBO
    if (run.combo or 0) >= 5 and estado ~= "gameover" then
        local mult = math.min(4, 1 + math.floor(run.combo / 10) * 0.5)
        local col = (run.combo >= 50) and ARCOIRIS[math.floor(tiempo * 10) % 6 + 1] or ((run.combo >= 25) and C.naranja or C.amarillo)
        texto("COMBO " .. run.combo, 3, 24, 1, col)
        texto("PUNTOS X" .. mult, 3, 32, 1, C.gris)
        color(col, 0.8); love.graphics.rectangle("fill", 3, 40, 40 * math.max(0, run.comboT or 0) / 2.5, 1)
    end
    -- laser
    if j.laserActivo > 0 and estado ~= "gameover" then
        local ancho = 2 + 2 * j.m.laser + (j.evo.laser and 3 or 0)
        color(C.azul, 0.6)
        love.graphics.rectangle("fill", math.floor(j.x - ancho / 2 - 1), 0, ancho + 2, j.y - 4)
        color((math.floor(tiempo * 30) % 2 == 0) and C.cian or C.blanco)
        love.graphics.rectangle("fill", math.floor(j.x - ancho / 2), 0, ancho, j.y - 4)
    end

    -- balas
    for _, b in ipairs(balas) do
        if b.misil then
            -- misil: cuerpo gris, punta naranja y fuego que parpadea atras, girado hacia donde va
            love.graphics.push()
            love.graphics.translate(b.x, b.y)
            love.graphics.rotate(math.atan2(b.vy, b.vx) + math.pi / 2)
            if b.esc then love.graphics.scale(b.esc, b.esc) end   -- misil grande con BALAS GRANDES
            color(C.blanco); love.graphics.rectangle("fill", -1, -2, 2, 5)
            color(C.naranja); love.graphics.rectangle("fill", -1, -4, 2, 2)
            color(C.rojo); love.graphics.rectangle("fill", -2, 2, 1, 2); love.graphics.rectangle("fill", 1, 2, 1, 2)
            color((math.floor(tiempo * 30) % 2 == 0) and C.amarillo or C.naranja)
            love.graphics.rectangle("fill", -1, 3, 2, 1 + math.floor(tiempo * 30) % 3)
            love.graphics.pop()
        else
            color(b.col or C.amarillo)
            love.graphics.rectangle("fill", math.floor(b.x - b.w / 2), math.floor(b.y - b.h / 2), b.w, b.h)
        end
    end
    for _, b in ipairs(balasEnemigas) do
        color((math.floor(tiempo * 12) % 2 == 0) and C.rosa or C.blanco)
        love.graphics.rectangle("fill", math.floor(b.x - 1), math.floor(b.y - 1), 3, 3)
    end

    -- jugador
    if estado ~= "gameover" and estado ~= "victoria" and (j.invencible <= 0 or math.floor(tiempo * 15) % 2 == 0) then
        dibujarSprite(SPR[j.nave] or SPR.maximot, j.x, j.y)
        color((math.floor(tiempo * 20) % 2 == 0) and C.naranja or C.amarillo)
        love.graphics.rectangle("fill", math.floor(j.x) - 1, math.floor(j.y) + 4, 2, 2)
        if j.escudo > 0 then
            color(C.cian, 0.5 + 0.3 * math.sin(tiempo * 12))
            love.graphics.circle("line", j.x, j.y, 9)
        end
        local lados = {-14, 14}
        for i = 1, j.m.ayudante do
            dibujarSprite(SPR.ayudante, j.x + lados[i], j.y + 2 + math.sin(tiempo * 4 + i) * 1.5)
        end
        -- barra de calor del canon (solo cuando se esta calentando)
        if estado == "jugando" and (j.calor > 0.25 or j.sobrecalentado > 0) then
            local bx, by = math.floor(j.x) - 6, math.floor(j.y) + 8
            color(C.negro or {0, 0, 0}, 0.7); love.graphics.rectangle("fill", bx - 1, by - 1, 14, 3)
            local parpadea = j.sobrecalentado > 0 and math.floor(tiempo * 10) % 2 == 0
            color(parpadea and C.blanco or (j.calor > 0.75 and C.rojo or C.naranja))
            love.graphics.rectangle("fill", bx, by, math.max(1, math.floor(12 * j.calor + 0.5)), 1)
        end
    end

    -- particulas y textos
    for _, p in ipairs(particulas) do
        color(p.col, math.min(1, p.vida * 2))
        love.graphics.rectangle("fill", math.floor(p.x), math.floor(p.y), 1, 1)
    end
    for _, t in ipairs(textos) do texto(t.s, t.x, t.y, 1, t.col) end

    dibujarHUD()

    if run.aviso then
        local a = math.min(1, run.aviso.t * 2)
        textoCentro(run.aviso.s1, 78, 2, ARCOIRIS[math.floor(tiempo * 8) % 6 + 1], a)
        if run.aviso.s2 then textoCentro(run.aviso.s2, 94, 1, C.blanco, a) end
    end
end

-- ------------------------------------------------------------------ menu principal estilo lobby
-- cofre dibujado a mano con los colores de su tipo (13x9 pixeles por escala)
local function dibujarCofreTipo(tc, cx, cy, s)
    local x, y = math.floor(cx - 6.5 * s), math.floor(cy - 4.5 * s)
    local function r(px, py, w, h, col) color(col); love.graphics.rectangle("fill", x + px * s, y + py * s, w * s, h * s) end
    local oscuro = {tc.base[1] * 0.55, tc.base[2] * 0.55, tc.base[3] * 0.55}
    r(0, 0, 13, 4, tc.base)          -- tapa
    r(0, 4, 13, 5, oscuro)           -- cuerpo
    r(0, 3, 13, 1, tc.filo)          -- borde de la tapa
    r(1, 0, 1, 9, tc.filo); r(11, 0, 1, 9, tc.filo)
    r(0, 8, 13, 1, tc.filo)
    r(5, 3, 3, 3, C.blanco); r(6, 4, 1, 1, C.fondo)   -- cerradura
    color(C.blanco, 0.45); love.graphics.rectangle("fill", x + 2 * s, y + s * 0.5, 9 * s, math.max(1, s * 0.5))
    if tc.nombre == "GALAXIA" then
        for k = 0, 3 do
            local a = 0.5 + 0.5 * math.sin(tiempo * 5 + k * 1.7)
            color(C.blanco, a)
            love.graphics.rectangle("fill", x + ({2, 10, 4, 8})[k + 1] * s, y + ({1, 2, 6, 5})[k + 1] * s, math.max(1, s * 0.5), math.max(1, s * 0.5))
        end
    end
    if tc.nombre == "MAXIMOT" then
        for k = 0, 2 do
            local col = ARCOIRIS[(k + math.floor(tiempo * 8)) % 6 + 1]
            color(col); love.graphics.rectangle("fill", x + (3 + k * 3) * s, y + s, s, s)
        end
    end
end

local function moneda(x, y)
    color(C.naranja); love.graphics.circle("fill", x, y, 3)
    color(C.amarillo); love.graphics.circle("fill", x - 0.5, y - 0.5, 2)
end

local function boton3D(x, y, w, h, col, txt, t, activo)
    local hund = activo and math.floor(tiempo * 4) % 2 or 0
    color({col[1] * 0.5, col[2] * 0.5, col[3] * 0.5})
    love.graphics.rectangle("fill", x, y + 2, w, h)
    color(col)
    love.graphics.rectangle("fill", x, y + hund, w, h - 1)
    color(C.blanco, 0.35)
    love.graphics.rectangle("fill", x + 1, y + hund + 1, w - 2, 2)
    texto(txt, x + (w - textoAncho(txt, t)) / 2, y + hund + (h - 5 * t) / 2, t, C.blanco)
end

local function xpCuentaSig() return 100 + 60 * (save.cuentaNivel - 1) end

local function dibujarBarraSuperior()
    color(C.panel); love.graphics.rectangle("fill", 0, 0, W, 17)
    color(C.oscuro); love.graphics.rectangle("fill", 0, 17, W, 1)
    -- avatar
    color(C.fondo); love.graphics.rectangle("fill", 2, 2, 14, 14)
    color(C.amarillo); love.graphics.rectangle("line", 2.5, 2.5, 13, 13)
    dibujarSprite(SPR[save.equipo.nave] or SPR.maximot, 9, 9)
    texto("NV " .. save.cuentaNivel, 20, 3, 1, C.blanco)
    color(C.oscuro); love.graphics.rectangle("fill", 20, 11, 44, 3)
    color(C.verde); love.graphics.rectangle("fill", 20, 11, 44 * math.min(1, save.cuentaXP / xpCuentaSig()), 3)
    -- oro y llaves
    local oro = tostring(save.oro)
    color(C.fondo); love.graphics.rectangle("fill", 104, 4, 52, 10)
    moneda(110, 9)
    texto(oro, 116, 6, 1, C.amarillo)
    color(C.fondo); love.graphics.rectangle("fill", 160, 4, 38, 10)
    love.graphics.setColor(1, 1, 1); love.graphics.draw(SPR.llave, 162, 7)
    texto(save.llaves, 173, 6, 1, C.amarillo)
end

local function iconoTab(i, cx, cy, activo)
    local col = activo and C.amarillo or C.gris
    if i == 1 then
        love.graphics.setColor(1, 1, 1, activo and 1 or 0.6)
        love.graphics.draw(SPR.cofre, cx - 6, cy - 4)
    elseif i == 2 then
        love.graphics.setColor(1, 1, 1, activo and 1 or 0.6)
        local im = SPR[save.equipo.nave] or SPR.maximot
        love.graphics.draw(im, math.floor(cx - im:getWidth() / 2), math.floor(cy - im:getHeight() / 2))
    elseif i == 3 then
        color(activo and C.verde or C.oscuro)
        love.graphics.circle("fill", cx, cy, 7)
        color(C.blanco)
        love.graphics.polygon("fill", cx - 2, cy - 4, cx - 2, cy + 4, cx + 4, cy)
    elseif i == 4 then
        color(col)
        love.graphics.polygon("fill", cx, cy - 5, cx + 5, cy, cx + 2, cy, cx + 2, cy + 5, cx - 2, cy + 5, cx - 2, cy, cx - 5, cy)
    else
        color(col)
        love.graphics.circle("line", cx, cy, 4)
        for k = 0, 5 do
            local a = k * math.pi / 3 + tiempo * (activo and 1 or 0)
            love.graphics.rectangle("fill", math.floor(cx + math.cos(a) * 5) - 1, math.floor(cy + math.sin(a) * 5) - 1, 2, 2)
        end
    end
end

local function dibujarBarraInferior()
    local y0 = 170
    color(C.panel); love.graphics.rectangle("fill", 0, y0, W, H - y0)
    color(C.oscuro); love.graphics.rectangle("fill", 0, y0, W, 1)
    for i, nombre in ipairs(TABS) do
        local x = (i - 1) * 40
        local activo = i == lob.tab
        local yy = activo and y0 - 2 or y0
        if activo then
            color(C.fondo); love.graphics.rectangle("fill", x + 1, yy, 38, H - yy)
            color(C.amarillo); love.graphics.rectangle("line", x + 1.5, yy + 0.5, 37, H - yy)
        end
        iconoTab(i, x + 20, yy + 11, activo)
        texto(nombre, x + 20 - textoAncho(nombre, 1) / 2, yy + 21, 1, activo and C.amarillo or C.gris)
        -- avisos (!)
        local avisoTab = (i == 1 and (puedeAbrir(TIPOS_COFRE[1]) or puedeAbrir(TIPOS_COFRE[3]))) or (i == 4 and hayTalentoBarato())
            or (i == 2 and hayFusion())   -- MaximotOS: "!" en EQUIPO cuando puedes FUSIONAR algo
        if avisoTab then
            color(C.rojo); love.graphics.circle("fill", x + 33, yy + 4, 3)
            texto("!", x + 32, yy + 2, 1, C.blanco)
        end
    end
    if lob.foco == "barra" and math.floor(tiempo * 3) % 2 == 0 then
        local x = (lob.tab - 1) * 40
        texto("<", x - 3, y0 + 10, 1, C.amarillo)
        texto(">", x + 40, y0 + 10, 1, C.amarillo)
    end
end

local function dibujarPlaneta(cx, cy, r, col, n)
    color({col[1] * 0.35, col[2] * 0.35, col[3] * 0.35})
    love.graphics.circle("fill", cx, cy, r + 3)
    color(col)
    love.graphics.circle("fill", cx, cy, r)
    color({col[1] * 0.7, col[2] * 0.7, col[3] * 0.7})
    for k = -2, 2 do
        love.graphics.rectangle("fill", cx - r * math.sqrt(1 - (k / 3) ^ 2) + 2, cy + k * r / 3, 2 * r * math.sqrt(1 - (k / 3) ^ 2) - 4, 2)
    end
    color(C.blanco, 0.5)
    love.graphics.circle("fill", cx - r / 3, cy - r / 3, r / 4)
    if n % 2 == 1 then
        color(C.amarillo, 0.8)
        love.graphics.ellipse("line", cx, cy, r + 12, 5)
    end
end

local function dibujarTabJugar()
    local i = lob.tarjeta
    local abierta = tarjetaAbierta(i)
    local x, y, w, h = 28, 22, 144, 104
    local col = (i == 0) and C.morado or PLANETAS[i].col
    color({col[1] * 0.18, col[2] * 0.18, col[3] * 0.25})
    love.graphics.rectangle("fill", x, y, w, h)
    color(col); love.graphics.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1)
    -- estrellas de la tarjeta
    for k = 1, 18 do
        color(C.blanco, 0.3 + (k % 3) * 0.2)
        love.graphics.rectangle("fill", x + 4 + (k * 37) % (w - 8), y + 12 + (k * 53) % (h - 30), 1, 1)
    end
    if not abierta then
        textoCentro("CAPITULO " .. i, y + 5, 1, C.gris)
    elseif i == 0 then
        textoCentro("MODO INFINITO", y + 5, 1, C.blanco)
        -- agujero de gusano
        for k = 6, 1, -1 do
            color(ARCOIRIS[(k + math.floor(tiempo * 6)) % 6 + 1])
            love.graphics.circle("line", W / 2, y + 50, k * 5 + math.sin(tiempo * 3 + k) * 1.5)
        end
        local mt = math.floor(save.mejorTiempo)
        textoCentro(string.format("RECORD %d   MEJOR %d:%02d", save.recordInfinito, math.floor(mt / 60), mt % 60), y + 84, 1, C.gris)
        textoCentro("CADA 30 SEG MAS DIFICIL", y + 94, 1, C.amarillo)
    else
        textoCentro("CAPITULO " .. i, y + 5, 1, C.blanco)
        dibujarPlaneta(W / 2, y + 50, 24, col, i)
        textoCentro(PLANETAS[i].nombre, y + 84, 1, col)
        local mx = lob.dificil and (save.nivelMaxDif or 1) or save.nivelMax
        local estadoCap = lob.dificil and ((mx > i or (i == NIVELES_MAX and save.ganoDificil)) and "COMPLETADO" or "JEFE AL FINAL") or (save.nivelMax > i or (i == NIVELES_MAX and save.recordNiveles > 0 and save.nivelMax >= NIVELES_MAX)) and "COMPLETADO" or "JEFE AL FINAL"
        textoCentro(estadoCap, y + 94, 1, C.gris)
    end
    if not abierta then
        color(C.fondo, 0.8); love.graphics.rectangle("fill", x, y, w, h)
        color(C.gris)
        love.graphics.rectangle("fill", W / 2 - 7, y + 46, 14, 11)
        love.graphics.rectangle("line", W / 2 - 4.5, y + 39.5, 9, 8)
        textoCentro("BLOQUEADO", y + 64, 1, C.gris)
        textoCentro("COMPLETA EL CAPITULO " .. (i - 1), y + 74, 1, C.gris)
    end
    -- flechas
    local parp = math.floor(tiempo * 3) % 2 == 0
    if i > (lob.dificil and 1 or 0) then texto("<", 14, y + 46, 2, parp and C.amarillo or C.gris) end
    if i < tarjetaMax() then texto(">", 180, y + 46, 2, parp and C.amarillo or C.gris) end
    -- puntitos
    -- for k = 0, 10 do
    for k = 0, NIVELES_MAX do
        color((k == i) and C.amarillo or (tarjetaAbierta(k) and C.gris or C.oscuro))
        love.graphics.rectangle("fill", 100 - (NIVELES_MAX + 1) * 4 + k * 8, y + h + 4, (k == i) and 5 or 3, 3)
    end
    -- MaximotOS: aviso del MODO DIFICIL
    if lob.dificil then
        color(C.rojo); love.graphics.rectangle("line", x - 1.5, y - 1.5, w + 3, h + 3)
        textoCentro("MODO DIFICIL", y + 14, 1, (math.floor(tiempo * 4) % 2 == 0) and C.rojo or C.naranja)
    elseif save.dificilAbierto then
        textoCentro("Y: MODO DIFICIL", y + 14, 1, C.gris)
    end
    -- boton jugar
    local activo = lob.foco == "contenido" and abierta
    boton3D(55, 136, 90, 20, abierta and C.verde or C.oscuro, abierta and "JUGAR" or "BLOQUEADO", abierta and 2 or 1, activo)
end

-- s: texto a escribir (por defecto el nombre de la rareza)
local function textoRareza(r, x, y, t, s)
    local R = RAREZA[r]
    s = s or R.n
    if R.arco or R.divino then
        -- S UNICO brilla con arcoiris; DIVINO SS con un destello de oro que recorre las letras
        local cx = x
        for k = 1, #s do
            local ch = s:sub(k, k)
            local col
            if R.divino then col = DORADO[(k + math.floor(tiempo * 10)) % #DORADO + 1]
            else col = ARCOIRIS[(k + math.floor(tiempo * 8)) % 6 + 1] end
            texto(ch, cx, y, t, col)
            cx = cx + textoAncho(ch, t) + ((RES >= 3 and FUENTE7) and K.punto(t) or t)
        end
    else
        texto(s, x, y, t, R.col)
    end
end

-- brillo de fondo de una ranura segun la rareza (solo las de S UNICO para arriba)
local function brilloRareza(r, x, y, w, h)
    if not r or r < R_UNICO then return end
    local R = RAREZA[r]
    if R.divino then color(DORADO[math.floor(tiempo * 8) % #DORADO + 1], 0.22 + 0.1 * math.sin(tiempo * 6))
    elseif R.arco then color(ARCOIRIS[math.floor(tiempo * 6) % 6 + 1], 0.25)
    else color(R.col, 0.15 + 0.08 * math.sin(tiempo * 4)) end
    love.graphics.rectangle("fill", x, y, w, h)
end

local function dibujarTabEquipo()
    local eq = save.equipo
    -- nave grande
    color(C.azul, 0.15 + 0.05 * math.sin(tiempo * 2))
    love.graphics.circle("fill", W / 2, 55, 28)
    love.graphics.setColor(1, 1, 1)
    local im = SPR[eq.nave] or SPR.maximot
    love.graphics.draw(im, W / 2, 55 + math.sin(tiempo * 2) * 2, 0, 5, 5, im:getWidth() / 2, im:getHeight() / 2)
    if lob.equipoSel == 1 and lob.foco == "contenido" then
        color(C.amarillo); love.graphics.rectangle("line", 68.5, 24.5, 63, 62)
    end
    -- ranuras
    local pos = {canon = {4, 22}, armadura = {4, 58}, municion = {160, 22}, perk = {160, 58}}
    for k, cat in ipairs(CATEGORIAS) do
        local p = pos[cat]
        if p then
            local sel = lob.equipoSel == k and lob.foco == "contenido"
            local r = rarezaDe(cat, eq[cat]) or (CATALOGO[cat][eq[cat]].divino and R_MAX or nil)
            local borde = sel and C.amarillo or (r and RAREZA[r].col or C.oscuro)
            color(C.panel); love.graphics.rectangle("fill", p[1], p[2], 36, 32)
            brilloRareza(r, p[1], p[2], 36, 32)
            color(borde); love.graphics.rectangle("line", p[1] + 0.5, p[2] + 0.5, 35, 31)
            local lbl = NOMBRE_CAT[cat]
            texto(lbl, p[1] + 18 - math.floor(textoAncho(lbl, 1) / 2), p[2] + 3, 1, C.gris)
            local item = CATALOGO[cat][eq[cat]]
            local colItem = r and RAREZA[r].col or ((cat == "municion") and item.col or C.morado)
            if not dibujarIcono(cat, eq[cat], p[1] + 18, p[2] + 16, 2) then
                local ini = item.nombre:sub(1, 1)
                texto(ini, p[1] + 18 - math.floor(textoAncho(ini, 2) / 2), p[2] + 11, 2, colItem)
            end
            if r then
                local w = textoAncho(RAREZA[r].n, 1)
                textoRareza(r, p[1] + 18 - math.floor(w / 2), p[2] + 24, 1)
            end
            -- nivel de prestigio a la izquierda del icono
            local pr = prestigioDe(cat, eq[cat])
            if pr > 0 then
                texto("P", p[1] + 3, p[2] + 11, 1, C.amarillo)
                texto(pr, p[1] + 2, p[2] + 17, 1, C.amarillo)
            end
        end
    end
    -- estadisticas reales
    local nave = NAVES[eq.nave]
    local tl = save.talentos
    local rArma, rArm = rarezaDe("canon", eq.canon), rarezaDe("armadura", eq.armadura)
    local vidas = nave.vidas + (tl.salud or 0) + ((eq.armadura == "chaleco") and ({1, 1, 2, 2, 3, 3, 4, 5})[rArm] or 0)
        + math.floor(prestigioDe("armadura", eq.armadura) / 3)
    local dano = nave.dano * RAREZA[rArma].mult * (1 + 0.15 * (tl.ataque or 0)) * (1 + 0.12 * prestigioDe("canon", eq.canon))
    local vel = math.floor(nave.vel * (1 + 0.06 * (tl.motor or 0)))
    textoCentro(string.format("VIDAS %d   DANO %.1f   VEL %d", vidas, dano, vel), 93, 1, C.blanco)
    -- panel de lo seleccionado
    local cat = CATEGORIAS[lob.equipoSel]
    local item = CATALOGO[cat][eq[cat]]
    local r = rarezaDe(cat, eq[cat])
    local tiene, total = 0, #ORDEN[cat]
    for _, id in ipairs(ORDEN[cat]) do if save.tiene[cat][id] then tiene = tiene + 1 end end
    panel(4, 103, 192, 54, r and RAREZA[r].col or C.amarillo)
    texto(NOMBRE_CAT[cat] .. "  " .. tiene .. "/" .. total, 9, 107, 1, C.gris)
    if r then textoRareza(r, 191 - textoAncho(RAREZA[r].n, 1), 107, 1) end
    local nom = "< " .. nombreEvo(cat, eq[cat]) .. " >"
    textoCentro(nom, 117, 1, r and RAREZA[r].col or C.amarillo)
    dibujarIcono(cat, eq[cat], math.floor((W - textoAncho(nom, 1)) / 2) - 8, 119, 1)
    texto(item.desc, 9, 128, 1, C.blanco)
    if r then
        local poder = r >= R_UNICO
        texto("S UNICO:", 9, 138, 1, poder and C.rosa or C.gris)
        texto(item.unico, 46, 138, 1, poder and C.rosa or C.gris)
        if r < R_MAX then
            local f = math.min(tonumber(save.fragmentos[cat][eq[cat]]) or 0, REPETIDOS[r])
            local n = REPETIDOS[r]
            texto("REPETIDOS " .. f .. "/" .. n .. " PARA SUBIR", 9, 148, 1, C.gris)
            local x0 = 192 - n * 8
            for k = 1, n do
                color((k <= f) and RAREZA[r + 1].col or C.oscuro)
                love.graphics.rectangle("fill", x0 + (k - 1) * 8, 148, 6, 5)
            end
        else
            -- DIVINO SS: ahora sube de PRESTIGIO con repetidos
            local pr = prestigioDe(cat, eq[cat])
            if pr >= K.PRESTIGIO_MAX then
                textoRareza(R_MAX, 9, 148, 1, "PRESTIGIO 10/10: OMEGA")
            else
                local nec = 3 + pr
                local f = math.min(tonumber(save.fragPrestigio[cat] and save.fragPrestigio[cat][eq[cat]]) or 0, nec)
                textoRareza(R_MAX, 9, 148, 1, "PRESTIGIO " .. pr .. "/10")
                local x0 = 192 - nec * 6
                for k = 1, nec do
                    color((k <= f) and C.amarillo or C.oscuro)
                    love.graphics.rectangle("fill", x0 + (k - 1) * 6, 148, 4, 5)
                end
            end
        end
    else
        -- if item.divino then textoRareza(R_MAX, 9, 138, 1, "PERK DIVINO SS") else
        if item.divino then textoRareza(R_MAX, 9, 138, 1, NOMBRE_CAT[cat] .. " DIVINO SS") else texto("SIN RAREZA", 9, 138, 1, C.gris) end
        if cat == "perk" and eq.perk ~= "ninguno" then
            texto("PRESTIGIO " .. prestigioDe("perk", eq.perk) .. "/5  SUBE CON REPETIDOS", 9, 148, 1, C.amarillo)
        end
    end
end

local function textoProb(tc, y)
    local partes = {}
    -- con muchas rarezas se usan los nombres cortos (SU, MIT, CEL, SS) para que quepan
    local cuantas = 0
    for i = 1, R_MAX do if (tc.prob[i] or 0) > 0 then cuantas = cuantas + 1 end end
    for i = 1, R_MAX do
        local pr = tc.prob[i] or 0
        if pr > 0 then
            local nombre = (cuantas > 2 and RAREZA[i].corto) or RAREZA[i].n
            partes[#partes + 1] = {nombre, " " .. pr .. "%", i}
        end
    end
    local sep = (#partes > 4) and 6 or 8
    local ancho = 0
    for k, p in ipairs(partes) do ancho = ancho + textoAncho(p[1] .. p[2], 1) + ((k > 1) and sep or 0) end
    local x = math.floor((W - ancho) / 2)
    for _, p in ipairs(partes) do
        textoRareza(p[3], x, y, 1, p[1])
        texto(p[2], x + textoAncho(p[1], 1), y, 1, RAREZA[p[3]].col)
        x = x + textoAncho(p[1] .. p[2], 1) + sep
    end
end

local function dibujarTabCofres()
    -- 5 cofres: 3 arriba y 2 abajo (centrados)
    for k, tc in ipairs(TIPOS_COFRE) do
        local x = (k <= 3) and (5 + (k - 1) * 64) or (37 + (k - 4) * 64)
        local y = 21 + ((k <= 3) and 0 or 63)
        local cxp = x + 30
        local sel = lob.cofreSel == k and lob.foco == "contenido"
        local puede = puedeAbrir(tc)
        panel(x, y, 61, 59, sel and C.amarillo or C.oscuro)
        texto(tc.nombre, cxp - math.floor(textoAncho(tc.nombre, 1) / 2), y + 4, 1, tc.col)
        -- brillo detras
        color(tc.col, 0.18 + ((k >= 4) and 0.1 * math.sin(tiempo * 4) or 0))
        love.graphics.circle("fill", cxp, y + 28, 14)
        local brinco = (sel and puede) and math.abs(math.sin(tiempo * 4)) * 3 or 0
        dibujarCofreTipo(tc, cxp, y + 28 - brinco, 3)
        local x = x - 16
        -- costo
        local costoTxt, cx
        if tc.llaves > 0 then
            costoTxt = tostring(tc.llaves)
            cx = x + 46 - math.floor((10 + textoAncho(costoTxt, 1)) / 2)
            love.graphics.setColor(1, 1, 1); love.graphics.draw(SPR.llave, cx, y + 46)
        else
            costoTxt = tostring(tc.oro)
            cx = x + 46 - math.floor((10 + textoAncho(costoTxt, 1)) / 2)
            moneda(cx + 3, y + 48)
        end
        texto(costoTxt, cx + 10, y + 46, 1, puede and C.amarillo or C.rojo)
    end
    local tcSel = TIPOS_COFRE[lob.cofreSel]
    -- local conPerk = tcSel.perkDivino and not save.tiene.perk.criogeno
    local conPerk = tcSel.perkDivino and #divinosQueFaltan() > 0
    textoProb(tcSel, conPerk and 146 or 150)
    if conPerk then
        -- local s = "+ PERK DIVINO " .. tcSel.perkDivino .. "%"
        local s = "+ DIVINO SS " .. tcSel.perkDivino .. "%"
        textoRareza(R_MAX, math.floor((W - textoAncho(s, 1)) / 2), 153, 1, s)
    end
end

local function dibujarCofreAbierto()
    color(C.fondo, 0.93); love.graphics.rectangle("fill", 0, 0, W, H)
    local tc = cofre.tc or TIPOS_COFRE[1]
    local p = cofre.premio
    local r = p and p.rareza
    local sacudir = 0
    if cofre.t < 1.2 then
        sacudir = math.sin(cofre.t * 60) * 2 * (1.2 - cofre.t)
        textoCentro("COFRE " .. tc.nombre, 30, 2, tc.col)
    end
    -- rayos de la rareza
    if cofre.t >= 1.2 and r then
        local col = RAREZA[r].col
        for k = 0, 11 do
            local a = k * math.pi / 6 + tiempo * ((r >= R_UNICO) and (0.5 + r * 0.25) or 0.5)
            if RAREZA[r].divino then color(DORADO[(k + math.floor(tiempo * 6)) % #DORADO + 1], 0.45)
            else color(RAREZA[r].arco and ARCOIRIS[k % 6 + 1] or col, 0.35) end
            love.graphics.polygon("fill", W / 2, 70, W / 2 + math.cos(a) * 80, 70 + math.sin(a) * 80,
                W / 2 + math.cos(a + 0.18) * 80, 70 + math.sin(a + 0.18) * 80)
        end
    end
    -- varios cofres a la vez: la lista de todo lo que salio
    if cofre.varios and cofre.t >= 1.2 then
        color(C.fondo, 0.8); love.graphics.rectangle("fill", 0, 0, W, H)
        textoCentro(#cofre.varios .. " COFRES " .. tc.nombre, 6, 2, tc.col)
        local TIPO = {nuevo = "NUEVO!", mejora = "SUBIO!", fragmento = "REPETIDO", fragPrestigio = "REPETIDO",
            prestigio = "PRESTIGIO!", prestigioPerk = "PRESTIGIO!", maximo = "+ORO", fusion = "FUSION!"}
        for i, p in ipairs(cofre.varios) do
            local y = 26 + (i - 1) * 15
            local r = p.rareza
            panel(8, y, 184, 13, r and RAREZA[r].col or C.oscuro)
            if p.cat == "nave" then dibujarSprite(SPR[p.id], 17, y + 6)
            else dibujarIcono(p.cat, p.id, 17, y + 6, 1) end
            texto(nombreEvo(p.cat, p.id), 27, y + 4, 1, r and RAREZA[r].col or C.blanco)
            if r then textoRareza(r, 100, y + 4, 1, RAREZA[r].corto or RAREZA[r].n) end
            local s = TIPO[p.tipo] or ""
            if p.listo then s = "FUSIONAR!" end
            local col = (p.tipo == "nuevo" or p.listo) and C.verde or ((p.tipo == "fragmento" or p.tipo == "fragPrestigio") and C.gris or C.amarillo)
            texto(s, 188 - textoAncho(s, 1), y + 4, 1, col)
        end
        botones({{"A", "LISTO"}}, 186)
        return
    end
    dibujarCofreTipo(tc, W / 2 + sacudir, 72, 4)
    if cofre.t < 1.2 then return end
    if not p then
        panel(20, 120, 160, 40, C.verde)
        textoCentro("YA TIENES TODO!", 128, 1, C.verde)
        botones({{"A", "LISTO"}}, 186)
        return
    end
    local item = CATALOGO[p.cat][p.id]
    if p.cat == "nave" then dibujarSprite(SPR[p.id], W / 2, 52)
    else dibujarIcono(p.cat, p.id, W / 2, 38 + math.floor(math.sin(tiempo * 3) * 2), 3) end   -- flota arriba del cofre
    local colPanel = r and RAREZA[r].col or C.amarillo
    panel(12, 112, 176, 62, colPanel)
    local titulo
    if p.tipo == "nuevo" then
        titulo = ((p.cat == "nave" or p.cat == "municion" or p.cat == "armadura") and "NUEVA " or "NUEVO ") .. NOMBRE_CAT[p.cat] .. "!"
    elseif p.tipo == "mejora" then titulo = "SUBIO DE RAREZA!"
    elseif p.tipo == "fusion" then titulo = "FUSION! " .. (p.necesita or 3) .. " REPETIDOS"
    elseif p.tipo == "fragmento" then titulo = "REPETIDO +1 FRAGMENTO"
    elseif p.tipo == "prestigio" then titulo = "PRESTIGIO " .. p.prestigio .. "! EVOLUCIONA"
    elseif p.tipo == "fragPrestigio" then titulo = "REPETIDO +1 PRESTIGIO"
    elseif p.tipo == "prestigioPerk" then titulo = "PERK REPETIDO! PRESTIGIO " .. p.prestigio
    else titulo = "YA ES DIVINO SS! +" .. (p.oro or 0) .. " ORO" end
    textoCentro(titulo, 116, 1, C.amarillo)
    textoCentro(nombreEvo(p.cat, p.id), 126, 2, r and RAREZA[r].col or C.blanco)
    if r then
        local s = "RAREZA "
        local w = textoAncho(s, 1) + textoAncho(RAREZA[r].n, 1)
        local x = math.floor((W - w) / 2)
        texto(s, x, 141, 1, C.gris)
        textoRareza(r, x + textoAncho(s, 1), 141, 1)
        if p.tipo == "fragmento" then
            -- textoCentro("FRAGMENTOS " .. p.frag .. "/" .. (p.necesita or 3), 151, 1, C.gris)
            if p.listo then
                textoCentro("REPETIDOS " .. p.frag .. "/" .. (p.necesita or 3) .. " - VE A FUSIONAR!", 151, 1, C.verde)
            else
                textoCentro("REPETIDOS " .. p.frag .. "/" .. (p.necesita or 3), 151, 1, C.gris)
            end
        elseif p.tipo == "fragPrestigio" then
            textoCentro("PRESTIGIO " .. prestigioDe(p.cat, p.id) .. "/10  REPETIDOS " .. p.frag .. "/" .. p.necesita, 151, 1, C.amarillo)
        elseif p.tipo == "prestigio" then
            textoCentro("+12% DANO, +1 BALA CADA 3 NIVELES", 151, 1, C.amarillo)
        elseif p.tipo == "prestigioPerk" then
            textoCentro("PRESTIGIO " .. p.prestigio .. "/5: PERK MAS FUERTE", 151, 1, C.amarillo)
        elseif r >= R_UNICO then
            -- textoCentro("PODER: " .. item.unico, 151, 1, C.rosa)
            textoCentro("PODER: " .. (item.unico or item.desc), 151, 1, C.rosa)   -- naves y municiones divinas no tienen "unico"
        else
            textoCentro(item.desc, 151, 1, C.gris)
        end
        if math.floor(tiempo * 4) % 2 == 0 then
            if RAREZA[r].divino then
                local s = "DIVINO SS!"
                textoRareza(r, math.floor((W - textoAncho(s, 3)) / 2), 20, 3, s)
            elseif r > R_UNICO then
                textoCentro(RAREZA[r].n .. "!", 20, 3, RAREZA[r].col)
            elseif r == R_UNICO then
                textoArcoiris("S UNICO!", 20, 3, true)
            end
        end
    else
        textoCentro(item.desc, 144, 1, C.gris)
        if p.tipo == "prestigioPerk" then textoCentro("PRESTIGIO " .. p.prestigio .. "/5: PERK MAS FUERTE", 153, 1, C.amarillo) end
    end
    textoCentro("EQUIPALO EN LA PESTANA EQUIPO", 162, 1, C.gris)
    botones({{"A", "LISTO"}}, 186)
end

local function dibujarTabTalentos()
    textoCentro("MEJORAS PERMANENTES CON ORO", 21, 1, C.gris)
    for k, t in ipairs(TALENTOS) do
        local cx = (k % 2 == 1) and 6 or 102
        local cy = 30 + math.floor((k - 1) / 2) * 43
        local sel = lob.talentoSel == k and lob.foco == "contenido"
        local nv = save.talentos[t.id] or 0
        panel(cx, cy, 92, 40, sel and C.amarillo or C.oscuro)
        texto(t.nombre, cx + 5, cy + 4, 1, t.col)
        -- pips de nivel
        for p = 1, t.max do
            color((p <= nv) and t.col or C.oscuro)
            love.graphics.rectangle("fill", cx + 5 + (p - 1) * 7, cy + 12, 5, 3)
        end
        texto(t.desc, cx + 5, cy + 19, 1, C.blanco)
        if nv >= t.max then
            texto("MAXIMO", cx + 5, cy + 30, 1, C.verde)
        else
            local costo = costoTalento(t)
            moneda(cx + 8, cy + 32)
            texto(costo, cx + 14, cy + 30, 1, (save.oro >= costo) and C.amarillo or C.rojo)
        end
    end
end

local function dibujarTabAjustes()
    textoArcoiris("MAXIMOTOS", 26, 2, true)
    local ops = {"SONIDO: " .. (save.sonido and "SI" or "NO"), "MUSICA: " .. (save.musica and "SI" or "NO"), "COMO JUGAR", "SALIR DEL JUEGO"}
    for k, op in ipairs(ops) do
        local sel = lob.ajusteSel == k and lob.foco == "contenido"
        panel(40, 46 + (k - 1) * 20, 120, 16, sel and C.amarillo or C.oscuro)
        textoCentro(op, 51 + (k - 1) * 20, 1, sel and C.amarillo or C.blanco)
    end
    -- textoCentro("GALAXIA MAXIMOT", 132, 1, C.gris)
    textoCentro("GALAXIA INFINITA", 132, 1, C.gris)   -- MaximotOS: nombre nuevo (Maximo lo pidio)
    textoCentro("HECHO PARA MAXIMOTOS", 142, 1, C.gris)
end

local function dibujarAyuda()
    color(C.fondo, 0.95); love.graphics.rectangle("fill", 0, 0, W, H)
    textoCentro("COMO JUGAR", 10, 2, C.amarillo)
    local lineas = usaTeclado and {
        {"WASD / FLECHAS", "MOVER"}, {"ESPACIO / J", "DISPARAR / ACEPTAR"}, {"SHIFT / K", "BOMBA"},
        {"ESC / BORRAR", "ATRAS / PAUSA"}, {"ENTER", "JUGAR / PAUSA"}, {"Q   E", "CAMBIAR PESTANA"}, {"F11", "PANTALLA COMPLETA"},
    } or {
        {"CRUCETA O STICK", "MOVER"}, {"A", "DISPARAR / ACEPTAR"}, {"B", "BOMBA / ATRAS"},
        {"START", "PAUSA"}, {"L1 R1", "CAMBIAR PESTANA"}, {"SELECT+START", "SALIR"},
    }
    for k, l in ipairs(lineas) do
        texto(l[1], 12, 30 + (k - 1) * 10, 1, C.amarillo)
        texto(l[2], 90, 30 + (k - 1) * 10, 1, C.blanco)
    end
    local tips = {
        "SUBE DE NIVEL Y ELIGE MEJORAS",
        "LOS JEFES DAN LLAVES PARA COFRES",
        "EL ORO COMPRA TALENTOS PARA SIEMPRE",
        "EQUIPA LO NUEVO EN EQUIPO",
    }
    for k, t in ipairs(tips) do textoCentro(t, 104 + (k - 1) * 11, 1, C.gris) end
    botones({{"A", "VOLVER"}}, 184)
end

-- que hace cada boton en cada pestana del menu
local AYUDA_TAB = {
    -- JUGAR = {{"+", "CAPITULO"}, {"A", "JUGAR"}, {"L1/R1", "MENU"}},
    JUGAR = {{"+", "CAPITULO"}, {"A", "JUGAR"}, {"Y", "DIFICIL"}},
    -- EQUIPO = {{"+", "ELEGIR"}, {"A", "CAMBIAR"}, {"START", "JUGAR"}},
    EQUIPO = {{"+", "ELEGIR"}, {"A", "CAMBIAR"}, {"Y", "FUSIONAR"}},
    -- COFRES = {{"+", "ELEGIR"}, {"A", "ABRIR"}, {"START", "JUGAR"}},
    COFRES = {{"+", "ELEGIR"}, {"A", "ABRIR"}, {"Y", "ABRIR TODOS"}},
    TALENTOS = {{"+", "ELEGIR"}, {"A", "COMPRAR"}, {"START", "JUGAR"}},
    -- AJUSTES = {{"+", "ELEGIR"}, {"A", "CAMBIAR"}, {"START", "JUGAR"}},
    AJUSTES = {{"+", "ELEGIR"}, {"A", "CAMBIAR"}, {"Y", "LOGROS"}},
}

-- pantalla FUSIONAR: tus armas y armaduras, sus repetidos y lo que cuesta subirlas
-- MaximotOS: pantalla de LOGROS (en AJUSTES con el boton Y)
local function dibujarLogros()
    color(C.fondo, 0.96); love.graphics.rectangle("fill", 0, 0, W, H)
    local hechos = 0
    for _, L in ipairs(LOGROS) do if save.logros[L.id] then hechos = hechos + 1 end end
    textoArcoiris("LOGROS", 4, 2, true)
    textoCentro(hechos .. " DE " .. #LOGROS .. "   MEJOR COMBO " .. save.cuenta.mejorCombo, 20, 1, C.gris)
    for i, L in ipairs(LOGROS) do
        local y = 30 + (i - 1) * 13
        local ok = save.logros[L.id]
        panel(8, y, 184, 12, ok and C.verde or C.oscuro)
        texto(ok and "OK" or "--", 12, y + 3, 1, ok and C.verde or C.gris)
        texto(L.nombre, 28, y + 3, 1, ok and C.blanco or C.gris)
        local s = L.llaves and ("+" .. L.llaves .. " LLAVES") or ("+" .. L.premio .. " ORO")
        texto(s, 188 - textoAncho(s, 1), y + 3, 1, ok and C.amarillo or C.oscuro)
    end
    botones({{"B", "VOLVER"}}, 182)
end

local function dibujarFusion()
    color(C.fondo, 0.94)
    love.graphics.rectangle("fill", 0, 0, W, H)
    textoArcoiris("FUSIONAR", 5, 2, true)
    moneda(78, 24); texto(save.oro .. " ORO", 86, 22, 1, C.amarillo)
    local l = listaFusion()
    for i, it in ipairs(l) do
        local y = 33 + (i - 1) * 14
        local sel = i == lob.fusionSel
        local r, f, n, costo = infoFusion(it)
        panel(6, y, 188, 12, sel and C.amarillo or C.oscuro)
        dibujarIcono(it.cat, it.id, 14, y + 6, 1)
        texto(CATALOGO[it.cat][it.id].nombre, 22, y + 3, 1, sel and C.amarillo or C.blanco)
        textoRareza(r, 86, y + 3, 1, RAREZA[r].corto or RAREZA[r].n)
        local s, col
        if r >= R_MAX then s, col = "MAXIMO", C.gris
        elseif f >= n then s, col = "LISTO! " .. f .. "/" .. n, C.verde
        else s, col = f .. "/" .. n .. "  " .. costo .. " ORO", (save.oro >= costo) and C.amarillo or C.rojo end
        texto(s, 189 - textoAncho(s, 1), y + 3, 1, col)
    end
    local it = l[lob.fusionSel]
    if it then
        local r = rarezaDe(it.cat, it.id)
        if r < R_MAX then
            local s1, s2 = RAREZA[r].n .. "  >  ", RAREZA[r + 1].n
            local x = math.floor((W - textoAncho(s1 .. s2, 1)) / 2)
            textoRareza(r, x, 166, 1, s1)
            textoRareza(r + 1, x + textoAncho(s1, 1), 166, 1, s2)
        end
    end
    local fa = lob.fusionAnim
    if not fa then botones({{"+", "ELEGIR"}, {"A", "FUSIONAR"}, {"B", "VOLVER"}}, 180) end
    -- la fusion recien hecha
    if fa then
        color(C.fondo, 0.7); love.graphics.rectangle("fill", 0, 0, W, H)
        for k = 0, 11 do
            local a = k * math.pi / 6 + tiempo * 1.5
            if RAREZA[fa.r].divino then color(DORADO[(k + math.floor(tiempo * 6)) % #DORADO + 1], 0.45)
            else color(RAREZA[fa.r].col, 0.35) end
            love.graphics.polygon("fill", W / 2, 90, W / 2 + math.cos(a) * 90, 90 + math.sin(a) * 90,
                W / 2 + math.cos(a + 0.18) * 90, 90 + math.sin(a + 0.18) * 90)
        end
        dibujarIcono(fa.cat, fa.id, W / 2, 80 + math.floor(math.sin(tiempo * 3) * 2), 4)
        panel(25, 112, 150, 40, RAREZA[fa.r].col)
        textoArcoiris("FUSION!", 117, 2, true)
        local s = CATALOGO[fa.cat][fa.id].nombre .. " AHORA ES "
        local w = textoAncho(s, 1) + textoAncho(RAREZA[fa.r].n, 1)
        texto(s, math.floor((W - w) / 2), 138, 1, C.blanco)
        textoRareza(fa.r, math.floor((W - w) / 2) + textoAncho(s, 1), 138, 1)
        botones({{"A", "LISTO"}}, 180)
    end
end

local function dibujarLobby()
    local tab = TABS[lob.tab]
    if tab == "JUGAR" then dibujarTabJugar()
    elseif tab == "EQUIPO" then dibujarTabEquipo()
    elseif tab == "TALENTOS" then dibujarTabTalentos()
    elseif tab == "COFRES" then dibujarTabCofres()
    elseif tab == "AJUSTES" then dibujarTabAjustes() end
    dibujarBarraSuperior()
    if lob.foco == "barra" then
        botones({{"+", "PESTANA"}, {"A", "ENTRAR"}, {"START", "JUGAR"}}, 160)
    else
        botones(AYUDA_TAB[tab], 160)
    end
    dibujarBarraInferior()
    if cofre then dibujarCofreAbierto() end
    if lob.ayuda then dibujarAyuda() end
    if lob.fusion then dibujarFusion() end
    if lob.logros then dibujarLogros() end
end

local function dibujarMejora()
    color(C.fondo, 0.75)
    love.graphics.rectangle("fill", 0, 0, W, H)
    textoArcoiris("SUBISTE DE NIVEL!", 22, 2, true)
    textoCentro("NIVEL " .. j.nivel .. "  ELIGE UNA MEJORA", 42, 1, C.blanco)
    for i, mj in ipairs(mejoraOpciones) do
        local y = 56 + (i - 1) * 38
        local sel = i == mejoraSel
        panel(15, y, 170, 32, sel and mj.col or C.oscuro)
        local actual = j.m[mj.id]
        local nombre = mj.nombre
        if actual and mj.max < 99 then nombre = nombre .. "  " .. actual .. "/" .. mj.max end
        texto(nombre, 22, y + 7, 1, sel and mj.col or C.blanco)
        texto(mj.desc, 22, y + 19, 1, C.gris)
        if mj.evo then
            textoRareza(R_MAX, 183 - textoAncho("EVOLUCION", 1), y + 7, 1, "EVOLUCION")
        elseif mj.pres then
            texto("PRESTIGIO", 183 - textoAncho("PRESTIGIO", 1), y + 7, 1, C.amarillo)
        end
        if mj.rara then
            local et = (mj.rara < 0.1) and "MUY RARA" or "RARA"
            texto(et, 183 - textoAncho(et, 1), y + 7, 1, (mj.rara < 0.1) and ARCOIRIS[math.floor(tiempo * 8) % 6 + 1] or C.verde)
        end
        if sel then texto(">", 17, y + 7, 1, mj.col) end
    end
    if mejoraEspera <= 0 then botones({{"+", "MOVER"}, {"A", "ELEGIR"}}, 176) end
end

-- ------------------------------------------------------------------ final del juego con creditos
local HISTORIA = {
    {"EL REY ALIEN CAYO!", C.amarillo, 2},
    {""},
    -- {"LOS 10 PLANETAS VUELVEN A SER LIBRES", C.blanco},
    {"LOS " .. NIVELES_MAX .. " PLANETAS VUELVEN A SER LIBRES", C.blanco},
    {"Y LAS ESTRELLAS BRILLAN OTRA VEZ.", C.blanco},
    {""},
    -- {"LA GALAXIA MAXIMOT TE DA LAS GRACIAS,", C.cian},
    {"LA GALAXIA INFINITA TE DA LAS GRACIAS,", C.cian},
    {"PILOTO.", C.cian},
    {""}, {""},
    -- {"GALAXIA MAXIMOT", "arcoiris", 2},
    {"GALAXIA INFINITA", "arcoiris", 2},
    {""},
    {"HECHO PARA MAXIMOTOS", C.gris},
    {""},
    {"DISENO DEL JUEGO", C.amarillo},
    {"TUS IDEAS + CLAUDE", C.blanco},
    {""},
    {"NAVES", C.amarillo},
    {"MAXIMOT  HALCON  TORTUGA  FENIX", C.blanco},
    {"TITAN  RAYO  ESCARABAJO  COMETA", C.blanco},
    {"FANTASMA  DRAGON  ESTRELLA  PULSAR", C.blanco},
    {""},
    {"JEFES", C.amarillo},
    {"CANGREJOS, MEDUSAS Y CALAVERAS", C.blanco},
    {"Y EL REY ALIEN", C.rosa},
    {""},
    {"MOTOR", C.amarillo},
    {"LOVE 11.5 Y PORTMASTER", C.blanco},
    {""}, {""},
    {"GRACIAS POR JUGAR!", "arcoiris", 2},
}
local ALTO_LINEA = 11

local function dibujarFinal()
    local t = run.finalT
    local y0 = H - t * 14
    local y = y0
    for _, l in ipairs(HISTORIA) do
        local esc = l[3] or 1
        if y > -20 and y < H + 10 and l[1] ~= "" then
            if l[2] == "arcoiris" then textoArcoiris(l[1], y, esc, true)
            else textoCentro(l[1], y, esc, l[2]) end
        end
        y = y + ALTO_LINEA * esc
    end
    -- al terminar los creditos: la nave secreta
    if y < H / 2 then
        local cy = math.max(80, y + 40)
        for k = 1, 3 do
            color(ARCOIRIS[(math.floor(tiempo * 8) + k) % 6 + 1], 0.5)
            love.graphics.circle("line", W / 2, cy, 24 + k * 5 + math.sin(tiempo * 4) * 2)
        end
        love.graphics.setColor(1, 1, 1)
        love.graphics.draw(SPR.corona, W / 2, cy + math.sin(tiempo * 2) * 2, 0, 4, 4, SPR.corona:getWidth() / 2, SPR.corona:getHeight() / 2)
        if run.primeraVez then
            textoCentro("NAVE SECRETA DESBLOQUEADA!", cy + 42, 1, C.amarillo)
            textoCentro("CORONA  +3 LLAVES", cy + 52, 1, C.blanco)
        else
            textoCentro("CORONA, LA NAVE DEL CAMPEON", cy + 42, 1, C.amarillo)
        end
    end
    if t > 2 then
        color(C.fondo); love.graphics.rectangle("fill", 0, 184, W, 16)
        if math.floor(tiempo * 2) % 2 == 0 then textoCentro("A CONTINUAR", 189, 1, C.gris) end
    end
end

function love.draw()
    love.graphics.setCanvas(canvas)
    love.graphics.clear(C.fondo[1], C.fondo[2], C.fondo[3], 1)
    love.graphics.push("all")
    love.graphics.scale(RES, RES)
    love.graphics.setLineStyle("rough")

    love.graphics.push()
    if temblor > 0 then love.graphics.translate(rnd(-2, 2), rnd(-2, 2)) end
    dibujarEstrellas()
    if run and (estado == "jugando" or estado == "pausa" or estado == "mejora" or estado == "gameover" or estado == "victoria") then
        dibujarPartida()
    end
    love.graphics.pop()

    if estado == "lobby" then dibujarLobby()
    elseif estado == "final" then dibujarFinal()
    elseif estado == "mejora" then dibujarMejora()
    elseif estado == "pausa" then
        color(C.fondo, 0.7); love.graphics.rectangle("fill", 0, 0, W, H)
        textoCentro("PAUSA", 60, 3, C.amarillo)
        local ops = {"SEGUIR", "SALIR AL MENU"}
        for i, op in ipairs(ops) do
            local sel = i == pausaSel
            panel(55, 90 + (i - 1) * 20, 90, 16, sel and C.amarillo or C.oscuro)
            textoCentro(op, 95 + (i - 1) * 20, 1, sel and C.amarillo or C.blanco)
        end
        botones({{"A", "OK"}, {"START", "SEGUIR"}}, 176)
    elseif estado == "gameover" or estado == "victoria" then
        color(C.fondo, 0.7); love.graphics.rectangle("fill", 0, 0, W, H)
        if estado == "victoria" then
            textoArcoiris("GANASTE!", 30, 3, true)
            textoCentro("COMPLETASTE LOS " .. NIVELES_MAX .. " CAPITULOS", 54, 1, C.blanco)
        else
            textoCentro("FIN DEL JUEGO", 34, 2, C.rojo)
        end
        textoCentro("PUNTOS " .. run.puntos, 68, 1, C.blanco)
        if run.modo == "infinito" then
            local t = math.floor(run.t)
            textoCentro(string.format("AGUANTASTE %d:%02d", math.floor(t / 60), t % 60), 78, 1, C.gris)
        else
            textoCentro("LLEGASTE AL CAPITULO " .. run.nivel, 78, 1, C.gris)
        end
        textoCentro("NIVEL DE NAVE " .. j.nivel .. "   JEFES " .. run.jefes, 88, 1, C.gris)
        if run.nuevoRecord and math.floor(tiempo * 3) % 2 == 0 then textoCentro("NUEVO RECORD!", 100, 2, C.amarillo) end
        -- recompensas
        -- panel(40, 116, 120, 44, C.amarillo)
        panel(30, 116, 140, ((run.subioCuenta or 0) > 0) and 55 or 44, C.amarillo)
        textoCentro("RECOMPENSAS", 120, 1, C.amarillo)
        moneda(70, 133)
        texto("+" .. (run.oroGanado or 0) .. " ORO", 78, 131, 1, C.amarillo)
        texto("+" .. (run.xpCuenta or 0) .. " EXP DE CUENTA", 62, 141, 1, C.verde)
        if (run.subioCuenta or 0) > 0 then
            -- textoCentro("NIVEL DE CUENTA " .. save.cuentaNivel .. "! +" .. run.subioCuenta .. ((run.subioCuenta == 1) and " LLAVE" or " LLAVES"), 151, 1, C.cian)
            textoCentro("SUBISTE A NIVEL DE CUENTA " .. save.cuentaNivel .. "!", 151, 1, C.cian)
            local ll = run.llavesCuenta or run.subioCuenta
            textoCentro("+" .. ll .. ((ll == 1) and " LLAVE" or " LLAVES") .. "  +" .. (run.oroCuenta or 0) .. " ORO", 161, 1, C.amarillo)
        end
        if finEspera <= 0 then
            if estado == "gameover" and ultimaPartida then
                botones({{"A", "REINTENTAR"}, {"B", "MENU"}}, 178)
            else
                botones({{"A", "CONTINUAR"}}, 178)
            end
        end
    end

    love.graphics.pop()
    love.graphics.setCanvas()
    love.graphics.clear(0, 0, 0, 1)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(canvas, offX, offY, 0, escala / RES, escala / RES)
end
