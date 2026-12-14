-- =====================================================================  KARTS MAXIMOT
-- Carreras de karts para maximotOS (consola P50 Pro, pantalla 800x800) y para la PC.
-- Juego original: pistas, pilotos, objetos, graficos, musica y sonidos salen de este codigo.
-- Motor: LOVE 11.5
--
--   GRAN PREMIO    2 copas de 4 pistas, puntos y trofeos (oro, plata, bronce)
--   CARRERA LIBRE  cualquier pista abierta contra 7 rivales
--   CONTRARRELOJ   solo tu, 3 turbos y tu mejor tiempo guardado
--
-- Consola: cruceta/stick girar, A acelerar, B frenar, R1 o Y derrapar, L1 o X objeto, Start pausa
-- PC: W acelerar, S frenar, A/D girar, ESPACIO o SHIFT derrapar, E objeto, ENTER pausa

local W, H = 200, 200
local HOR = 84                           -- altura del horizonte en la pantalla
local SEG, ANCHO, CAM_ALTO = 200, 1800, 1100
local PROF = 1 / math.tan(math.rad(50))  -- camara con 100 grados de vision
local PZ = CAM_ALTO * PROF               -- distancia de la camara al kart
local VISTA = 110                        -- tramos de pista que se dibujan
local U = 17                             -- unidades del mundo por cada pixel de sprite
local VMAX = 11000
local VUELTAS = 3
local GIRO, CENTRIF = 2.6, 0.22

local lg = love.graphics
local rnd = love.math.random
local G = {estado = "titulo", reloj = 0, sel = 1, temblor = 0, rayo = 0, msgT = 0}
local save = {}
local RES, escala, offX, offY = 1, 1, 0, 0
local canvas
local usaTeclado = love.system.getOS() ~= "Linux"

local function clamp(v, a, b) return v < a and a or (v > b and b or v) end
local function lerp(a, b, t) return a + (b - a) * t end

local C = {
    negro = {0.04, 0.04, 0.07}, blanco = {1, 1, 1}, gris = {0.6, 0.62, 0.7}, oscuro = {0.18, 0.19, 0.28},
    fondo = {0.07, 0.07, 0.12}, rojo = {0.96, 0.27, 0.3}, naranja = {1, 0.6, 0.18}, amarillo = {1, 0.86, 0.22},
    verde = {0.3, 0.88, 0.45}, cian = {0.35, 0.9, 1}, azul = {0.3, 0.52, 1}, morado = {0.68, 0.42, 1},
    rosa = {1, 0.5, 0.78}, oro = {1, 0.82, 0.2}, plata = {0.82, 0.86, 0.94}, bronce = {0.9, 0.52, 0.25},
}
local function color(c, a) lg.setColor(c[1], c[2], c[3], a or 1) end

local function arcoiris(h)
    h = (h % 1) * 6
    local i = math.floor(h)
    local f = h - i
    local r, g, b
    if i == 0 then r, g, b = 1, f, 0 elseif i == 1 then r, g, b = 1 - f, 1, 0
    elseif i == 2 then r, g, b = 0, 1, f elseif i == 3 then r, g, b = 0, 1 - f, 1
    elseif i == 4 then r, g, b = f, 0, 1 else r, g, b = 1, 0, 1 - f end
    return 0.3 + 0.7 * r, 0.3 + 0.7 * g, 0.3 + 0.7 * b
end

-- ------------------------------------------------------------------ fuente arcade propia (7 puntos)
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

local FUENTE
local cacheTxt, nCacheTxt = {}, 0
local function normalizar(s)
    s = tostring(s)
    local r = cacheTxt[s]
    if r then return r end
    r = (s:gsub(".", function(ch)
        if GLIFOS7[ch] then return ch end
        local u = ch:upper()
        return GLIFOS7[u] and u or " "
    end))
    if nCacheTxt > 2000 then cacheTxt, nCacheTxt = {}, 0 end
    cacheTxt[s] = r; nCacheTxt = nCacheTxt + 1
    return r
end

local function crearFuente()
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
    FUENTE = love.graphics.newImageFont(img, table.concat(orden), 1)
    FUENTE:setFilter("nearest", "nearest")
    lg.setFont(FUENTE)
end

-- en la pantalla de 800x800 cada punto de la letra mide 3x3 pixeles
local function punto(t) return (t or 1) * math.max(1, math.floor(0.75 * RES + 0.5)) / RES end
local function anchoTxt(s, t) return math.max(0, FUENTE:getWidth(normalizar(s)) - 1) * punto(t) end
local function texto(s, x, y, t, c, a)
    local p = punto(t)
    if c then lg.setColor(c[1], c[2], c[3], a or 1) end
    lg.print(normalizar(s), math.floor(x * RES + 0.5) / RES, math.floor(y * RES + 0.5) / RES, 0, p, p)
end
local function textoS(s, x, y, t, c, a)
    local p = math.min(punto(t), punto(1) * 1.5)
    texto(s, x + p, y + p, t, C.negro, (a or 1) * 0.85)
    texto(s, x, y, t, c or C.blanco, a)
end
local function centro(s, y, t, c, a, cx) textoS(s, (cx or W / 2) - anchoTxt(s, t) / 2, y, t, c, a) end
local function derecha(s, x, y, t, c, a) textoS(s, x - anchoTxt(s, t), y, t, c, a) end
local function textoArco(s, y, t, fase)
    s = normalizar(s)
    local x = W / 2 - anchoTxt(s, t) / 2
    for i = 1, #s do
        local ch = s:sub(i, i)
        local r, g, b = arcoiris(fase + i * 0.08)
        textoS(ch, x, y, t, {r, g, b})
        x = x + anchoTxt(ch, t) + punto(t)
    end
end

local function formatoT(t)
    if not t then return "-:--.--" end
    local m = math.floor(t / 60)
    local s = t - m * 60
    return string.format("%d:%05.2f", m, s)
end

-- ------------------------------------------------------------------ sprites (pixel art hecho con texto)
local PAL = {
    k = {0.07, 0.07, 0.1}, K = {0.27, 0.27, 0.33}, g = {0.56, 0.57, 0.63}, G = {0.84, 0.85, 0.9}, w = {1, 1, 1},
    r = {0.93, 0.2, 0.22}, R = {0.55, 0.08, 0.12}, o = {1, 0.56, 0.12}, O = {0.7, 0.3, 0.05}, y = {1, 0.88, 0.25},
    Y = {0.72, 0.55, 0.1}, v = {0.22, 0.7, 0.3}, V = {0.09, 0.4, 0.18}, l = {0.58, 0.92, 0.36}, b = {0.3, 0.5, 1},
    B = {0.12, 0.2, 0.55}, c = {0.38, 0.9, 1}, C = {0.1, 0.5, 0.72}, m = {1, 0.47, 0.76}, p = {0.64, 0.38, 1},
    P = {0.32, 0.16, 0.6}, n = {0.56, 0.36, 0.18}, N = {0.33, 0.2, 0.1}, s = {0.96, 0.86, 0.62}, S = {0.76, 0.62, 0.38},
}

local function crearImagen(mapa, extra)
    local ancho = 0
    for _, f in ipairs(mapa) do ancho = math.max(ancho, #f) end
    local d = love.image.newImageData(ancho, #mapa)
    for y, f in ipairs(mapa) do
        for x = 1, #f do
            local ch = f:sub(x, x)
            local c = (extra and extra[ch]) or PAL[ch]
            if ch ~= "." and c then d:setPixel(x - 1, y - 1, c[1], c[2], c[3], 1) end
        end
    end
    local img = lg.newImage(d)
    img:setFilter("nearest", "nearest")
    return img
end

local function espejo(mapa)
    local r = {}
    for i, f in ipairs(mapa) do r[i] = f:reverse() end
    return r
end

-- mueve las primeras filas (casco y hombros) hacia un lado: asi el kart "gira"
local function inclinar(mapa, d, filas)
    local r = {}
    for i, f in ipairs(mapa) do
        if i <= filas then
            if d < 0 then r[i] = f:sub(2) .. "." else r[i] = "." .. f:sub(1, -2) end
        else r[i] = f end
    end
    return r
end

local MAPA_KART = {
    ".........zzzz.........",
    "........zwwwwz........",
    "........zZZZZz........",
    "......XxxxxxxxxX......",
    "..kkk.XxxxxxxxxX.kkk..",
    ".kKKKkXXXXXXXXXXkKKKk.",
    ".kKKKkxxxxxxxxxxkKKKk.",
    ".kKKKkxrrxxxxrrxkKKKk.",
    ".kKKKkXXXXXXXXXXkKKKk.",
    ".kkkkkKggggggggKkkkkk.",
    "......gg......gg......",
}

local MAPAS = {
    arbol = {
        ".....VVVVVV.....", "...VVvvvvvvVV...", "..VvvvlvvvvvvV..", ".VvvlvvvvvvlvvV.",
        ".VvvvvvvvvvvvvV.", "VvvvvvvlvvvvvvvV", "VvlvvvvvvvvvvvvV", "VvvvvvvvvvvlvvvV",
        ".VvvvvvvvvvvvvV.", ".VVvvvlvvvvvvVV.", "..VVvvvvvvvvVV..", "....VVVVVVVV....",
        ".......nN.......", ".......nN.......", ".......nN.......", "......nnNN......",
    },
    pino = {
        "......V......", ".....VvV.....", "....VvvvV....", "...VvlvvvV...", ".....VvV.....",
        "....VvvvV....", "...VvvvlvV...", "..VvvvvvvvV..", "....VvvvV....", "...VvvvvvV...",
        "..VvlvvvvvV..", ".VvvvvvvlvvV.", "VVVVVVVVVVVVV", ".....nNn.....", ".....nNn.....",
    },
    palma = {
        "...vv.....vv...", "..vVvv...vvVv..", ".v...vv.vv...v.", "......vvv......", "....vvVnVvv....",
        "...v..nN..v....", "......nN.......", ".......nN......", ".......nN......", "......nN.......",
        "......nN.......", ".......nN......", ".......nN......", "......nNn......",
    },
    cactus = {
        ".....vv.....", "....vlvV....", "..v.vvvV.v..", ".vV.vlvV.vV.", ".vV.vvvV.vV.",
        ".vvvvlvVvvV.", "..VVvvvVVV..", "....vlvV....", "....vvvV....", "....vlvV....", "...SvvvVS...",
    },
    roca = {
        "....gggg....", "..gGGggggK..", ".gGggggggKK.", "gGgggggKgKKK", "gggggKggKKKk", ".KKKKKKKKKk.",
    },
    arbusto = {
        "...vvv.vvv...", "..vlvvvvlvv..", ".vvvvlvvvvvV.", "vvlvvvvvvlvvV", "VvvvvvvlvvvVV", ".VVVVVVVVVVV.",
    },
    flecha = {
        "KKKKKKKKKKKKKK", "KwwwwwwwwwwwwK", "KwrrwwwrrwwwwK", "KwwrrwwwrrwwwK", "KwwwrrwwwrrwwK",
        "KwwrrwwwrrwwwK", "KwrrwwwrrwwwwK", "KwwwwwwwwwwwwK", "KKKKKKKKKKKKKK",
        "......gg......", "......gg......", "......gg......", "......gg......",
    },
    farol = {
        ".cccccc.", "cwwwwwwc", ".cccccc.", "...gg...", "...gg...", "...gg...", "...gg...", "...gg...",
        "...gg...", "...gg...", "...gg...", "...gg...", "...gg...", "...gg...", "..gggg..",
    },
    cristal = {
        "....c....", "...cwc...", "..cwccc..", "..cwccC..", ".cwcccCC.", ".cwccCCC.", "..cccCC..", "...cCC...", "....C....",
    },
    nieve = {
        "...kkk...", "..kkkkk..", "..wwwww..", ".wwkwkww.", ".wwwowww.", "..wwwww..", ".wwwwwww.",
        "wwwwkwwww", "wwwwwwwww", ".wwwkwww.", "wwwwwwwww", "wwwwwwwww", ".wwwwwww.",
    },
    caja = {
        ".wwwwwwwww.", "wGGGGGGGGGw", "wGGGkkkGGGw", "wGGkGGGkGGw", "wGGGGGGkGGw", "wGGGGGkGGGw",
        "wGGGGkGGGGw", "wGGGGGGGGGw", "wGGGGkGGGGw", "wGGGGGGGGGw", ".wwwwwwwww.",
    },
    -- MaximotOS: cono para los obstaculos de la ciudad y los dulces
    cono = {"....oo....", "....oo....", "...owwo...", "...oooo...", "..oooooo..", "..wwwwww..", ".oooooooo.", "kkkkkkkkkk"},
    aceite = {"...kkkkkk...", ".kkPkkkkPkk.", "kkkkkPkkkkkk", ".kkkkkkkPkk.", "...kkkkk...."},
    plasma = {"..ccc..", ".cwwwc.", "cwwwwwc", "cwwwwwc", "cwwwwwc", ".cwwwc.", "..ccc.."},
}

-- iconos de los objetos (para el cuadro de arriba)
local MAPAS_ICONO = {
    turbo = {
        "yy....yy....", ".yo....yo...", "..oo....oo..", "...oo....oo.", "....oo....oo",
        "...oo....oo.", "..oo....oo..", ".yo....yo...", "yy....yy....",
    },
    aceite = {
        ".....k.....", "....kPk....", "...kPPPk...", "..kPPwPPk..", ".kPPPwPPPk.",
        ".kPPPPPPPk.", ".kPPPPPPPk.", "..kPPPPPk..", "...kkkkk...",
    },
    plasma = {"...ccc...", "..cwwwc..", ".cwwwwwc.", "cwwwwwwwc", "cwwwwwwwc", "cwwwwwwwc", ".cwwwwwc.", "..cwwwc..", "...ccc..."},
    escudo = {
        ".bbbbbbbbb.", "bcccccccccb", "bcwwcccccCb", "bcwccccccCb", "bcccccccCCb",
        ".bcccccCCb.", "..bcccCCb..", "...bccCb...", "....bCb....", ".....b.....",
    },
    cohete = {
        ".....r.....", "....rwr....", "...rwwwr...", "...rwcwr...", "...rwwwr...",
        "...rwwwr...", "..rrwwwrr..", ".rr.rwr.rr.", "....oyo....", ".....o.....",
    },
    -- MaximotOS: SUPER ESTRELLA (no te pueden pegar y vas rapidisimo)
    estrella = {
        ".....y.....", "....yyy....", "....yyy....", "yyyyywyyyyy", ".yyywwwyyy.", "..yyywyyy..",
        "..yyyyyyy..", ".yyyy.yyyy.", ".yyy...yyy.", "yy.......yy",
    },
    tormenta = {
        "......yy", ".....yy.", "....yy..", "...yyyyy", "....yyy.", "...yy...", "..yy....", ".yy.....", "yy......",
    },
}
-- local ORDEN_ICONOS = {"turbo", "plasma", "aceite", "escudo", "cohete", "tormenta"}
-- local NOMBRE_OBJ = {turbo = "TURBO", aceite = "ACEITE", plasma = "PLASMA", escudo = "ESCUDO", cohete = "COHETE", tormenta = "TORMENTA"}
local ORDEN_ICONOS = {"turbo", "plasma", "aceite", "escudo", "cohete", "estrella", "tormenta"}
local NOMBRE_OBJ = {turbo = "TURBO", aceite = "ACEITE", plasma = "PLASMA", escudo = "ESCUDO", cohete = "COHETE", tormenta = "TORMENTA", estrella = "SUPER ESTRELLA"}

local S = {kart = {}, icono = {}}
local DECO = {}

-- ------------------------------------------------------------------ pilotos (todos originales)
local PILOTOS = {
    {nombre = "MAXI", txt = "EQUILIBRADO", vel = 3, acel = 3, man = 3, obj = 3, peso = 3,
        x = {0.93, 0.2, 0.22}, X = {0.55, 0.08, 0.12}, z = {1, 0.88, 0.25}, Z = {0.72, 0.55, 0.1}},
    {nombre = "CHISPA", txt = "ARRANCA RAPIDISIMO", vel = 2, acel = 5, man = 3, obj = 2, peso = 1,
        x = {1, 0.85, 0.2}, X = {0.75, 0.5, 0.05}, z = {1, 1, 1}, Z = {0.6, 0.6, 0.7}},
    {nombre = "ROCO", txt = "PESADO Y VELOZ", vel = 5, acel = 1, man = 2, obj = 2, peso = 5,
        x = {0.62, 0.42, 0.26}, X = {0.36, 0.22, 0.12}, z = {1, 0.56, 0.12}, Z = {0.7, 0.3, 0.05}},
    {nombre = "NUBE", txt = "GIRA MUY BIEN", vel = 3, acel = 3, man = 5, obj = 1, peso = 2,
        x = {0.62, 0.86, 1}, X = {0.25, 0.5, 0.8}, z = {1, 1, 1}, Z = {0.7, 0.75, 0.85}},
    {nombre = "TURBINA", txt = "VELOZ", vel = 4, acel = 3, man = 2, obj = 3, peso = 3,
        x = {0.45, 0.9, 0.3}, X = {0.15, 0.5, 0.15}, z = {0.25, 0.25, 0.3}, Z = {0.08, 0.08, 0.1}},
    {nombre = "PIXEL", txt = "SUERTE CON OBJETOS", vel = 2, acel = 3, man = 3, obj = 4, peso = 2,
        x = {0.64, 0.38, 1}, X = {0.32, 0.16, 0.6}, z = {0.38, 0.9, 1}, Z = {0.1, 0.5, 0.72}},
    {nombre = "BRASA", txt = "FUEGO PURO", vel = 5, acel = 3, man = 4, obj = 2, peso = 3, req = 1,
        x = {1, 0.45, 0.1}, X = {0.25, 0.1, 0.1}, z = {0.15, 0.15, 0.18}, Z = {0.9, 0.2, 0.1}},
    {nombre = "ASTRO", txt = "EL MAS COMPLETO", vel = 5, acel = 5, man = 4, obj = 3, peso = 3, req = 2,
        x = {1, 0.47, 0.76}, X = {0.55, 0.15, 0.45}, z = {0.38, 0.9, 1}, Z = {0.1, 0.5, 0.72}},
}

local function cargarSprites()
    for i, pil in ipairs(PILOTOS) do
        local ex = {x = pil.x, X = pil.X, z = pil.z, Z = pil.Z}
        S.kart[i] = {
            crearImagen(MAPA_KART, ex),
            crearImagen(inclinar(MAPA_KART, -1, 4), ex),
            crearImagen(inclinar(MAPA_KART, 1, 4), ex),
        }
    end
    local function deco(nombre, mapa, esc, extra)
        local img = crearImagen(mapa, extra)
        DECO[nombre] = {img = img, esc = esc, ancho = img:getWidth() * U * esc / 2 / ANCHO * 0.6}
    end
    deco("arbol", MAPAS.arbol, 5)
    -- MaximotOS: obstaculos chicos que salen en medio de la pista
    deco("cono", MAPAS.cono, 2.2)
    deco("cactusChico", MAPAS.cactus, 2.4)
    deco("rocaChica", MAPAS.roca, 2.4)
    deco("rocaLavaChica", MAPAS.roca, 2.4, {g = {0.35, 0.15, 0.12}, G = {1, 0.5, 0.15}, K = {0.2, 0.08, 0.06}})
    deco("munecoChico", MAPAS.nieve, 1.9)
    deco("cristalChico", MAPAS.cristal, 2.4)
    deco("pino", MAPAS.pino, 6)
    deco("pinoNieve", MAPAS.pino, 6, {v = PAL.w, l = PAL.G})
    deco("pinoNoche", MAPAS.pino, 6, {v = {0.1, 0.32, 0.25}, l = {0.2, 0.45, 0.35}, V = {0.04, 0.18, 0.14}})
    deco("palma", MAPAS.palma, 6)
    deco("cactus", MAPAS.cactus, 5)
    deco("roca", MAPAS.roca, 5)
    deco("rocaLava", MAPAS.roca, 5, {g = {0.25, 0.1, 0.1}, G = {1, 0.5, 0.1}, K = {0.12, 0.05, 0.05}, k = {0.06, 0.02, 0.02}})
    deco("arbusto", MAPAS.arbusto, 4)
    deco("flechaD", MAPAS.flecha, 3.5)
    deco("flechaI", espejo(MAPAS.flecha), 3.5)
    deco("farol", MAPAS.farol, 5)
    deco("cristal", MAPAS.cristal, 6)
    deco("cristalRosa", MAPAS.cristal, 6, {c = PAL.m, C = PAL.p})
    deco("nieve", MAPAS.nieve, 4)
    -- edificios de la ciudad: ventanas al azar
    local r = love.math.newRandomGenerator(7)
    for v = 1, 3 do
        local an, al = 12 + v * 2, 26 + v * 8
        local m = {}
        for y = 1, al do
            local f = {}
            for x = 1, an do
                local borde = x == 1 or x == an or y == 1
                if borde then f[x] = "P"
                elseif y % 3 == 0 and x % 3 ~= 1 and r:random() < 0.6 then f[x] = (r:random() < 0.5) and "y" or "c"
                else f[x] = "k" end
            end
            m[y] = table.concat(f)
        end
        deco("edificio" .. v, m, 7)
    end
    S.caja = crearImagen(MAPAS.caja)
    S.aceite = crearImagen(MAPAS.aceite)
    S.plasma = crearImagen(MAPAS.plasma)
    for nombre, mapa in pairs(MAPAS_ICONO) do S.icono[nombre] = crearImagen(mapa) end
end

-- ------------------------------------------------------------------ temas y pistas
local TEMAS = {
    pradera = {cielo = {{0.3, 0.55, 1}, {0.68, 0.86, 1}}, pasto = {{0.32, 0.7, 0.28}, {0.27, 0.62, 0.24}},
        borde = {{0.95, 0.95, 0.95}, {0.88, 0.18, 0.18}}, ruta = {{0.42, 0.42, 0.47}, {0.4, 0.4, 0.45}},
        linea = {1, 1, 1}, niebla = {0.68, 0.86, 1}, monte1 = {0.3, 0.55, 0.36}, monte2 = {0.5, 0.68, 0.62},
        sol = {1, 0.96, 0.7}, deco = {"arbol", "arbol", "arbusto", "roca", "pino"}, dens = 0.45, lineas = true},
    desierto = {cielo = {{0.95, 0.55, 0.3}, {1, 0.86, 0.55}}, pasto = {{0.92, 0.76, 0.45}, {0.86, 0.69, 0.4}},
        borde = {{0.95, 0.95, 0.95}, {0.85, 0.45, 0.15}}, ruta = {{0.5, 0.44, 0.4}, {0.47, 0.41, 0.37}},
        linea = {1, 0.9, 0.6}, niebla = {1, 0.86, 0.6}, monte1 = {0.75, 0.42, 0.25}, monte2 = {0.88, 0.6, 0.4},
        sol = {1, 1, 0.8}, deco = {"cactus", "cactus", "roca", "roca"}, dens = 0.3, lineas = true},
    playa = {cielo = {{0.98, 0.45, 0.55}, {1, 0.8, 0.55}}, pasto = {{0.96, 0.88, 0.62}, {0.92, 0.83, 0.57}},
        borde = {{1, 1, 1}, {0.2, 0.72, 0.85}}, ruta = {{0.5, 0.5, 0.56}, {0.47, 0.47, 0.53}},
        linea = {1, 1, 1}, niebla = {1, 0.8, 0.62}, monte1 = {0.15, 0.6, 0.75}, monte2 = {0.45, 0.75, 0.85},
        sol = {1, 0.9, 0.5}, solY = 62, solR = 16, deco = {"palma", "palma", "arbusto"}, dens = 0.35, lineas = true},
    bosque = {cielo = {{0.03, 0.04, 0.12}, {0.12, 0.15, 0.32}}, pasto = {{0.08, 0.28, 0.18}, {0.06, 0.24, 0.15}},
        borde = {{0.8, 0.85, 1}, {0.35, 0.3, 0.7}}, ruta = {{0.22, 0.22, 0.3}, {0.2, 0.2, 0.28}},
        linea = {0.85, 0.9, 1}, niebla = {0.1, 0.13, 0.28}, monte1 = {0.05, 0.15, 0.14}, monte2 = {0.1, 0.18, 0.3},
        sol = {0.95, 0.95, 1}, solY = 22, solR = 9, estrellas = true, deco = {"pinoNoche", "pinoNoche", "pinoNoche", "roca"},
        dens = 0.6, lineas = true, clima = "luciernagas"},
    volcan = {cielo = {{0.25, 0.05, 0.08}, {0.85, 0.3, 0.15}}, pasto = {{0.22, 0.1, 0.1}, {0.3, 0.12, 0.1}},
        borde = {{1, 0.75, 0.2}, {0.15, 0.1, 0.1}}, ruta = {{0.32, 0.28, 0.3}, {0.29, 0.25, 0.27}},
        linea = {1, 0.6, 0.2}, niebla = {0.6, 0.2, 0.12}, monte1 = {0.18, 0.06, 0.06}, monte2 = {0.4, 0.12, 0.1},
        deco = {"rocaLava", "rocaLava", "roca"}, dens = 0.35, lineas = false, lava = true, clima = "brasas"},
    nieve = {cielo = {{0.55, 0.75, 1}, {0.88, 0.95, 1}}, pasto = {{0.95, 0.97, 1}, {0.86, 0.9, 0.97}},
        borde = {{0.95, 0.2, 0.25}, {1, 1, 1}}, ruta = {{0.45, 0.5, 0.6}, {0.42, 0.47, 0.57}},
        linea = {1, 1, 1}, niebla = {0.88, 0.94, 1}, monte1 = {0.7, 0.8, 0.95}, monte2 = {0.82, 0.88, 1},
        sol = {1, 1, 0.9}, deco = {"pinoNieve", "pinoNieve", "pinoNieve", "nieve", "roca"}, dens = 0.45, lineas = true, clima = "nieve"},
    ciudad = {cielo = {{0.08, 0.02, 0.18}, {0.42, 0.1, 0.45}}, pasto = {{0.12, 0.08, 0.2}, {0.15, 0.1, 0.25}},
        borde = {{0.2, 1, 0.9}, {1, 0.3, 0.8}}, ruta = {{0.16, 0.16, 0.22}, {0.14, 0.14, 0.2}},
        linea = {1, 0.9, 0.3}, niebla = {0.3, 0.1, 0.35}, monte1 = {0.1, 0.05, 0.18}, monte2 = {0.22, 0.08, 0.32},
        estrellas = true, deco = {"edificio1", "edificio2", "edificio3"}, dens = 0.5, postes = "farol", lineas = true, lejos = true},
    orbita = {cielo = {{0, 0, 0.04}, {0.12, 0.04, 0.25}}, pasto = {{0.05, 0.03, 0.12}, {0.07, 0.04, 0.16}},
        borde = {{0.35, 0.9, 1}, {1, 0.47, 0.76}}, ruta = {{0.3, 0.16, 0.5}, {0.26, 0.13, 0.45}},
        linea = {0.6, 1, 1}, niebla = {0.08, 0.04, 0.2}, monte2 = {0.2, 0.1, 0.4},
        sol = {0.6, 0.4, 1}, solY = 30, solR = 20, estrellas = true, deco = {"cristal", "cristalRosa"}, dens = 0.3, lineas = true},
    -- MaximotOS: temas nuevos para la COPA ESTELAR
    atardecer = {cielo = {{0.45, 0.2, 0.55}, {1, 0.55, 0.3}}, pasto = {{0.45, 0.55, 0.2}, {0.4, 0.5, 0.18}},
        borde = {{1, 0.9, 0.3}, {0.6, 0.25, 0.5}}, ruta = {{0.4, 0.36, 0.42}, {0.37, 0.33, 0.39}},
        linea = {1, 0.85, 0.5}, niebla = {1, 0.6, 0.4}, monte1 = {0.35, 0.2, 0.35}, monte2 = {0.6, 0.35, 0.45},
        sol = {1, 0.7, 0.3}, solY = 70, solR = 22, deco = {"palma", "arbol", "arbusto", "palma"}, dens = 0.4, lineas = true, clima = "hojas"},
    tormenta = {cielo = {{0.12, 0.13, 0.2}, {0.3, 0.32, 0.42}}, pasto = {{0.18, 0.35, 0.22}, {0.15, 0.3, 0.19}},
        borde = {{1, 0.85, 0.2}, {0.15, 0.15, 0.2}}, ruta = {{0.26, 0.27, 0.32}, {0.24, 0.25, 0.3}},
        linea = {1, 0.9, 0.4}, niebla = {0.3, 0.32, 0.4}, monte1 = {0.12, 0.2, 0.16}, monte2 = {0.22, 0.25, 0.32},
        deco = {"pino", "pino", "roca", "arbol"}, dens = 0.5, lineas = true, clima = "lluvia", rayos = true},
    caramelo = {cielo = {{1, 0.6, 0.85}, {1, 0.9, 0.95}}, pasto = {{0.6, 0.95, 0.8}, {0.52, 0.9, 0.74}},
        borde = {{1, 1, 1}, {1, 0.35, 0.6}}, ruta = {{0.75, 0.5, 0.75}, {0.7, 0.46, 0.7}},
        linea = {1, 1, 1}, niebla = {1, 0.85, 0.95}, monte1 = {0.95, 0.55, 0.75}, monte2 = {0.75, 0.6, 1},
        sol = {1, 1, 0.85}, deco = {"cristalRosa", "arbusto", "cristal", "cristalRosa"}, dens = 0.45, lineas = true, clima = "confeti"},
    arcoiris = {cielo = {{0, 0, 0.03}, {0.05, 0.02, 0.15}}, pasto = {{0.02, 0.02, 0.08}, {0.03, 0.02, 0.1}},
        borde = {{1, 0.3, 0.3}, {0.3, 0.6, 1}}, ruta = {{0.85, 0.85, 0.95}, {0.75, 0.75, 0.9}},
        linea = {1, 0.4, 0.8}, niebla = {0.05, 0.02, 0.15}, monte2 = {0.15, 0.05, 0.3},
        sol = {1, 0.8, 0.4}, solY = 26, solR = 14, estrellas = true, deco = {"cristal", "cristalRosa"}, dens = 0.25, lineas = true,
        clima = "cometas", bordeArcoiris = true},
}

-- MaximotOS (idea de Maximo): obstaculo de cada paisaje (cactus en el desierto, conos en la ciudad...)
local OBST_TEMA = {pradera = "rocaChica", desierto = "cactusChico", playa = "rocaChica", bosque = "rocaChica",
    volcan = "rocaLavaChica", nieve = "munecoChico", ciudad = "cono", orbita = "cristalChico",
    atardecer = "cactusChico", tormenta = "rocaChica", caramelo = "cono", arcoiris = "cristalChico"}
for k, v in pairs(OBST_TEMA) do if TEMAS[k] then TEMAS[k].obst = v end end

local PISTAS_DEF = {
    {nombre = "VALLE VERDE", tema = "pradera", musica = 1, tramos = {
        {80, 0, 0}, {100, 2, 10}, {60, 0, 0}, {120, 3, -10}, {80, 0, 20}, {100, 2, -20}, {60, 0, 0}, {120, -2, 0},
        {80, 0, 10}, {140, 3, -10}, {80, 0, 0}, {100, 4, 0}, {60, 0, 15}, {100, -3, -15}, {80, 0, 0}, {120, 2, 0}}},
    {nombre = "DUNAS DORADAS", tema = "desierto", musica = 2, tramos = {
        {140, 0, 25}, {100, 0, -25}, {120, 3, 0}, {100, 0, 30}, {80, 0, -30}, {140, -2, 0}, {100, 4, 10},
        {120, 0, -10}, {100, 3, 0}, {80, 0, 20}, {80, 0, -20}, {140, 2, 0}, {100, -3, 0}, {100, 5, 0}}},
    {nombre = "PLAYA COCOTERA", tema = "playa", musica = 3, tramos = {
        {60, 0, 0}, {100, 3, 0}, {100, -3, 0}, {80, 0, 5}, {120, 4, -5}, {60, 0, 0}, {100, -2, 0}, {100, 3, 0},
        {80, 0, 0}, {100, 5, 0}, {60, 0, 0}, {120, -4, 0}, {100, 3, 0}, {80, 0, 10}, {80, 0, -10}, {120, 2, 0}}},
    {nombre = "BOSQUE DE LA LUNA", tema = "bosque", musica = 4, tramos = {
        {80, 0, 20}, {100, 4, 0}, {80, 0, -30}, {100, -4, 10}, {80, 0, 0}, {120, 5, 20}, {60, 0, -20}, {100, -3, 0},
        {100, 4, -10}, {80, 0, 30}, {80, 0, -30}, {120, 5, 0}, {80, -2, 0}, {100, 3, 10}, {100, 0, -10}}},
    {nombre = "MONTE FUEGO", tema = "volcan", musica = 2, tramos = {
        {100, 0, 40}, {80, 5, 0}, {80, 0, -40}, {100, -5, 0}, {60, 0, 0}, {120, 6, 20}, {80, 0, -20}, {100, -4, 0},
        {100, 5, 30}, {80, 0, -30}, {100, -3, 0}, {120, 6, 0}, {80, 0, 0}, {120, 4, 0}}},
    {nombre = "CUMBRE HELADA", tema = "nieve", musica = 3, tramos = {
        {100, 0, 30}, {120, 3, 0}, {100, 0, -30}, {80, -4, 0}, {100, 4, 10}, {80, 0, -10}, {120, -3, 20},
        {100, 5, -20}, {80, 0, 0}, {120, 3, 0}, {100, -5, 0}, {80, 0, 0}, {140, 4, 0}, {100, 2, 0}}},
    {nombre = "AVENIDA NEON", tema = "ciudad", musica = 4, tramos = {
        {120, 0, 0}, {60, 7, 0}, {120, 0, 0}, {60, 7, 0}, {80, 0, 10}, {60, -6, 0}, {80, 0, -10}, {60, 7, 0},
        {140, 0, 0}, {60, 7, 0}, {100, 0, 0}, {60, -6, 0}, {60, 0, 0}, {60, 6, 0}, {120, 0, 0}, {60, 7, 0}}},
    {nombre = "ANILLO ORBITAL", tema = "orbita", musica = 1, tramos = {
        {100, 0, 50}, {100, 4, -50}, {80, -4, 0}, {120, 5, 40}, {80, 0, -40}, {100, -5, 20}, {100, 5, -20},
        {80, 0, 0}, {140, 6, 30}, {100, 0, -30}, {80, -3, 0}, {120, 5, 0}, {100, -4, 10}, {100, 4, -10}}},
    -- MaximotOS: COPA ESTELAR, 4 pistas nuevas
    {nombre = "BAHIA DEL SOL", tema = "atardecer", musica = 5, tramos = {
        {100, 0, 10}, {120, 3, 0}, {80, -2, -10}, {100, 0, 20}, {60, 5, 0}, {60, -3, 0}, {120, 0, -20}, {100, 4, 15},
        {80, 0, -15}, {100, -2, 0}, {80, 2, 10}, {120, -1, -10}, {100, 0, 0}, {100, 3, 0}}},
    {nombre = "RUTA DEL TRUENO", tema = "tormenta", musica = 6, tramos = {
        {80, 0, 30}, {80, -3, 0}, {80, 5, -30}, {100, 0, 0}, {60, -3, 20}, {60, 6, -20}, {120, 0, 0}, {80, 4, 25},
        {80, -2, -25}, {100, 0, 0}, {60, 6, 0}, {60, -3, 0}, {120, 3, 15}, {100, 0, -15}}},
    {nombre = "PAIS DE DULCE", tema = "caramelo", musica = 3, tramos = {
        {60, 0, 0}, {80, 4, 20}, {80, -2, -20}, {80, 4, 20}, {80, -2, -20}, {100, 0, 0}, {120, 6, 0}, {60, 0, 30},
        {60, 0, -30}, {120, -3, 0}, {80, 3, 10}, {80, -2, -10}, {100, 0, 0}, {80, 5, 0}}},
    {nombre = "PISTA ARCOIRIS", tema = "arcoiris", musica = 5, tramos = {
        {100, 0, 40}, {80, 6, -20}, {80, -3, -20}, {100, 0, 50}, {120, 7, 0}, {60, 0, -50}, {80, -3, 30},
        {80, 5, -30}, {120, -4, 0}, {80, 0, 40}, {80, 6, -40}, {100, -2, 0}, {140, 5, 20}, {100, 0, -20}}},
}
local COPAS = {
    {nombre = "COPA TURBO", pistas = {1, 2, 3, 4}, col = C.naranja},
    {nombre = "COPA GALAXIA", pistas = {5, 6, 7, 8}, col = C.morado},
    {nombre = "COPA ESTELAR", pistas = {9, 10, 11, 12}, col = C.cian},   -- MaximotOS
}
-- MaximotOS (idea de Maximo): VIAJES = las 4 pistas de una copa unidas en una sola carrera sin parar,
-- y EXPLORAR = las 12 pistas unidas en un camino que nunca se acaba.
local function unirPistas(lista)
    local partes = {}
    for _, i in ipairs(lista) do
        local d = PISTAS_DEF[i]
        partes[#partes + 1] = {nombre = d.nombre, tema = d.tema, tramos = d.tramos}
    end
    return partes
end
for c, cp in ipairs(COPAS) do
    PISTAS_DEF[#PISTAS_DEF + 1] = {nombre = "VIAJE " .. cp.nombre:gsub("COPA ", ""), tema = PISTAS_DEF[cp.pistas[1]].tema,
        musica = 1, partes = unirPistas(cp.pistas), viaje = true, copa = c}
end
-- MaximotOS (idea de Maximo): GRAN VIAJE = las 3 copas (12 pistas) en una sola carrera contra los rivales.
-- Se abre cuando ganas un trofeo en las 3 copas.
PISTAS_DEF[#PISTAS_DEF + 1] = {nombre = "GRAN VIAJE", tema = "pradera", musica = 1,
    partes = unirPistas({1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12}), viaje = true, todas = true}
local N_LISTA = #PISTAS_DEF   -- las que salen en CARRERA LIBRE (12 pistas + 3 viajes + gran viaje)
PISTAS_DEF[#PISTAS_DEF + 1] = {nombre = "TODAS LAS PISTAS", tema = "pradera", musica = 1,
    partes = unirPistas({1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12}), explorar = true, copa = 1}
local PISTA_EXPLORAR = #PISTAS_DEF
local PISTAS = {}

local function suave(a, b, p) return a + (b - a) * ((-math.cos(p * math.pi) / 2) + 0.5) end

local function construirPista(def, num)
    local segs = {}
    local function ultimaY() return #segs == 0 and 0 or segs[#segs].y2 end
    local function agregar(curva, y)
        local i = #segs + 1
        segs[i] = {i = i, curva = curva, y1 = ultimaY(), y2 = y, z1 = (i - 1) * SEG, z2 = i * SEG, sprites = {}, cosas = {}, nc = 0}
    end
    local function tramo(n, curva, colina)
        curva = curva * 1.15   -- MaximotOS: curvas un poco mas cerradas
        local e = math.floor(n / 4)
        local m = n - 2 * e
        local y0 = ultimaY()
        local yf = y0 + (colina or 0) * SEG
        for k = 1, e do agregar(curva * (k / e) ^ 2, suave(y0, yf, k / n)) end
        for k = 1, m do agregar(curva, suave(y0, yf, (e + k) / n)) end
        for k = 1, e do agregar(curva * (1 - (1 - (1 - k / e)) ^ 2), suave(y0, yf, (e + m + k) / n)) end
    end
    tramo(40, 0, 0)
    -- for _, t in ipairs(def.tramos) do tramo(t[1], t[2], t[3]) end
    if def.partes then
        -- MaximotOS: pistas unidas; cada tramo recuerda de que pista viene (su paisaje y su nombre)
        for k, parte in ipairs(def.partes) do
            local desde = #segs + 1
            tramo(20, 0, 0)
            for _, t in ipairs(parte.tramos) do tramo(t[1], t[2], t[3]) end
            tramo(50, 4, 0); tramo(50, -4, 0); tramo(50, 4, 0); tramo(50, -4, 0)   -- MaximotOS: zona de eses
            for i = desde, #segs do segs[i].tema = TEMAS[parte.tema]; segs[i].parte = k end
        end
    else
        for _, t in ipairs(def.tramos) do tramo(t[1], t[2], t[3]) end
        tramo(50, 4, 0); tramo(50, -4, 0); tramo(50, 4, 0); tramo(50, -4, 0)   -- MaximotOS: zona de eses
    end
    tramo(60, 0, -ultimaY() / SEG)
    tramo(40, 0, 0)
    segs[#segs].y2 = 0
    local P = {segs = segs, n = #segs, largo = #segs * SEG, tema = TEMAS[def.tema], nombre = def.nombre, musica = def.musica, num = num,
        partes = def.partes, viaje = def.viaje, explorar = def.explorar}
    -- meta (cuadros blancos y negros)
    segs[1].meta, segs[2].meta = 1, 2
    -- decoracion
    local r = love.math.newRandomGenerator(num * 97 + 13)
    local tema = P.tema
    for i = 8, P.n - 4 do
        local s = segs[i]
        local tema = s.tema or P.tema   -- MaximotOS: en pistas unidas cada tramo tiene su paisaje
        if r:random() < tema.dens then
            local nombre = tema.deco[r:random(#tema.deco)]
            local lado = r:random() < 0.5 and -1 or 1
            local lejos = tema.lejos and 1.6 or 1.25
            s.sprites[#s.sprites + 1] = {d = DECO[nombre], x = lado * (lejos + r:random() * 1.8)}
        end
        if tema.postes and i % 8 == 0 then
            s.sprites[#s.sprites + 1] = {d = DECO[tema.postes], x = -1.2}
            s.sprites[#s.sprites + 1] = {d = DECO[tema.postes], x = 1.2}
        end
        if math.abs(s.curva) >= 3 and i % 9 == 0 then
            local lado = s.curva > 0 and -1 or 1
            s.sprites[#s.sprites + 1] = {d = s.curva > 0 and DECO.flechaD or DECO.flechaI, x = lado * 1.18}
        end
    end
    segs[3].sprites[#segs[3].sprites + 1] = {d = DECO.farol, x = -1.15}
    segs[3].sprites[#segs[3].sprites + 1] = {d = DECO.farol, x = 1.15}
    -- cajas de objetos: 4 filas
    P.cajas = {}
    -- for _, f in ipairs({0.17, 0.41, 0.64, 0.87}) do
    local fr = {}
    local np = def.partes and #def.partes or 1
    for k = 1, np do for _, f in ipairs({0.17, 0.41, 0.64, 0.87}) do fr[#fr + 1] = (k - 1 + f) / np end end
    for _, f in ipairs(fr) do
        local i = math.floor(P.n * f)
        for _, x in ipairs({-0.6, -0.2, 0.2, 0.6}) do
            P.cajas[#P.cajas + 1] = {tipo = "caja", z = (i - 0.5) * SEG, x = x, t = 0, esc = 1.1}
        end
    end
    -- MaximotOS: obstaculos en medio de la pista (lejos de la salida y de las cajas)
    P.obst = {}
    local cerca = {}
    for _, c in ipairs(P.cajas) do cerca[math.floor(c.z / SEG)] = true end
    local i = 70
    while i < P.n - 40 do
        local s = segs[i]
        local tm = s.tema or P.tema
        local libre = true
        for k = -8, 8 do if cerca[i + k] then libre = false end end
        if libre and tm.obst and r:random() < 0.7 then
            local ox = ({-0.55, -0.2, 0.2, 0.55})[r:random(4)]
            s.sprites[#s.sprites + 1] = {d = DECO[tm.obst], x = ox}
            P.obst[#P.obst + 1] = {z = (i - 0.5) * SEG, x = ox}
        end
        i = i + 35 + r:random(25)
    end
    -- mapa chiquito: se suman las curvas y se cierra la vuelta
    local tot = 0
    for _, s in ipairs(segs) do tot = tot + s.curva end
    local k = (math.abs(tot) > 1) and (2 * math.pi / tot) or 0.003
    local ang, x, y = 0, 0, 0
    local mx, my = {}, {}
    for i, s in ipairs(segs) do
        ang = ang + s.curva * k
        x = x + math.cos(ang); y = y + math.sin(ang)
        mx[i], my[i] = x, y
    end
    local ex, ey = mx[#mx], my[#my]
    local minx, maxx, miny, maxy = 1e9, -1e9, 1e9, -1e9
    for i = 1, #mx do
        mx[i] = mx[i] - ex * i / #mx; my[i] = my[i] - ey * i / #my
        minx, maxx = math.min(minx, mx[i]), math.max(maxx, mx[i])
        miny, maxy = math.min(miny, my[i]), math.max(maxy, my[i])
    end
    local tam = math.max(maxx - minx, maxy - miny, 1)
    P.mapa = {}
    for i = 1, #mx do mx[i] = (mx[i] - minx) / tam; my[i] = (my[i] - miny) / tam end
    for i = 1, #mx, 6 do P.mapa[#P.mapa + 1] = mx[i]; P.mapa[#P.mapa + 1] = my[i] end
    P.mapa[#P.mapa + 1] = mx[1]; P.mapa[#P.mapa + 1] = my[1]
    P.mx, P.my, P.mapaW, P.mapaH = mx, my, (maxx - minx) / tam, (maxy - miny) / tam
    return P
end

local function segIdx(P, z) return math.floor(z / SEG) % P.n + 1 end

-- montes del fondo y estrellas
local MONTES, ESTRELLAS = {}, {}
local function crearFondo()
    local r = love.math.newRandomGenerator(5)
    for capa = 1, 2 do
        local h = {}
        local base = capa == 1 and 10 or 22
        for i = 1, 40 do h[i] = base * (0.4 + r:random() * 0.8) end
        for _ = 1, 2 do
            local c = {}
            for i = 1, 40 do c[i] = (h[(i - 2) % 40 + 1] + h[i] * 2 + h[i % 40 + 1]) / 4 end
            h = c
        end
        MONTES[capa] = h
    end
    for i = 1, 60 do ESTRELLAS[i] = {r:random() * W, r:random() * (HOR - 6), 0.3 + r:random() * 0.7, r:random() < 0.2 and 1 or 0.6} end
end

-- ------------------------------------------------------------------ sonidos y musica (generados)
local SFX = {}
local function generar(dur, fn, vol)
    local sr = 22050
    local n = math.floor(dur * sr)
    local sd = love.sound.newSoundData(n, sr, 16, 1)
    for i = 0, n - 1 do
        local t = i / sr
        local v = fn(t, i / n) * (1 - i / n) * (vol or 0.3)
        sd:setSample(i, clamp(v, -1, 1))
    end
    return love.audio.newSource(sd, "static")
end
local function cuadrada(f, t) return (math.sin(2 * math.pi * f * t) >= 0) and 1 or -1 end
local function ruido() return rnd() * 2 - 1 end

local function cargarSonidos()
    SFX.beep = generar(0.15, function(t) return cuadrada(660, t) end, 0.2)
    SFX.ya = generar(0.45, function(t) return cuadrada(990, t) end, 0.2)
    SFX.caja = generar(0.12, function(t, p) return cuadrada(500 + 900 * p, t) end, 0.12)
    SFX.listo = generar(0.2, function(t, p) return cuadrada(p < 0.5 and 880 or 1320, t) end, 0.12)
    SFX.turbo = generar(0.5, function(t, p) return ruido() * 0.6 + cuadrada(200 + 400 * p, t) * 0.4 end, 0.2)
    SFX.miniturbo = generar(0.3, function(t, p) return ruido() * 0.5 + cuadrada(300 + 500 * p, t) * 0.5 end, 0.16)
    SFX.chispa = generar(0.06, function(t) return cuadrada(1400, t) end, 0.08)
    SFX.salto = generar(0.08, function(t, p) return cuadrada(300 + 300 * p, t) end, 0.08)
    SFX.golpe = generar(0.45, function(t, p) return ruido() * (1 - p) + cuadrada(120 - 60 * p, t) * 0.4 end, 0.3)
    SFX.choque = generar(0.2, ruido, 0.25)
    SFX.tope = generar(0.08, function(t) return cuadrada(140, t) end, 0.15)
    SFX.plasma = generar(0.3, function(t, p) return math.sin(2 * math.pi * (1200 - 900 * p) * t) end, 0.18)
    SFX.soltar = generar(0.15, function(t, p) return cuadrada(220 - 100 * p, t) end, 0.12)
    SFX.escudo = generar(0.35, function(t, p) return math.sin(2 * math.pi * (500 + 300 * math.sin(p * 20)) * t) end, 0.15)
    SFX.cohete = generar(0.8, function(t, p) return ruido() * 0.7 + cuadrada(80 + 40 * p, t) * 0.3 end, 0.22)
    SFX.rayo = generar(0.6, function(t, p) return ruido() * (p < 0.1 and 1 or 0.5) end, 0.3)
    SFX.vuelta = generar(0.35, function(t, p) return cuadrada(p < 0.33 and 784 or (p < 0.66 and 988 or 1175), t) end, 0.14)
    SFX.meta = generar(1.0, function(t, p)
        local n = p < 0.25 and 523 or (p < 0.5 and 659 or (p < 0.75 and 784 or 1047))
        return cuadrada(n, t)
    end, 0.15)
    SFX.mover = generar(0.04, function(t) return cuadrada(700, t) end, 0.08)
    SFX.ok = generar(0.12, function(t, p) return cuadrada(600 + 600 * p, t) end, 0.12)
    SFX.no = generar(0.15, function(t) return cuadrada(150, t) end, 0.15)
    -- motor: un ciclo exacto que se repite sin cortes
    local sr = 22050
    local per = 400
    local sd = love.sound.newSoundData(per * 8, sr, 16, 1)
    for i = 0, per * 8 - 1 do
        local ph = (i % per) / per
        local ph2 = (i % (per / 2)) / (per / 2)
        sd:setSample(i, ((ph * 2 - 1) * 0.5 + (ph2 < 0.5 and 0.25 or -0.25)) * 0.5)
    end
    SFX.motor = love.audio.newSource(sd, "static")
    SFX.motor:setLooping(true)
end

local function sonar(n, r)
    if not save.sonido then return end
    local s = SFX[n]
    if not s then return end
    if r and not r.humano then
        local j = G.jugador
        if not j or math.abs(r.dist - j.dist) > 2500 then return end
    end
    s:stop(); s:play()
end

-- canciones originales: notas por paso ("." sigue la nota, "-" silencio)
local CANCIONES = {
    {bpm = 152,
        mel = "C5 . E5 G5 . E5 C5 . D5 . F5 A5 . F5 D5 . E5 . G5 C6 . G5 E5 . D5 . B4 G4 . B4 D5 . " ..
              "C5 . E5 G5 . E5 C5 . F5 . A5 C6 . A5 F5 . G5 . F5 E5 . D5 C5 . G4 . B4 D5 . . C5 .",
        bajo = "C3 C3 G3 C3 D3 D3 A3 D3 E3 E3 B2 E3 G2 G2 D3 G2 C3 C3 G3 C3 F3 F3 C3 F3 G2 G2 D3 G2 C3 G2 C3 C3"},
    {bpm = 160,
        mel = "A4 . C5 E5 A5 . G5 E5 F5 . E5 D5 C5 . D5 E5 A4 . C5 E5 A5 . B5 C6 B5 . A5 G5 E5 . . . " ..
              "F5 . A5 C6 F5 . E5 D5 E5 . G5 B5 E5 . D5 C5 D5 . C5 B4 A4 . E4 A4 C5 . B4 . A4 . . .",
        bajo = "A2 A2 A2 G2 F2 F2 G2 G2 A2 A2 A2 G2 F2 F2 E2 E2 F2 F2 F2 G2 E2 E2 A2 A2 D3 D3 E3 E3 A2 E2 A2 A2"},
    {bpm = 144,
        mel = "G5 . D5 . B4 . D5 G5 . A5 B5 . A5 G5 E5 . D5 . G5 . B5 . A5 G5 . E5 D5 . E5 . . . " ..
              "C5 . E5 . G5 . E5 C5 . D5 E5 . F#5 . . . D5 . . . A4 . B4 C5 . B4 A4 . G4 . . .",
        bajo = "G2 G2 D3 G2 C3 C3 G2 C3 D3 D3 A2 D3 G2 G2 D3 D3 C3 C3 G2 C3 A2 A2 E3 A2 D3 D3 A2 D3 G2 D3 G2 G2"},
    -- MaximotOS: dos canciones nuevas para que no se repita tanto
    {bpm = 168,
        mel = "D5 . F#5 A5 . F#5 D5 . E5 . G5 B5 . G5 E5 . F#5 . A5 D6 . A5 F#5 . E5 . C#5 A4 . C#5 E5 . " ..
              "B4 . D5 F#5 B5 . A5 F#5 G5 . B5 D6 G5 . F#5 E5 A4 . C#5 E5 A5 . G5 E5 D5 . . . A4 . D5 .",
        bajo = "D3 D3 A2 D3 A2 A2 E3 A2 B2 B2 F#3 B2 A2 A2 E3 A2 B2 B2 F#2 B2 G2 G2 D3 G2 A2 A2 E3 A2 D3 A2 D3 D3"},
    {bpm = 138,
        mel = "E5 - E5 G5 - B5 - A5 G5 - E5 - D5 . . - E5 - E5 G5 - B5 - D6 C6 . B5 . A5 . . - " ..
              "C5 - C5 E5 - G5 - F#5 E5 - C5 - B4 . . - A4 - C5 E5 - A5 - G5 F#5 . E5 . D#5 . E5 .",
        bajo = "E2 E2 E3 E2 E2 E2 B2 E2 C2 C2 G2 C2 B1 B1 F#2 B1 A1 A1 E2 A1 C2 C2 G2 C2 B1 B1 F#2 B1 E2 B1 E2 E2"},
    {bpm = 156,
        mel = "E5 . B4 E5 G5 . F#5 E5 D5 . B4 D5 E5 . . . E5 . B4 E5 G5 . A5 B5 A5 . G5 F#5 E5 . . . " ..
              "C5 . E5 G5 C6 . B5 A5 G5 . E5 G5 F#5 . . . B4 . D5 F#5 B5 . A5 G5 F#5 . E5 D#5 E5 . . .",
        bajo = "E2 E2 E3 E2 D2 D2 D3 D2 E2 E2 E3 E2 D2 D2 B1 B1 C2 C2 C3 C2 G2 G2 G3 G2 A2 A2 A3 A2 B1 B1 B2 B1"},
}
local NOTAS = {C = 0, D = 2, E = 4, F = 5, G = 7, A = 9, B = 11}
local function midi(tok)
    local alt, resto = 0, tok:sub(2)
    if resto:sub(1, 1) == "#" then alt = 1; resto = resto:sub(2) end
    return 12 * (tonumber(resto) + 1) + NOTAS[tok:sub(1, 1)] + alt
end
local function frecuencia(m) return 440 * 2 ^ ((m - 69) / 12) end

local cacheMusica = {}
local function crearCancion(num, transp)
    local clave = num .. ":" .. transp
    if cacheMusica[clave] then return cacheMusica[clave] end
    local c = CANCIONES[num]
    local mel, baj = {}, {}
    for w in c.mel:gmatch("%S+") do mel[#mel + 1] = w end
    for w in c.bajo:gmatch("%S+") do baj[#baj + 1] = w end
    local sr = 16000
    local porPaso = math.floor(60 / c.bpm / 4 * sr)
    local n = porPaso * #mel
    local sd = love.sound.newSoundData(n, sr, 16, 1)
    local fm, ini = {}, {}
    local f, inicio = 0, 1
    for k, tok in ipairs(mel) do
        if tok == "-" then f = 0; inicio = k
        elseif tok ~= "." then f = frecuencia(midi(tok) + transp); inicio = k end
        fm[k], ini[k] = f, inicio
    end
    local fb = {}
    for k, tok in ipairs(baj) do fb[k] = (tok == "." or tok == "-") and (fb[k - 1] or 0) or frecuencia(midi(tok) + transp) end
    local f1, f2 = 0, 0
    local exp, sin = math.exp, math.sin
    for i = 0, n - 1 do
        local k = math.floor(i / porPaso) + 1
        local dentro = i - (k - 1) * porPaso
        local tp = dentro / sr
        local v = 0
        if fm[k] > 0 then
            f1 = (f1 + fm[k] / sr) % 1
            local tn = ((k - ini[k]) * porPaso + dentro) / sr
            v = v + (f1 < 0.3 and 0.15 or -0.15) * math.max(0.35, 1 - tn * 2.5)
        end
        local fbk = fb[math.floor((k - 1) / 2) % #fb + 1]
        if fbk > 0 then f2 = (f2 + fbk / sr) % 1; v = v + (math.abs(f2 * 4 - 2) - 1) * 0.2 end
        local pk = (k - 1) % 16
        if pk % 4 == 0 then v = v + sin(2 * math.pi * (50 + 120 * exp(-tp * 40)) * tp) * exp(-tp * 14) * 0.35 end
        if pk == 4 or pk == 12 then v = v + ruido() * exp(-tp * 22) * 0.14 end
        if pk % 2 == 1 then v = v + ruido() * exp(-tp * 80) * 0.05 end
        sd:setSample(i, clamp(v, -1, 1))
    end
    local src = love.audio.newSource(sd, "static")
    src:setLooping(true)
    cacheMusica[clave] = src
    return src
end

local function tocarMusica(num, transp)
    local src = crearCancion(num, transp or 0)
    if G.musica == src then
        if save.musica and not src:isPlaying() then src:play() end
        return
    end
    if G.musica then G.musica:stop() end
    G.musica = src
    src:setVolume(0.45)
    if save.musica then src:play() end
end

-- ------------------------------------------------------------------ guardado
local function serializar(v)
    if type(v) == "table" then
        local p = {}
        for k, x in pairs(v) do
            local kk = type(k) == "number" and ("[" .. k .. "]") or ("[" .. string.format("%q", k) .. "]")
            p[#p + 1] = kk .. "=" .. serializar(x)
        end
        return "{" .. table.concat(p, ",") .. "}"
    elseif type(v) == "string" then return string.format("%q", v) end
    return tostring(v)
end
local function guardar() love.filesystem.write("guardado.lua", "return " .. serializar(save)) end
local function cargarGuardado()
    local ok, d = pcall(function()
        local ch = love.filesystem.load("guardado.lua")
        return ch and ch()
    end)
    save = (ok and type(d) == "table") and d or {}
    if save.sonido == nil then save.sonido = true end
    if save.musica == nil then save.musica = true end
    if save.auto == nil then save.auto = false end
    save.copas = save.copas or {{0, 0, 0}, {0, 0, 0}}
    save.copas[3] = save.copas[3] or {0, 0, 0}   -- MaximotOS: COPA ESTELAR
    save.rec = save.rec or {}
    save.piloto = save.piloto or 1
end

local function mejorTrofeo(copa) local m = 0; for d = 1, 3 do m = math.max(m, save.copas[copa][d] or 0) end; return m end
-- local function copaAbierta(c) return c == 1 or mejorTrofeo(1) >= 1 end
-- local function pistaAbierta(i) return i <= 4 or copaAbierta(2) end
-- MaximotOS: cada copa se abre con un trofeo en la copa anterior
local function copaAbierta(c) return c == 1 or mejorTrofeo(c - 1) >= 1 end
local function pistaAbierta(i)
    if PISTAS_DEF[i] and PISTAS_DEF[i].todas then
        for c = 1, #COPAS do if mejorTrofeo(c) < 1 then return false end end
        return true
    end
    if PISTAS_DEF[i] and PISTAS_DEF[i].partes then return copaAbierta(PISTAS_DEF[i].copa or 1) end
    return copaAbierta(math.ceil(i / 4))
end
local function pilotoAbierto(i)
    local req = PILOTOS[i].req
    return not req or mejorTrofeo(req) >= 3
end

-- ------------------------------------------------------------------ dibujo de la pista en 3D
local function mezclar(c, n, f) return c[1] + (n[1] - c[1]) * f, c[2] + (n[2] - c[2]) * f, c[3] + (n[3] - c[3]) * f end

local function dibujarMontes(c, alturas, desp, base)
    color(c)
    local n = #alturas
    local paso = (2 * W) / n
    local off = desp % (2 * W)
    for i = 1, n do
        local h1, h2 = alturas[i], alturas[i % n + 1]
        for rep = 0, 1 do
            local xx = (i - 1) * paso - off + rep * 2 * W
            if xx + paso >= 0 and xx <= W then
                lg.polygon("fill", xx, base, xx, base - h1, xx + paso, base - h2, xx + paso, base)
            end
        end
    end
end

local function dibujarCielo(tema, cx)
    local a, b = tema.cielo[1], tema.cielo[2]
    local bandas = 12
    local alto = (HOR + 12) / bandas
    for i = 0, bandas - 1 do
        local t = i / (bandas - 1)
        lg.setColor(lerp(a[1], b[1], t), lerp(a[2], b[2], t), lerp(a[3], b[3], t))
        lg.rectangle("fill", 0, i * alto, W, alto + 0.5)
    end
    if tema.estrellas then
        for _, e in ipairs(ESTRELLAS) do
            lg.setColor(1, 1, 1, e[3] * (0.7 + 0.3 * math.sin(G.reloj * 3 + e[1])))
            lg.rectangle("fill", (e[1] - cx * 0.15) % W, e[2], e[4], e[4])
        end
    end
    if tema.sol then
        local x = (150 - cx * 0.25) % (W + 80) - 40
        color(tema.sol, 0.35); lg.circle("fill", x, tema.solY or 34, (tema.solR or 11) + 3)
        color(tema.sol); lg.circle("fill", x, tema.solY or 34, tema.solR or 11)
    end
    if tema.monte2 then dibujarMontes(tema.monte2, MONTES[2], cx * 0.45, HOR + 1) end
    if tema.monte1 then dibujarMontes(tema.monte1, MONTES[1], cx, HOR + 1) end
    -- el piso de fondo (por si la pista no tapa todo)
    lg.setColor(mezclar(tema.pasto[1], tema.niebla, 0.8))
    lg.rectangle("fill", 0, HOR, W, H - HOR)
end

local function dibujarTramo(s, idx, x1, y1, w1, x2, y2, w2, f, tema)
    local alt = math.floor((idx - 1) / 3) % 2 + 1
    local nb = tema.niebla
    lg.setColor(mezclar(tema.pasto[alt], nb, f))
    lg.rectangle("fill", 0, y2, W, y1 - y2)
    if tema.lava and alt == 1 then
        lg.setColor(mezclar({0.9, 0.35, 0.1}, nb, f))
        local r1, r2 = w1 * 1.7, w2 * 1.7
        lg.polygon("fill", x1 - r1 * 1.25, y1, x1 - r1, y1, x2 - r2, y2, x2 - r2 * 1.25, y2)
        lg.polygon("fill", x1 + r1, y1, x1 + r1 * 1.25, y1, x2 + r2 * 1.25, y2, x2 + r2, y2)
    end
    local r1, r2 = w1 * 1.14, w2 * 1.14
    lg.setColor(mezclar(tema.borde[alt], nb, f))
    if tema.bordeArcoiris then lg.setColor(mezclar({arcoiris(idx * 0.08)}, nb, f)) end
    lg.polygon("fill", x1 - r1, y1, x1 + r1, y1, x2 + r2, y2, x2 - r2, y2)
    lg.setColor(mezclar(tema.ruta[alt], nb, f))
    lg.polygon("fill", x1 - w1, y1, x1 + w1, y1, x2 + w2, y2, x2 - w2, y2)
    if s.meta then
        local cols = 10
        for k = 0, cols - 1 do
            if (k + s.meta) % 2 == 0 then lg.setColor(mezclar(C.blanco, nb, f)) else lg.setColor(mezclar(C.negro, nb, f)) end
            local a1, b1 = x1 - w1 + 2 * w1 * k / cols, x1 - w1 + 2 * w1 * (k + 1) / cols
            local a2, b2 = x2 - w2 + 2 * w2 * k / cols, x2 - w2 + 2 * w2 * (k + 1) / cols
            lg.polygon("fill", a1, y1, b1, y1, b2, y2, a2, y2)
        end
    elseif alt == 1 and tema.lineas then
        lg.setColor(mezclar(tema.linea, nb, f))
        local l1, l2 = w1 / 45, w2 / 45
        for k = 1, 2 do
            local c1 = x1 - w1 + 2 * w1 * k / 3
            local c2 = x2 - w2 + 2 * w2 * k / 3
            lg.polygon("fill", c1 - l1, y1, c1 + l1, y1, c2 + l2, y2, c2 - l2, y2)
        end
    end
end

local function dibujarSprite(img, sx, sy, ss, clip, alfa, rot, flip)
    local w, h = img:getWidth() * ss, img:getHeight() * ss
    if sy - h > clip or sx + w < 0 or sx - w > W or ss <= 0 then return end
    local corta = sy > clip
    if corta then lg.setScissor(0, 0, math.floor(W * RES + 0.5), math.max(0, math.floor(clip * RES))) end
    lg.setColor(1, 1, 1, alfa or 1)
    lg.draw(img, sx, sy, rot or 0, ss * (flip or 1), ss, img:getWidth() / 2, img:getHeight())
    if corta then lg.setScissor() end
end

local function nivelCarga(c) return c >= 2.6 and 3 or (c >= 1.5 and 2 or (c >= 0.7 and 1 or 0)) end
local COL_CARGA = {C.cian, C.naranja, C.morado}

local function dibujarKart(r, sx, sy, ss, clip, alfa)
    local frame = 1
    local g = r.ctrl.giro or 0
    if r.derrape ~= 0 then frame = r.derrape < 0 and 2 or 3
    elseif g < -0.3 then frame = 2 elseif g > 0.3 then frame = 3 end
    local rot = 0
    if r.giroGolpe > 0 then
        rot = r.giroGolpe * 14
        frame = (math.floor(r.giroGolpe * 12) % 2) + 2
    elseif r.derrape ~= 0 then rot = r.derrape * 0.1 end
    local img = S.kart[r.pi][frame]
    local salto = r.salto > 0 and math.sin(r.salto / 0.2 * math.pi) * ss * 4 or 0
    if r.humano and math.abs(r.x) > 1 and r.v > 1500 then salto = salto + rnd() * ss * 0.8 end
    if sy - 14 * ss > clip then return end
    lg.setColor(0, 0, 0, 0.3 * (alfa or 1))
    lg.ellipse("fill", sx, sy, 11 * ss, 2.2 * ss)
    local a = alfa or 1
    if r.mareo > 0 and math.floor(G.reloj * 20) % 2 == 0 then a = a * 0.4 end
    -- fuego del turbo
    if r.turbo > 0 or r.cohete > 0 then
        local largo = (r.cohete > 0 and 8 or 5) * ss * (0.8 + rnd() * 0.4)
        for _, dx in ipairs({-4, 4}) do
            lg.setColor(1, 0.55, 0.1, 0.9 * a)
            lg.polygon("fill", sx + (dx - 2) * ss, sy - 2 * ss - salto, sx + (dx + 2) * ss, sy - 2 * ss - salto, sx + dx * ss, sy - 2 * ss + largo - salto)
            lg.setColor(1, 0.95, 0.4, a)
            lg.polygon("fill", sx + (dx - 1) * ss, sy - 2 * ss - salto, sx + (dx + 1) * ss, sy - 2 * ss - salto, sx + dx * ss, sy - 2 * ss + largo * 0.55 - salto)
        end
    end
    dibujarSprite(img, sx, sy - salto, ss, clip, a, rot)
    -- chispas del derrape
    if r.derrape ~= 0 then
        local nv = nivelCarga(r.carga)
        local c = nv > 0 and COL_CARGA[nv] or C.blanco
        for _ = 1, (nv > 0 and 5 or 2) do
            for _, dx in ipairs({-9, 9}) do
                lg.setColor(c[1], c[2], c[3], a)
                local px = sx + (dx + rnd(-2, 2)) * ss
                local py = sy - rnd() * 3 * ss
                lg.rectangle("fill", px, py, ss * (nv > 0 and 1.2 or 0.7), ss * (nv > 0 and 1.2 or 0.7))
            end
        end
    end
    -- MaximotOS: brillo arcoiris de la SUPER ESTRELLA
    if (r.estrella or 0) > 0 then
        lg.setColor(arcoiris(G.reloj * 4)); local cr = {lg.getColor()}
        lg.setColor(cr[1], cr[2], cr[3], 0.35 * a)
        lg.circle("fill", sx, sy - 6 * ss - salto, 15 * ss)
        lg.setColor(cr[1], cr[2], cr[3], 0.9 * a)
        lg.setLineWidth(math.max(0.5, ss * 0.8)); lg.circle("line", sx, sy - 6 * ss - salto, 15 * ss); lg.setLineWidth(1)
    end
    if r.escudo > 0 then
        local pul = 0.6 + 0.4 * math.sin(G.reloj * 10)
        lg.setColor(0.4, 0.9, 1, 0.8 * pul * a)
        lg.setLineWidth(math.max(0.5, ss * 0.8))
        lg.circle("line", sx, sy - 6 * ss - salto, 14 * ss)
        lg.setColor(0.4, 0.9, 1, 0.15 * a)
        lg.circle("fill", sx, sy - 6 * ss - salto, 14 * ss)
        lg.setLineWidth(1)
    end
end

local function dibujarCosa(o, s, alfa)
    local mW = W / 2
    local pz = (o.z % SEG) / SEG
    local sc = lerp(s.sc1, s.sc2, pz)
    local sx = lerp(s.x1, s.x2, pz) + sc * o.x * ANCHO * mW
    local sy = lerp(s.yp1, s.yp2, pz)
    local ss = sc * mW * U * (o.esc or 1)
    if o.tipo == "kart" then
        dibujarKart(o, sx, sy, ss, o.humano and H or s.clip, o.humano and 1 or alfa)
    elseif o.tipo == "caja" then
        if o.t <= 0 then
            local r, g, b = arcoiris(G.reloj * 0.6 + o.x)
            local bote = (2 + math.sin(G.reloj * 4 + o.x * 3)) * ss
            lg.setColor(0, 0, 0, 0.25 * alfa); lg.ellipse("fill", sx, sy, 5 * ss, 1.5 * ss)
            local img = S.caja
            if sy - bote - img:getHeight() * ss <= s.clip then
                lg.setColor(r, g, b, alfa)
                lg.draw(img, sx, sy - bote, math.sin(G.reloj * 2 + o.x) * 0.2, ss, ss, img:getWidth() / 2, img:getHeight())
            end
        end
    elseif o.tipo == "aceite" then
        dibujarSprite(S.aceite, sx, sy, ss, s.clip, alfa)
    elseif o.tipo == "plasma" then
        local p = 1 + 0.2 * math.sin(G.reloj * 30)
        lg.setColor(0.4, 0.9, 1, 0.3 * alfa); lg.circle("fill", sx, sy - 5 * ss, 6 * ss * p)
        dibujarSprite(S.plasma, sx, sy - 1.5 * ss, ss * p, s.clip, alfa)
    end
end

local cuadro = 0
local function dibujarRuta(P, camZ, camX, camY, cosas)
    cuadro = cuadro + 1
    local segs, N, tema = P.segs, P.n, P.tema
    local base = segIdx(P, camZ)
    local pct = (camZ % SEG) / SEG
    local dx = -(segs[base].curva * pct)
    local x = 0
    local maxy = H
    local cX = camX * ANCHO
    local mW, mH = W / 2, H / 2
    for n = 0, VISTA - 1 do
        local idx = (base - 1 + n) % N + 1
        local s = segs[idx]
        local cz = camZ - ((idx < base) and P.largo or 0)
        local tz1, tz2 = s.z1 - cz, s.z2 - cz
        local sc1, sc2 = PROF / math.max(tz1, 1), PROF / math.max(tz2, 1)
        local x1 = mW + sc1 * (x - cX) * mW
        local x2 = mW + sc2 * (x + dx - cX) * mW
        local y1 = HOR - sc1 * (s.y1 - camY) * mH
        local y2 = HOR - sc2 * (s.y2 - camY) * mH
        local w1, w2 = sc1 * ANCHO * mW, sc2 * ANCHO * mW
        s.x1, s.yp1, s.w1, s.sc1 = x1, y1, w1, sc1
        s.x2, s.yp2, s.w2, s.sc2 = x2, y2, w2, sc2
        s.clip, s.vis, s.nc = maxy, cuadro, 0
        x = x + dx
        dx = dx + s.curva
        if tz1 > 1 and y2 < y1 and y2 < maxy then
            local f = math.min(1, (n / VISTA) ^ 1.6 * 0.95)
            dibujarTramo(s, idx, x1, y1, w1, x2, y2, w2, f, s.tema or tema)
            maxy = y2
        end
    end
    -- karts, cajas y objetos a su tramo
    for _, o in ipairs(cosas) do
        local s = segs[segIdx(P, o.z)]
        if s.vis == cuadro then
            s.nc = s.nc + 1
            s.cosas[s.nc] = o
        end
    end
    for n = VISTA - 1, 1, -1 do
        local s = segs[(base - 1 + n) % N + 1]
        local alfa = clamp((VISTA - n) / 14, 0, 1)
        for _, sp in ipairs(s.sprites) do
            local ss = s.sc1 * mW * U * sp.d.esc
            dibujarSprite(sp.d.img, s.x1 + s.sc1 * sp.x * ANCHO * mW, s.yp1, ss, s.clip, alfa)
        end
        local c = s.cosas
        for i = 2, s.nc do  -- los mas lejanos primero
            local v = c[i]
            local j = i - 1
            while j >= 1 and c[j].z < v.z do c[j + 1] = c[j]; j = j - 1 end
            c[j + 1] = v
        end
        for k = 1, s.nc do dibujarCosa(c[k], s, alfa) end
    end
    lg.setColor(1, 1, 1)
end

-- ------------------------------------------------------------------ fisica, objetos y rivales
local DIF = {
    -- antes (Maximo dijo que estaba muy facil):
    -- {nombre = "FACIL", ia = 0.86, goma = 0.04, col = C.verde},
    -- {nombre = "NORMAL", ia = 0.935, goma = 0.06, col = C.amarillo},
    -- {nombre = "DIFICIL", ia = 0.99, goma = 0.08, col = C.rojo},
    {nombre = "FACIL", ia = 0.91, goma = 0.06, col = C.verde},
    {nombre = "NORMAL", ia = 0.97, goma = 0.09, col = C.amarillo},
    {nombre = "DIFICIL", ia = 1.02, goma = 0.12, col = C.rojo},
}
local PESOS = {
    {{"turbo", 3}, {"aceite", 5}, {"plasma", 3}, {"escudo", 3}},
    {{"turbo", 4}, {"aceite", 3}, {"plasma", 4}, {"escudo", 2}, {"turbo3", 1}},
    {{"turbo", 4}, {"aceite", 1}, {"plasma", 3}, {"escudo", 2}, {"turbo3", 3}, {"cohete", 1}},
    -- {{"turbo", 3}, {"plasma", 2}, {"escudo", 1}, {"turbo3", 4}, {"cohete", 3}, {"tormenta", 1}},
    -- {{"turbo", 2}, {"plasma", 1}, {"turbo3", 4}, {"cohete", 5}, {"tormenta", 2}},
    {{"turbo", 3}, {"plasma", 2}, {"escudo", 1}, {"turbo3", 4}, {"cohete", 3}, {"tormenta", 1}, {"estrella", 2}},
    {{"turbo", 2}, {"plasma", 1}, {"turbo3", 4}, {"cohete", 4}, {"tormenta", 2}, {"estrella", 3}},
}
local PUNTOS = {15, 12, 10, 8, 6, 4, 2, 1}
local SUFIJO = {"RO", "DO", "RO", "TO", "TO", "TO", "MO", "VO"}

local function aviso(msg, col, t) G.msg, G.msgCol, G.msgT = msg, col or C.amarillo, t or 1.6 end

local function golpear(r, tipo)
    if r.cohete > 0 or r.fin then return false end
    if (r.estrella or 0) > 0 then return false end   -- MaximotOS: con la SUPER ESTRELLA no te pegan
    if r.escudo > 0 then
        r.escudo = 0
        sonar("escudo", r)
        return false
    end
    if tipo == "mareo" then r.mareo = 1.6
    else r.giroGolpe = 1.1; r.v = r.v * 0.45 end
    r.derrape, r.carga, r.turbo = 0, 0, 0
    if r.humano then G.temblor = 0.3; sonar("golpe") end
    r.golpes = (r.golpes or 0) + 1
    return true
end

local function tirarObjeto(r)
    local pos = r.pos or 8
    local tier = pos == 1 and 1 or (pos <= 3 and 2 or (pos <= 5 and 3 or (pos <= 7 and 4 or 5)))
    local suerte = r.pil.obj
    if suerte >= 4 and rnd() < 0.3 * (suerte - 3) then tier = math.min(5, tier + 1)
    elseif suerte <= 1 and rnd() < 0.25 then tier = math.max(1, tier - 1) end
    local lista = PESOS[tier]
    local total = 0
    for _, e in ipairs(lista) do total = total + e[2] end
    local x = rnd() * total
    for _, e in ipairs(lista) do
        x = x - e[2]
        if x <= 0 then return e[1] end
    end
    return lista[1][1]
end

local function usarObjeto(r)
    local o = r.obj
    if not o or r.ruleta > 0 or r.giroGolpe > 0 then return end
    if o == "turbo" then r.turbo = math.max(r.turbo, 1.2); sonar("turbo", r)
    elseif o == "aceite" then
        G.objs[#G.objs + 1] = {tipo = "aceite", dist = r.dist - 350, x = r.x, vida = 30, esc = 1.5, z = 0}
        sonar("soltar", r)
    elseif o == "plasma" then
        G.objs[#G.objs + 1] = {tipo = "plasma", dist = r.dist + 380, x = r.x, v = math.max(r.v, VMAX * 0.5) + VMAX * 0.7,
            vida = 3.2, dueno = r, esc = 1.2, z = 0}
        sonar("plasma", r)
    elseif o == "escudo" then r.escudo = 9; sonar("escudo", r)
    elseif o == "cohete" then r.cohete = 3.2; r.derrape = 0; sonar("cohete", r)
    elseif o == "estrella" then r.estrella = 6; r.turbo = math.max(r.turbo, 6); sonar("turbo", r); sonar("escudo", r)
    elseif o == "tormenta" then
        for _, q in ipairs(G.corredores) do
            if q ~= r and q.dist > r.dist then golpear(q, "mareo") end
        end
        G.rayo = 0.35
        sonar("rayo")
    end
    r.usados = (r.usados or 0) + 1
    r.cant = r.cant - 1
    if r.cant <= 0 then r.obj = nil; r.cant = 0 end
    r.tObj = 0
end

local function cerebroIA(r, dt, P)
    local c = r.ctrl
    local i0 = segIdx(P, r.z)
    local cur, curMax = 0, 0
    for k = 2, 20, 3 do
        local cv = P.segs[(i0 - 1 + k) % P.n + 1].curva
        cur = cur + cv
        if math.abs(cv) > math.abs(curMax) then curMax = cv end
    end
    cur = cur / 7
    r.lineaT = (r.lineaT or 0) - dt
    if r.lineaT <= 0 then r.lineaT = 1.5 + rnd() * 2.5; r.linea = (rnd() - 0.5) * 0.7 end
    local obj = clamp(cur * 0.13, -0.6, 0.6) + r.linea
    for _, q in ipairs(G.corredores) do
        if q ~= r then
            local d = q.dist - r.dist
            if d > 0 and d < 900 and math.abs(q.x - obj) < 0.3 then obj = obj + (obj >= q.x and 0.35 or -0.35) end
        end
    end
    for _, o in ipairs(G.objs) do
        if o.tipo == "aceite" then
            local d = o.dist - r.dist
            if d > 0 and d < 1600 and math.abs(o.x - obj) < 0.3 then obj = obj + (obj >= o.x and 0.4 or -0.4) end
        end
    end
    -- MaximotOS: los rivales esquivan los obstaculos (casi siempre)
    for _, o in ipairs(P.obst or {}) do
        local d = o.z - r.z
        if d < -P.largo / 2 then d = d + P.largo end
        if d > 0 and d < 1800 and math.abs(o.x - obj) < 0.3 then obj = obj + (obj >= o.x and 0.4 or -0.4) end
    end
    obj = clamp(obj, -0.85, 0.85)
    local pct = r.v / VMAX
    local s = P.segs[i0]
    local man = 0.85 + 0.08 * r.pil.man
    local ff = (2 * pct * pct * s.curva * CENTRIF) / (GIRO * man * math.max(0.2, math.min(1, pct * 1.6)))
    c.giro = clamp((obj - r.x) * 3 + ff, -1, 1)
    c.acel, c.freno, c.derrape = true, false, false
    if math.abs(curMax) >= 6 and pct > 0.88 then c.acel = false end
    -- en las curvas los rivales ganan turbos (como si derraparan)
    -- if math.abs(s.curva) >= 3 and (G.dif or 2) >= 2 then
    if math.abs(s.curva) >= 3 then  -- MaximotOS: en FACIL tambien derrapan, y mas seguido en los otros
        r.iaCarga = (r.iaCarga or 0) + dt
        -- if r.iaCarga > ((G.dif == 3) and 1.8 or 2.8) then r.iaCarga = 0; r.turbo = math.max(r.turbo, 0.6) end
        if r.iaCarga > (({3.2, 2.0, 1.3})[G.dif or 2]) then r.iaCarga = 0; r.turbo = math.max(r.turbo, 0.7) end
    end
    if r.obj and r.ruleta <= 0 then
        r.tObj = (r.tObj or 0) + dt
        r.tUso = (r.tUso or 1) - dt
        if r.tUso <= 0 then
            r.tUso = 0.4 + rnd() * 1.2
            local o = r.obj
            local usar = false
            if o == "turbo" or o == "escudo" or o == "cohete" or o == "tormenta" then usar = rnd() < 0.5
            elseif o == "plasma" then
                usar = r.tObj > 8
                for _, q in ipairs(G.corredores) do
                    local d = q.dist - r.dist
                    if q ~= r and d > 0 and d < 3500 and math.abs(q.x - r.x) < 0.4 then usar = true end
                end
            elseif o == "aceite" then
                usar = r.tObj > 10
                for _, q in ipairs(G.corredores) do
                    local d = r.dist - q.dist
                    if q ~= r and d > 0 and d < 2000 then usar = true end
                end
            end
            if usar then usarObjeto(r) end
        end
    end
    return c
end

local function leerControles(r, dt)
    local c = r.ctrl
    local kb = love.keyboard.isDown
    local gx, a, b, dz = 0, false, false, false
    for _, js in ipairs(love.joystick.getJoysticks()) do
        if js:isGamepad() then
            local ax = js:getGamepadAxis("leftx")
            if math.abs(ax) > 0.25 then gx = ax end
            if js:isGamepadDown("dpleft") then gx = -1 elseif js:isGamepadDown("dpright") then gx = 1 end
            a = a or js:isGamepadDown("a")
            b = b or js:isGamepadDown("b")
            dz = dz or js:isGamepadDown("rightshoulder", "y") or js:getGamepadAxis("triggerright") > 0.5
        end
    end
    if kb("left", "a") then gx = -1 elseif kb("right", "d") then gx = 1 end
    c.giro = c.giro + (gx - c.giro) * math.min(1, dt * 12)
    if math.abs(gx) < 0.01 and math.abs(c.giro) < 0.05 then c.giro = 0 end
    c.freno = b or kb("s", "down", "x")
    c.acel = (a or kb("w", "up", "z", "j") or save.auto) and not c.freno
    c.derrape = dz or kb("space", "lshift", "rshift", "k")
    return c
end

local function fisica(r, c, dt, P)
    local pil = r.pil
    local s = P.segs[segIdx(P, r.z)]
    local vtop = VMAX * (0.94 + 0.03 * pil.vel) * r.skill
    if r.turbo > 0 then vtop = vtop * 1.28; r.turbo = r.turbo - dt end
    if r.cohete > 0 then vtop = VMAX * 1.45; r.cohete = r.cohete - dt end
    if r.mareo > 0 then vtop = vtop * 0.55; r.mareo = r.mareo - dt end
    if r.escudo > 0 then r.escudo = r.escudo - dt end
    if (r.estrella or 0) > 0 then r.estrella = r.estrella - dt; vtop = vtop * 1.08 end
    if r.salto > 0 then r.salto = r.salto - dt end
    local acc = VMAX * (0.28 + 0.07 * pil.acel)
    local pct = r.v / VMAX
    local fuera = math.abs(r.x) > 1
    if r.giroGolpe > 0 then
        r.giroGolpe = r.giroGolpe - dt
        r.v = math.max(0, r.v - r.v * 2.2 * dt)
    else
        if r.cohete > 0 then
            -- el cohete maneja solo por el centro
            c.giro = clamp(-r.x * 2 + (2 * pct * pct * s.curva * CENTRIF) / GIRO, -1, 1)
            c.acel = true
        end
        if r.derrape == 0 then
            if c.derrape and math.abs(c.giro) > 0.35 and pct > 0.45 and not fuera and r.cohete <= 0 then
                r.derrape = c.giro > 0 and 1 or -1
                r.carga, r.salto = 0, 0.2
                if r.humano then sonar("salto") end
            end
        else
            if not c.derrape or pct < 0.35 or fuera then
                local nv = nivelCarga(r.carga)
                if nv > 0 then
                    r.turbo = math.max(r.turbo, ({0.5, 0.95, 1.5})[nv])
                    r.miniturbos = (r.miniturbos or 0) + 1
                    if r.humano then sonar("miniturbo") end
                end
                r.derrape, r.carga = 0, 0
            else
                local antes = nivelCarga(r.carga)
                r.carga = r.carga + dt * ((c.giro * r.derrape > 0.3) and 1.5 or 1)
                if r.humano and nivelCarga(r.carga) > antes then sonar("chispa") end
            end
        end
        local g = c.giro
        if r.derrape ~= 0 then g = r.derrape * 0.7 + c.giro * 0.5 end
        local man = 0.85 + 0.08 * pil.man
        r.x = r.x + g * dt * GIRO * man * math.min(1, pct * 1.6)
        if c.acel then r.v = r.v + acc * dt * (1.15 - 0.6 * clamp(r.v / vtop, 0, 1))
        elseif c.freno then r.v = r.v - VMAX * 1.3 * dt
        else r.v = r.v - VMAX * 0.3 * dt end
        if (r.turbo > 0 or r.cohete > 0) and r.v < vtop then r.v = math.min(vtop, r.v + VMAX * 1.5 * dt) end
    end
    r.x = r.x - dt * 2 * pct * pct * s.curva * CENTRIF * (r.derrape ~= 0 and 0.75 or 1)
    if fuera and r.turbo <= 0 and r.cohete <= 0 and r.v > VMAX * 0.42 then r.v = r.v - VMAX * 1.4 * dt end
    if r.v > vtop then r.v = math.max(vtop, r.v - VMAX * 1.2 * dt) end
    r.v = math.max(0, r.v)
    -- choque con arboles, rocas y postes
    if math.abs(r.x) > 1.05 then
        for paso = 0, 1 do
            local sp = P.segs[segIdx(P, r.z - paso * SEG)]
            for _, d in ipairs(sp.sprites) do
                if math.abs(r.x - d.x) < d.d.ancho + 0.1 then
                    if r.v > VMAX * 0.15 and r.humano then sonar("choque"); G.temblor = 0.2 end
                    r.v = math.min(r.v, VMAX * 0.12)
                    r.x = r.x - (r.x > 0 and 0.15 or -0.15)
                    break
                end
            end
        end
    end
    r.x = clamp(r.x, -2.6, 2.6)
    r.dist = r.dist + r.v * dt
    r.z = r.dist % P.largo
end

local function choques(lista)
    for i = 1, #lista do
        local a = lista[i]
        for j = i + 1, #lista do
            local b = lista[j]
            local d = b.dist - a.dist
            if math.abs(d) < 320 and math.abs(a.x - b.x) < 0.26 then
                local atras, adelante = a, b
                if d < 0 then atras, adelante = b, a end
                if atras.cohete > 0 and adelante.cohete <= 0 then golpear(adelante, "giro")
                elseif adelante.cohete <= 0 and atras.v > adelante.v then atras.v = adelante.v * 0.95 end
                local pa, pb = a.pil.peso, b.pil.peso
                local dir = (a.x < b.x) and -1 or 1
                a.x = a.x + dir * 0.12 * pb / (pa + pb)
                b.x = b.x - dir * 0.12 * pa / (pa + pb)
                if (a.humano or b.humano) and (G.topeT or 0) <= 0 then sonar("tope"); G.topeT = 0.3 end
            end
        end
    end
end

local function ordenar()
    table.sort(G.orden, function(a, b)
        if a.fin and b.fin then return a.fin < b.fin end
        if a.fin then return true end
        if b.fin then return false end
        return a.dist > b.dist
    end)
    for i, r in ipairs(G.orden) do r.pos = i end
end

local function nuevaCarrera(pistaIdx)
    local P = PISTAS[pistaIdx]
    G.pista, G.pistaIdx = P, pistaIdx
    G.objs = {}
    for _, c in ipairs(P.cajas) do c.t = 0 end
    local orden = {}
    -- if G.modo == "crono" then orden = {G.piloto}
    if G.modo == "crono" or G.modo == "explorar" then orden = {G.piloto}   -- MaximotOS: explorar es solito
    elseif G.gp and G.gp.carrera > 1 then
        for i = 1, #PILOTOS do orden[i] = i end
        table.sort(orden, function(a, b)
            local pa, pb = G.gp.puntos[a], G.gp.puntos[b]
            if pa ~= pb then return pa < pb end
            return a > b
        end)
    else
        for i = 1, #PILOTOS do if i ~= G.piloto then orden[#orden + 1] = i end end
        for i = #orden, 2, -1 do local j = rnd(i); orden[i], orden[j] = orden[j], orden[i] end
        orden[#orden + 1] = G.piloto
    end
    G.corredores = {}
    local d = DIF[G.dif or 2]
    for k, pi in ipairs(orden) do
        local r = {tipo = "kart", pil = PILOTOS[pi], pi = pi, humano = (pi == G.piloto),
            x = (k % 2 == 1) and -0.4 or 0.4, dist = -150 - (k - 1) * 260, v = 0, derrape = 0, carga = 0,
            turbo = 0, cohete = 0, mareo = 0, escudo = 0, giroGolpe = 0, salto = 0, ruleta = 0, cant = 0,
            vueltas = -1, inicioVuelta = 0, ctrl = {giro = 0}, skill = 1, linea = 0, esc = 1}
        r.z = r.dist % P.largo
        if r.humano then G.jugador = r
        else r.base = d.ia * (0.96 + 0.04 * rnd()); r.skill = r.base end
        G.corredores[k] = r
    end
    if #G.corredores > 1 then
        local rival = G.corredores[rnd(#G.corredores - 1)]
        if not rival.humano then rival.base = rival.base + 0.02 end
    end
    if G.modo == "crono" then G.jugador.obj, G.jugador.cant = "turbo", 3 end
    -- MaximotOS: un viaje es 1 vuelta (son 4 pistas); explorar nunca se acaba
    G.vueltasCarrera = P.explorar and math.huge or (P.viaje and 1 or VUELTAS)
    G.parteActual = 1
    G.orden = {}
    for i, r in ipairs(G.corredores) do G.orden[i] = r end
    ordenar()
    G.cuenta, G.t, G.finT, G.goT = 3.99, 0, nil, 0
    G.cieloX, G.temblor, G.rayo, G.msgT = 0, 0, 0, 0
    G.acelAntes = nil
    G.lugarFin = 0
    G.estado = "carrera"
    -- tocarMusica(P.musica, 0)
    -- MaximotOS: cada carrera toca una cancion distinta a la anterior, y en otro tono
    local cand = {}
    for i = 1, #CANCIONES do if i ~= G.ultCancion then cand[#cand + 1] = i end end
    G.ultCancion = cand[rnd(#cand)]
    local TONOS = {0, 2, -2, 3, -3, 5}
    tocarMusica(G.ultCancion, TONOS[rnd(#TONOS)])
    sonar("beep")
end

local function terminarCarrera()
    local P = G.pista
    local res = {}
    for _, r in ipairs(G.orden) do
        local t = r.fin
        if not t then t = G.t + ((G.vueltasCarrera or VUELTAS) * P.largo - r.dist) / math.max(r.v, VMAX * 0.6) end
        res[#res + 1] = {r = r, t = t}
    end
    table.sort(res, function(a, b) return a.t < b.t end)
    G.res = res
    G.nuevoRecord, G.nuevaVuelta = false, false
    local j = G.jugador
    local rec = save.rec[G.pistaIdx] or {}
    if j.fin and (not rec.total or j.fin < rec.total) then rec.total = j.fin; G.nuevoRecord = true end
    if j.mejorVuelta and (not rec.vuelta or j.mejorVuelta < rec.vuelta) then rec.vuelta = j.mejorVuelta; G.nuevaVuelta = true end
    save.rec[G.pistaIdx] = rec
    if G.gp then
        for i, e in ipairs(res) do
            G.gp.puntos[e.r.pi] = G.gp.puntos[e.r.pi] + PUNTOS[i]
            e.pts = PUNTOS[i]
        end
    end
    guardar()
    G.estado = "resultado"
    G.sel = 1
end

local function actualizarCarrera(dt)
    local P = G.pista
    local j = G.jugador
    G.topeT = (G.topeT or 0) - dt
    if G.cuenta > 0 then
        local antes = math.ceil(G.cuenta)
        G.cuenta = G.cuenta - dt
        local acel = leerControles(j, dt).acel
        if acel and not G.acelAntes then G.acelAntes = G.cuenta end
        if not acel then G.acelAntes = nil end
        if G.cuenta <= 0 then
            sonar("ya")
            G.goT = 0.9
            -- arranque perfecto: acelerar justo cuando sale el "1"
            if G.acelAntes and G.acelAntes < 1.6 and G.acelAntes > 0.4 then j.turbo = 1.0; sonar("turbo"); aviso("ARRANQUE TURBO!", C.cian) end
            for _, r in ipairs(G.corredores) do if not r.humano and rnd() < 0.4 then r.turbo = 0.6 end end
        elseif math.ceil(G.cuenta) < antes then sonar("beep") end
    else
        G.t = G.t + dt
        G.goT = math.max(0, G.goT - dt)
        for _, r in ipairs(G.corredores) do
            if not r.humano then
                local m = r.base
                local gap = r.dist - j.dist
                local goma = DIF[G.dif or 2].goma
                if gap > 3000 then m = m * (1 - goma * 0.6) elseif gap < -2500 then m = m * (1 + goma) end
                r.skill = r.skill + (m - r.skill) * math.min(1, dt)
            end
            local ctrl
            if r.humano and not r.fin and not G.autopiloto then ctrl = leerControles(r, dt)
            else ctrl = cerebroIA(r, dt, P) end
            if r.humano and G.usar then usarObjeto(r) end
            fisica(r, ctrl, dt, P)
            if r.ruleta > 0 then
                r.ruleta = r.ruleta - dt
                if r.ruleta <= 0 then
                    local o = tirarObjeto(r)
                    if o == "turbo3" then r.obj, r.cant = "turbo", 3 else r.obj, r.cant = o, 1 end
                    if r.humano then sonar("listo") end
                end
            end
            -- vueltas
            local v = math.floor(r.dist / P.largo)
            if v > r.vueltas then
                r.vueltas = v
                if v >= 1 and not r.fin then
                    local tv = G.t - r.inicioVuelta
                    r.inicioVuelta = G.t
                    if not r.mejorVuelta or tv < r.mejorVuelta then r.mejorVuelta = tv end
                    if v >= (G.vueltasCarrera or VUELTAS) then
                        r.fin = G.t
                        G.lugarFin = G.lugarFin + 1
                        if r.humano then
                            G.finT = 0
                            sonar("meta")
                        end
                    elseif r.humano and not P.explorar then
                        sonar("vuelta")
                        aviso(v == VUELTAS - 1 and "ULTIMA VUELTA!" or ("VUELTA " .. (v + 1)), v == VUELTAS - 1 and C.rojo or C.amarillo)
                    end
                elseif v == 0 then r.inicioVuelta = G.t end
            end
        end
        G.usar = false
        choques(G.corredores)
        -- MaximotOS: si chocas con un obstaculo das un giro (el cohete y la estrella te protegen)
        for _, q in ipairs(G.corredores) do
            q.obstT = math.max(0, (q.obstT or 0) - dt)
            if q.obstT <= 0 and q.salto <= 0 then
                for _, o in ipairs(P.obst) do
                    local dz = q.z - o.z
                    if dz > P.largo / 2 then dz = dz - P.largo elseif dz < -P.largo / 2 then dz = dz + P.largo end
                    if math.abs(dz) < 160 and math.abs(q.x - o.x) < 0.15 then
                        q.obstT = 1.2
                        if golpear(q, "giro") and q.humano then aviso("CUIDADO!", C.rojo, 0.8) end
                        break
                    end
                end
            end
        end
        -- cajas
        if G.modo ~= "crono" then
            for _, c in ipairs(P.cajas) do
                if c.t > 0 then c.t = c.t - dt
                else
                    for _, q in ipairs(G.corredores) do
                        local dz = q.z - c.z
                        if dz > P.largo / 2 then dz = dz - P.largo elseif dz < -P.largo / 2 then dz = dz + P.largo end
                        if math.abs(dz) < 300 and math.abs(q.x - c.x) < 0.2 then
                            c.t = 3
                            if not q.obj and q.ruleta <= 0 then
                                q.ruleta = q.humano and 1.2 or 0.5
                                if q.humano then sonar("caja") end
                            end
                            break
                        end
                    end
                end
            end
        end
        -- aceite y plasma
        for i = #G.objs, 1, -1 do
            local o = G.objs[i]
            o.vida = o.vida - dt
            if o.tipo == "plasma" then
                o.dist = o.dist + o.v * dt
                local mejor, md = nil, 2600
                for _, q in ipairs(G.corredores) do
                    local d = q.dist - o.dist
                    if q ~= o.dueno and d > -100 and d < md then mejor, md = q, d end
                end
                if mejor then o.x = o.x + clamp(mejor.x - o.x, -1, 1) * dt * 1.6 end
            end
            o.z = o.dist % P.largo
            for _, q in ipairs(G.corredores) do
                if (o.tipo ~= "plasma" or q ~= o.dueno or o.vida < 2.6) and math.abs(q.dist - o.dist) < 260 and math.abs(q.x - o.x) < 0.24 then
                    golpear(q, "giro")
                    o.vida = 0
                    break
                end
            end
            if math.abs(o.x) > 1.4 then o.vida = 0 end
            if o.vida <= 0 then table.remove(G.objs, i) end
        end
        ordenar()
        -- MaximotOS: al pasar de una pista a la siguiente sale su nombre y cambia la cancion
        local sp = P.segs[segIdx(P, j.z)]
        if P.partes and sp.parte and sp.parte ~= G.parteActual then
            G.parteActual = sp.parte
            aviso(P.partes[sp.parte].nombre, C.cian, 2.2)
            sonar("vuelta")
            local cand = {}
            for i = 1, #CANCIONES do if i ~= G.ultCancion then cand[#cand + 1] = i end end
            G.ultCancion = cand[rnd(#cand)]
            tocarMusica(G.ultCancion, 0)
        end
        if G.finT then
            G.finT = G.finT + dt
            if G.finT > 4 then terminarCarrera() end
        end
    end
    -- camara y efectos
    local s = P.segs[segIdx(P, j.z)]
    G.cieloX = G.cieloX + s.curva * (j.v / VMAX) * dt * 14
    G.temblor = math.max(0, G.temblor - dt)
    G.rayo = math.max(0, G.rayo - dt)
    G.msgT = math.max(0, G.msgT - dt)
    if save.sonido and G.estado == "carrera" then
        if not SFX.motor:isPlaying() then SFX.motor:play() end
        SFX.motor:setPitch(0.55 + (j.v / VMAX) * 1.5 + (j.turbo > 0 and 0.2 or 0))
        SFX.motor:setVolume(0.13)
    end
end

-- ------------------------------------------------------------------ interfaz
local TECLA = {A = "ESPACIO", B = "ESC", START = "ENTER", X = "E", R1 = "SHIFT", ["+"] = "WASD"}
local COLBOTON = {A = C.verde, B = C.rojo, START = C.amarillo, X = C.azul, R1 = C.morado, ["+"] = C.gris}

local function panel(x, y, w, h, borde, a)
    lg.setColor(C.fondo[1], C.fondo[2], C.fondo[3], a or 0.88)
    lg.rectangle("fill", x, y, w, h)
    color(borde or C.oscuro)
    lg.setLineWidth(1)
    lg.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1)
end

local function botones(lista, y)
    local partes, total = {}, 0
    for i, b in ipairs(lista) do
        local nom = usaTeclado and (TECLA[b[1]] or b[1]) or b[1]
        local wb = anchoTxt(nom, 1) + 4
        local wl = anchoTxt(b[2], 1)
        partes[i] = {nom, wb, b[2], wl, COLBOTON[b[1]] or C.gris}
        total = total + wb + 3 + wl + (i < #lista and 9 or 0)
    end
    local x = W / 2 - total / 2
    for _, p in ipairs(partes) do
        color(p[5]); lg.rectangle("fill", x, y, p[2], 9)
        texto(p[1], x + 2, y + (9 - 7 * punto(1)) / 2, 1, C.negro)
        x = x + p[2] + 3
        textoS(p[3], x, y + (9 - 7 * punto(1)) / 2, 1, C.blanco)
        x = x + p[4] + 9
    end
end

local function dibujarMapa(P, x, y, tam, corredores)
    local ox = x + (tam - P.mapaW * tam) / 2
    local oy = y + (tam - P.mapaH * tam) / 2
    lg.push()
    lg.translate(ox, oy)
    lg.scale(tam)
    lg.setLineWidth(3.2 / tam); color(C.negro, 0.7); lg.line(P.mapa)
    lg.setLineWidth(1.6 / tam); color(C.blanco, 0.95); lg.line(P.mapa)
    lg.pop()
    lg.setLineWidth(1)
    color(C.amarillo); lg.rectangle("fill", ox + P.mx[1] * tam - 1.5, oy + P.my[1] * tam - 0.5, 3, 1)
    if corredores then
        for k = #corredores, 1, -1 do
            local r = corredores[k]
            local i = segIdx(P, r.z)
            local px, py = ox + P.mx[i] * tam, oy + P.my[i] * tam
            if r.humano then
                color(C.negro); lg.circle("fill", px, py, 2.6)
                color(r.pil.x); lg.circle("fill", px, py, 2)
            else
                color(r.pil.x); lg.circle("fill", px, py, 1.4)
            end
        end
    end
end

local function dibujarIcono(nombre, cx, cy, tam)
    local img = S.icono[nombre]
    if not img then return end
    local s = tam / math.max(img:getWidth(), img:getHeight())
    lg.setColor(1, 1, 1)
    lg.draw(img, cx, cy, 0, s, s, img:getWidth() / 2, img:getHeight() / 2)
end

local function camaraJugador()
    local P, j = G.pista, G.jugador
    local s = P.segs[segIdx(P, j.z)]
    local jy = lerp(s.y1, s.y2, (j.z % SEG) / SEG)
    return (j.dist - PZ) % P.largo, j.x, jy + CAM_ALTO
end

-- MaximotOS: clima de cada pista (lluvia, nieve, brasas, hojas, confeti, luciernagas, cometas)
-- Las gotas no se guardan: la posicion sale del reloj, asi no gasta memoria. Se mueven mas rapido si vas rapido.
local function dibujarClima(tema, j)
    local cl = tema.clima
    if not cl then return end
    local t = G.reloj
    local vel = j and (j.v / VMAX) or 0.5
    for k = 1, 60 do
        local bx, by = (k * 37.3) % W, (k * 53.7) % H
        if cl == "lluvia" then
            local x, y = (bx - t * 40) % W, (by + t * (220 + vel * 120) + k * 9) % H
            lg.setColor(0.7, 0.8, 1, 0.45); lg.rectangle("fill", x, y, 1, 5 + vel * 3)
        elseif cl == "nieve" and k <= 45 then
            local x, y = (bx + math.sin(t * 1.5 + k) * 8) % W, (by + t * (25 + vel * 60)) % H
            lg.setColor(1, 1, 1, 0.8); lg.rectangle("fill", x, y, 1 + k % 2, 1 + k % 2)
        elseif cl == "brasas" and k <= 35 then
            local x, y = (bx + math.sin(t * 2 + k) * 5) % W, (by - t * (30 + vel * 40)) % H
            if k % 2 == 0 then lg.setColor(1, 0.6, 0.15, 0.8) else lg.setColor(1, 0.9, 0.3, 0.8) end
            lg.rectangle("fill", x, y, 1, 1)
        elseif cl == "hojas" and k <= 18 then
            local x, y = (bx - t * (35 + vel * 50)) % W, (by + t * 20 + math.sin(t * 3 + k) * 6) % H
            if k % 2 == 0 then lg.setColor(1, 0.55, 0.2, 0.85) else lg.setColor(1, 0.85, 0.3, 0.85) end
            lg.rectangle("fill", x, y, 2, 1)
        elseif cl == "confeti" and k <= 40 then
            local x, y = (bx + math.sin(t + k) * 10) % W, (by + t * (30 + vel * 40)) % H
            lg.setColor(arcoiris(k * 0.13 + t * 0.2)); lg.rectangle("fill", x, y, 1 + k % 2, 1)
        elseif cl == "luciernagas" and k <= 16 then
            local x, y = (bx + math.sin(t * 0.8 + k) * 12) % W, HOR + 4 + (by + math.cos(t * 0.6 + k) * 6) % (H - HOR - 10)
            lg.setColor(0.8, 1, 0.4, 0.4 + 0.4 * math.sin(t * 4 + k)); lg.rectangle("fill", x, y, 1, 1)
        elseif cl == "cometas" and k <= 4 then
            local x, y = (bx * 3 + t * 60 * (1 + k % 2)) % (W + 60) - 30, (by % HOR) * 0.8 + 4
            lg.setColor(1, 1, 1, 0.9); lg.rectangle("fill", x, y, 2, 1)
            lg.setColor(arcoiris(k * 0.25)); lg.line(x, y + 0.5, x - 12, y + 0.5)
        end
    end
    -- tormenta: rayo y relampago cada tanto
    if tema.rayos and (t % 5) < 0.15 then
        lg.setColor(1, 1, 1, 0.35); lg.rectangle("fill", 0, 0, W, H)
        lg.setColor(1, 1, 0.8, 0.95)
        local x, y = (math.floor(t / 5) * 67) % W, 0
        for _ = 1, 5 do
            local nx, ny = x + rnd(-8, 8), y + HOR / 5
            lg.line(x, y, nx, ny); x, y = nx, ny
        end
    end
end

local cosasTmp = {}
local function dibujarCarrera()
    local P = G.pista
    local j = G.jugador
    local camZ, camX, camY = camaraJugador()
    lg.push()
    if G.temblor > 0 then lg.translate(rnd(-1.5, 1.5), rnd(-1.5, 1.5)) end
    -- dibujarCielo(P.tema, G.cieloX)
    local temaAqui = P.segs[segIdx(P, G.jugador.z)].tema or P.tema
    dibujarCielo(temaAqui, G.cieloX)
    local n = 0
    for _, r in ipairs(G.corredores) do n = n + 1; cosasTmp[n] = r end
    if G.modo ~= "crono" then for _, c in ipairs(P.cajas) do n = n + 1; cosasTmp[n] = c end end
    for _, o in ipairs(G.objs) do n = n + 1; cosasTmp[n] = o end
    for i = n + 1, #cosasTmp do cosasTmp[i] = nil end
    dibujarRuta(P, camZ, camX, camY, cosasTmp)
    dibujarClima(temaAqui, G.jugador)
    lg.pop()
    if G.rayo > 0 then lg.setColor(1, 1, 0.8, G.rayo * 1.6); lg.rectangle("fill", 0, 0, W, H) end
    -- objeto
    panel(4, 4, 26, 26, (j.obj or j.ruleta > 0) and C.amarillo or C.gris, 0.75)
    if j.ruleta > 0 then
        dibujarIcono(ORDEN_ICONOS[math.floor(G.reloj * 14) % #ORDEN_ICONOS + 1], 17, 17, 16)
    elseif j.obj then
        dibujarIcono(j.obj, 17, 17, 16)
        if j.cant > 1 then textoS("x" .. j.cant, 24, 24, 1, C.amarillo) end
    end
    -- vuelta y tiempo
    -- local v = clamp(j.vueltas + 1, 1, VUELTAS)
    -- derecha("VUELTA " .. v .. "/" .. VUELTAS, W - 4, 4, 1, C.blanco)
    if P.partes then
        local np = #P.partes
        derecha(P.explorar and "EXPLORANDO" or ("PISTA " .. (G.parteActual or 1) .. "/" .. np), W - 4, 4, 1, C.blanco)
    else
        local v = clamp(j.vueltas + 1, 1, VUELTAS)
        derecha("VUELTA " .. v .. "/" .. VUELTAS, W - 4, 4, 1, C.blanco)
    end
    derecha(formatoT(G.t), W - 4, 13, 1, C.amarillo)
    -- mapa
    lg.setColor(0, 0, 0, 0.3); lg.rectangle("fill", W - 46, 23, 42, 42)
    dibujarMapa(P, W - 45, 24, 40, G.corredores)
    -- puesto
    if G.modo ~= "crono" and G.modo ~= "explorar" then
        local pc = j.pos == 1 and C.oro or (j.pos == 2 and C.plata or (j.pos == 3 and C.bronce or C.blanco))
        textoS(tostring(j.pos), 5, H - 28, 4, pc)
        textoS(SUFIJO[j.pos], 5 + anchoTxt(tostring(j.pos), 4) + 2, H - 13, 1, pc)
    elseif G.modo == "crono" then   -- MaximotOS: en EXPLORAR no hay record
        local rec = save.rec[G.pistaIdx]
        textoS("RECORD " .. formatoT(rec and rec.total), 5, H - 10, 1, C.cian)
    end
    -- velocidad y carga del derrape
    derecha(math.floor(j.v / VMAX * 150) .. " KM/H", W - 4, H - 10, 1, j.turbo > 0 and C.naranja or C.blanco)
    if j.derrape ~= 0 then
        local nv = nivelCarga(j.carga)
        lg.setColor(0, 0, 0, 0.5); lg.rectangle("fill", W - 46, H - 18, 42, 4)
        color(nv > 0 and COL_CARGA[nv] or C.gris)
        lg.rectangle("fill", W - 46, H - 18, 42 * math.min(1, j.carga / 2.6), 4)
    end
    -- cuenta atras y mensajes
    if G.cuenta > 0 then
        local n2 = math.ceil(G.cuenta)
        if n2 <= 3 then
            local cs = {C.rojo, C.amarillo, C.verde}
            centro(tostring(n2), 44, 6, cs[4 - n2] or C.blanco)
        end
    elseif G.goT > 0 then
        textoArco("YA!", 44, 6, G.reloj * 2)
    end
    if G.msgT > 0 and not G.finT then centro(G.msg, 70, 2, G.msgCol, math.min(1, G.msgT * 3)) end
    if G.finT then
        local a = math.min(1, G.finT * 3)
        lg.setColor(0, 0, 0, 0.35 * a); lg.rectangle("fill", 0, 50, W, 40)
        if G.modo == "crono" then textoArco("META!", 56, 4, G.reloj)
        else
            textoArco(j.pos .. SUFIJO[j.pos] .. " LUGAR!", 56, 3, G.reloj)
        end
        centro(formatoT(j.fin), 78, 1, C.blanco, a)
    end
end

-- ------------------------------------------------------------------ menus
local fondo = {z = 0, pista = 1}
local function dibujarFondoMenu(oscuro)
    local P = PISTAS[fondo.pista]
    local s = P.segs[segIdx(P, fondo.z + PZ)]
    local camY = lerp(s.y1, s.y2, ((fondo.z + PZ) % SEG) / SEG) + CAM_ALTO
    dibujarCielo(P.tema, fondo.cx or 0)
    dibujarRuta(P, fondo.z, math.sin(G.reloj * 0.4) * 0.3, camY, P.cajas)
    lg.setColor(C.fondo[1], C.fondo[2], C.fondo[3], oscuro or 0.55)
    lg.rectangle("fill", 0, 0, W, H)
end

local function titulo(s, y) centro(s, y or 8, 2, C.amarillo) end

-- local MENU = {"GRAN PREMIO", "CARRERA LIBRE", "CONTRARRELOJ", "AJUSTES", "SALIR"}
-- local MENU_TXT = {"4 CARRERAS, PUNTOS Y TROFEO", "UNA CARRERA CONTRA 7 RIVALES", "TU SOLO CONTRA EL RELOJ", "SONIDO, MUSICA Y CONTROLES", "CERRAR EL JUEGO"}
local MENU = {"GRAN PREMIO", "CARRERA LIBRE", "CONTRARRELOJ", "EXPLORAR", "AJUSTES", "SALIR"}
local MENU_TXT = {"4 CARRERAS, PUNTOS Y TROFEO", "UNA CARRERA O UN VIAJE DE 4 PISTAS", "TU SOLO CONTRA EL RELOJ",
    "MANEJA LIBRE POR LAS 12 PISTAS", "SONIDO, MUSICA Y CONTROLES", "CERRAR EL JUEGO"}
local AJUSTES = {"SONIDO", "MUSICA", "ACELERAR SOLO", "CONTROLES", "VOLVER"}

local function trofeoCol(n) return n == 3 and C.oro or (n == 2 and C.plata or (n == 1 and C.bronce or C.oscuro)) end
local function dibujarTrofeo(x, y, n, tam)
    tam = tam or 1
    local c = trofeoCol(n)
    color(c, n > 0 and 1 or 0.6)
    lg.setLineWidth(math.max(0.6, 0.9 * tam))
    lg.circle("line", x - 3.6 * tam, y + 2 * tam, 1.4 * tam)
    lg.circle("line", x + 3.6 * tam, y + 2 * tam, 1.4 * tam)
    lg.setLineWidth(1)
    lg.polygon("fill", x - 3.5 * tam, y, x + 3.5 * tam, y, x + 2.6 * tam, y + 3.5 * tam, x - 2.6 * tam, y + 3.5 * tam)
    lg.circle("fill", x, y + 3.4 * tam, 2.6 * tam)
    lg.rectangle("fill", x - 0.7 * tam, y + 5.5 * tam, 1.4 * tam, 1.6 * tam)
    lg.rectangle("fill", x - 2.6 * tam, y + 7 * tam, 5.2 * tam, 1.5 * tam)
    if n > 0 then
        lg.setColor(1, 1, 1, 0.55)
        lg.rectangle("fill", x - 2.4 * tam, y + 0.6 * tam, 0.8 * tam, 2.4 * tam)
    end
end

local function barras(x, y, nombre, v, c)
    textoS(nombre, x, y, 1, C.gris)
    for k = 1, 5 do
        if k <= v then color(c) else color(C.oscuro) end
        lg.rectangle("fill", x + 52 + (k - 1) * 9, y, 8, 5)
    end
end

local function dibujarMenus()
    local e = G.estado
    if e == "titulo" then
        dibujarFondoMenu(0.3)
        -- textoArco("KARTS", 26, 5, G.reloj * 0.5)
        -- centro("MAXIMOT", 66, 3, C.blanco)
        textoArco("TURBO", 26, 5, G.reloj * 0.5)   -- MaximotOS: nombre nuevo (Maximo lo pidio)
        centro("KARTS", 66, 3, C.blanco)
        local img = S.kart[save.piloto or 1][1 + math.floor(G.reloj * 2) % 3]
        lg.setColor(1, 1, 1)
        lg.draw(img, W / 2, 140 + math.sin(G.reloj * 6), 0, 3, 3, img:getWidth() / 2, img:getHeight())
        if math.floor(G.reloj * 2) % 2 == 0 then centro(usaTeclado and "PRESIONA ESPACIO" or "PRESIONA A", 158, 1, C.amarillo) end
        centro("JUEGO ORIGINAL PARA MAXIMOTOS", 186, 1, C.gris)
    elseif e == "menu" then
        dibujarFondoMenu()
        -- textoArco("KARTS MAXIMOT", 10, 2, G.reloj * 0.3)
        textoArco("TURBO KARTS", 10, 2, G.reloj * 0.3)
        for i, op in ipairs(MENU) do
            local sel = i == G.sel
            local y = 36 + (i - 1) * 24
            panel(40, y, 120, 20, sel and C.amarillo or C.oscuro)
            centro(op, y + 3, 1.3, sel and C.amarillo or C.blanco)
            if sel then centro(MENU_TXT[i], y + 13, 0.85, C.gris) end
        end
        botones({{"+", "ELEGIR"}, {"A", "ACEPTAR"}}, 186)
    elseif e == "dificultad" then
        dibujarFondoMenu()
        titulo("DIFICULTAD")
        for i, d in ipairs(DIF) do
            local sel = i == G.sel
            local x = 8 + (i - 1) * 63
            panel(x, 40, 58, 110, sel and d.col or C.oscuro)
            centro(d.nombre, 50, 1, sel and d.col or C.blanco, 1, x + 29)
            local img = S.kart[G.piloto or 1][1]
            lg.setColor(1, 1, 1, sel and 1 or 0.5)
            lg.draw(img, x + 29, 95, 0, 2, 2, img:getWidth() / 2, img:getHeight())
            if G.modo == "gp" then
                -- for c = 1, 2 do
                for c = 1, #COPAS do
                    dibujarTrofeo(x + 11 + (c - 1) * 18, 108, save.copas[c][i] or 0, 1.1)
                end
                centro("COPAS", 126, 0.85, C.gris, 1, x + 29)
            end
            local txt = ({"RIVALES LENTOS", "UN BUEN RETO", "SIN PIEDAD"})[i]
            centro(txt, 138, 0.75, C.gris, 1, x + 29)
        end
        botones({{"+", "ELEGIR"}, {"A", "ACEPTAR"}, {"B", "ATRAS"}}, 186)
    elseif e == "piloto" then
        dibujarFondoMenu()
        titulo("ELIGE PILOTO")
        for i, pil in ipairs(PILOTOS) do
            local col = (i - 1) % 4
            local fila = math.floor((i - 1) / 4)
            local x, y = 8 + col * 47, 28 + fila * 42
            local sel = i == G.sel
            local abierto = pilotoAbierto(i)
            panel(x, y, 43, 38, sel and C.amarillo or C.oscuro)
            if abierto then
                local img = S.kart[i][sel and (1 + math.floor(G.reloj * 3) % 3) or 1]
                lg.setColor(1, 1, 1)
                lg.draw(img, x + 21.5, y + 27, 0, 1.6, 1.6, img:getWidth() / 2, img:getHeight())
                centro(pil.nombre, y + 29, 0.85, sel and C.amarillo or C.blanco, 1, x + 21.5)
            else
                centro("?", y + 10, 2, C.gris, 1, x + 21.5)
                centro("BLOQUEADO", y + 29, 0.75, C.gris, 1, x + 21.5)
            end
        end
        local pil = PILOTOS[G.sel]
        panel(8, 116, 184, 64, C.oscuro)
        if pilotoAbierto(G.sel) then
            textoS(pil.nombre, 14, 120, 1.3, pil.x)
            derecha(pil.txt, 186, 121, 0.85, C.gris)
            barras(14, 134, "VELOCIDAD", pil.vel, C.rojo)
            barras(14, 144, "ACELERAR", pil.acel, C.amarillo)
            barras(14, 154, "MANEJO", pil.man, C.verde)
            barras(14, 164, "OBJETOS", pil.obj, C.cian)
            textoS("PESO", 120, 134, 1, C.gris)
            for k = 1, 5 do
                if k <= pil.peso then color(C.morado) else color(C.oscuro) end
                lg.rectangle("fill", 120 + (k - 1) * 9, 144, 8, 5)
            end
        else
            centro("PILOTO SECRETO", 126, 1.3, C.gris)
            centro("GANA EL ORO EN " .. COPAS[pil.req].nombre, 146, 1, C.amarillo)
            centro("PARA DESBLOQUEARLO", 158, 1, C.gris)
        end
        botones({{"+", "ELEGIR"}, {"A", "ACEPTAR"}, {"B", "ATRAS"}}, 186)
    elseif e == "copa" then
        dibujarFondoMenu()
        titulo("ELIGE COPA")
        centro(DIF[G.dif].nombre, 22, 1, DIF[G.dif].col)
        for i, cp in ipairs(COPAS) do
            local sel = i == G.sel
            -- MaximotOS: ahora son 3 copas; abajo salen las pistas de la copa elegida
            local x = 5 + (i - 1) * 64
            local abierta = copaAbierta(i)
            local cx = x + 30
            panel(x, 32, 62, 92, sel and cp.col or C.oscuro)
            centro(cp.nombre:gsub("COPA ", ""), 38, 1, abierta and cp.col or C.gris, 1, cx)
            dibujarTrofeo(cx, 50, save.copas[i][G.dif] or 0, 2)
            if abierta then
                local tr = save.copas[i][G.dif] or 0
                centro(tr == 3 and "ORO" or (tr == 2 and "PLATA" or (tr == 1 and "BRONCE" or "SIN TROFEO")), 108, 0.75, tr > 0 and trofeoCol(tr) or C.gris, 1, cx)
            else
                centro("BLOQUEADA", 100, 0.85, C.gris, 1, cx)
            end
        end
        local cp = COPAS[G.sel]
        panel(5, 128, 190, 52, C.oscuro)
        if copaAbierta(G.sel) then
            for k, pi in ipairs(cp.pistas) do
                texto(k .. ". " .. PISTAS[pi].nombre, 12 + ((k - 1) % 2) * 92, 136 + math.floor((k - 1) / 2) * 14, 0.75, C.blanco)
            end
        else
            centro("GANA UN TROFEO EN", 140, 0.85, C.amarillo)
            centro(COPAS[G.sel - 1].nombre, 154, 1, COPAS[G.sel - 1].col)
        end
        botones({{"+", "ELEGIR"}, {"A", "EMPEZAR"}, {"B", "ATRAS"}}, 186)
    elseif e == "pista" then
        dibujarFondoMenu()
        titulo(G.modo == "crono" and "CONTRARRELOJ" or "CARRERA LIBRE")
        for i = 1, N_LISTA do
            local P = PISTAS[i]
            local sel = i == G.sel
            -- local y = 26 + (i - 1) * 18
            local y = 23 + (i - 1) * 9.9   -- MaximotOS: 12 pistas, 3 viajes y el gran viaje
            local abierta = pistaAbierta(i)
            local colV = P.explorar and C.blanco or (PISTAS_DEF[i].todas and C.oro or (P.viaje and C.cian or C.blanco))
            panel(6, y, 96, 9, sel and C.amarillo or (P.viaje and colV or C.oscuro))
            texto(abierta and P.nombre or "BLOQUEADA", 10, y + 2, 0.75, sel and C.amarillo or (abierta and colV or C.gris))
        end
        local P = PISTAS[G.sel]
        panel(106, 26, 88, 142, C.oscuro)
        if pistaAbierta(G.sel) then
            dibujarMapa(P, 116, 32, 68)
            textoS("RECORD", 112, 108, 1, C.gris)
            local rec = save.rec[G.sel]
            textoS(formatoT(rec and rec.total), 112, 118, 1, C.amarillo)
            textoS("MEJOR VUELTA", 112, 132, 1, C.gris)
            textoS(formatoT(rec and rec.vuelta), 112, 142, 1, C.cian)
            -- textoS(math.floor(P.largo / 1000) .. " PISTA x" .. VUELTAS, 112, 156, 0.75, C.gris)
            textoS(P.viaje and (#P.partes .. " PISTAS SIN PARAR") or (math.floor(P.largo / 1000) .. " PISTA x" .. VUELTAS), 112, 156, 0.75, P.viaje and C.cian or C.gris)
        else
            centro("GANA UN TROFEO", 80, 0.85, C.amarillo, 1, 150)
            -- centro("EN COPA TURBO", 92, 0.85, C.amarillo, 1, 150)
            local cp = COPAS[(PISTAS_DEF[G.sel].copa or math.ceil(G.sel / 4)) - 1]
            if PISTAS_DEF[G.sel].todas then centro("EN LAS 3 COPAS", 92, 0.75, C.amarillo, 1, 150)
            else centro("EN " .. (cp and cp.nombre or "COPA TURBO"), 92, 0.75, C.amarillo, 1, 150) end
        end
        botones({{"+", "ELEGIR"}, {"A", "CORRER"}, {"B", "ATRAS"}}, 186)
    elseif e == "ajustes" then
        dibujarFondoMenu()
        titulo("AJUSTES")
        local val = {save.sonido, save.musica, save.auto}
        for i, op in ipairs(AJUSTES) do
            local sel = i == G.sel
            local y = 32 + (i - 1) * 24
            panel(30, y, 140, 20, sel and C.amarillo or C.oscuro)
            textoS(op, 38, y + 6, 1, sel and C.amarillo or C.blanco)
            if val[i] ~= nil then derecha(val[i] and "SI" or "NO", 162, y + 6, 1, val[i] and C.verde or C.rojo) end
        end
        botones({{"+", "ELEGIR"}, {"A", "CAMBIAR"}, {"B", "ATRAS"}}, 186)
    elseif e == "controles" then
        dibujarFondoMenu(0.8)
        titulo("CONTROLES")
        local lista = usaTeclado and {
            {"W / FLECHA ARRIBA", "ACELERAR"}, {"S / FLECHA ABAJO", "FRENAR"}, {"A D / FLECHAS", "GIRAR"},
            {"ESPACIO / SHIFT", "DERRAPAR"}, {"E / Q", "USAR OBJETO"}, {"ENTER / ESC", "PAUSA"}, {"F11", "PANTALLA COMPLETA"},
        } or {
            {"A", "ACELERAR"}, {"B", "FRENAR"}, {"CRUCETA / STICK", "GIRAR"}, {"R1 / Y", "DERRAPAR"},
            {"L1 / X", "USAR OBJETO"}, {"START", "PAUSA"}, {"SELECT + START", "SALIR"},
        }
        for i, l in ipairs(lista) do
            textoS(l[1], 12, 28 + (i - 1) * 12, 1, C.amarillo)
            textoS(l[2], 112, 28 + (i - 1) * 12, 1, C.blanco)
        end
        centro("DERRAPE: MANTEN DERRAPAR MIENTRAS GIRAS", 120, 0.85, C.cian)
        centro("CHISPAS AZULES, NARANJAS Y MORADAS", 131, 0.85, C.cian)
        centro("AL SOLTAR SALES CON TURBO", 142, 0.85, C.cian)
        centro("ARRANQUE TURBO: ACELERA CUANDO SALE EL 1", 156, 0.85, C.verde)
        botones({{"B", "VOLVER"}}, 186)
    end
end

local function dibujarResultado()
    lg.setColor(C.fondo[1], C.fondo[2], C.fondo[3], 0.9)
    lg.rectangle("fill", 0, 0, W, H)
    titulo(G.modo == "crono" and "TIEMPO FINAL" or "RESULTADOS", 6)
    centro(G.pista.nombre, 22, 1, C.gris)
    if G.modo == "crono" then
        local j = G.jugador
        centro(formatoT(j.fin), 50, 3, C.amarillo)
        if G.nuevoRecord then textoArco("NUEVO RECORD!", 76, 1.5, G.reloj) end
        centro("MEJOR VUELTA " .. formatoT(j.mejorVuelta), 98, 1, G.nuevaVuelta and C.cian or C.blanco)
        local rec = save.rec[G.pistaIdx]
        centro("RECORD " .. formatoT(rec and rec.total), 112, 1, C.gris)
    else
        for i, e in ipairs(G.res) do
            local y = 34 + (i - 1) * 17
            local jug = e.r.humano
            panel(14, y, 172, 15, jug and C.amarillo or C.oscuro, 0.8)
            local pc = i == 1 and C.oro or (i == 2 and C.plata or (i == 3 and C.bronce or C.blanco))
            textoS(i .. SUFIJO[i], 18, y + 4, 1, pc)
            local img = S.kart[e.r.pi][1]
            lg.setColor(1, 1, 1); lg.draw(img, 52, y + 14, 0, 0.6, 0.6, img:getWidth() / 2, img:getHeight())
            textoS(e.r.pil.nombre, 62, y + 4, 1, jug and C.amarillo or C.blanco)
            derecha(formatoT(e.t), e.pts and 152 or 182, y + 4, 1, C.gris)
            if e.pts then derecha("+" .. e.pts, 182, y + 4, 1, C.verde) end
        end
    end
    botones({{"A", "SEGUIR"}}, 186)
end

local function standings()
    local lista = {}
    for i = 1, #PILOTOS do lista[i] = i end
    table.sort(lista, function(a, b)
        local pa, pb = G.gp.puntos[a], G.gp.puntos[b]
        if pa ~= pb then return pa > pb end
        return a == G.piloto
    end)
    return lista
end

local function dibujarTabla()
    dibujarFondoMenu(0.7)
    local cp = COPAS[G.gp.copa]
    titulo(cp.nombre, 6)
    centro("CARRERA " .. G.gp.carrera .. " DE 4", 22, 1, C.gris)
    for i, pi in ipairs(standings()) do
        local y = 34 + (i - 1) * 17
        local jug = pi == G.piloto
        panel(24, y, 152, 15, jug and C.amarillo or C.oscuro, 0.85)
        textoS(i .. SUFIJO[i], 28, y + 4, 1, C.blanco)
        local img = S.kart[pi][1]
        lg.setColor(1, 1, 1); lg.draw(img, 62, y + 14, 0, 0.6, 0.6, img:getWidth() / 2, img:getHeight())
        textoS(PILOTOS[pi].nombre, 72, y + 4, 1, jug and C.amarillo or C.blanco)
        derecha(G.gp.puntos[pi] .. " PTS", 172, y + 4, 1, C.verde)
    end
    botones({{"A", G.gp.carrera < 4 and "SIGUIENTE CARRERA" or "VER TROFEO"}}, 186)
end

local function dibujarTrofeoFinal()
    dibujarFondoMenu(0.6)
    local cp = COPAS[G.gp.copa]
    titulo(cp.nombre, 10)
    local lugar = G.gp.lugar
    if lugar <= 3 then
        textoArco(({"ORO!", "PLATA!", "BRONCE!"})[lugar], 32, 3, G.reloj)
        dibujarTrofeo(W / 2, 62 + math.sin(G.reloj * 3) * 2, 4 - lugar, 6)
        centro("QUEDASTE EN " .. lugar .. SUFIJO[lugar] .. " LUGAR", 130, 1, C.blanco)
    else
        centro("QUEDASTE EN " .. lugar .. SUFIJO[lugar] .. " LUGAR", 60, 1.5, C.blanco)
        centro("SIN TROFEO ESTA VEZ", 84, 1, C.gris)
        centro("INTENTALO OTRA VEZ!", 100, 1, C.amarillo)
    end
    local y = 146
    for _, m in ipairs(G.gp.avisos or {}) do centro(m, y, 1, C.cian); y = y + 11 end
    botones({{"A", "MENU"}}, 186)
end

-- ------------------------------------------------------------------ acciones (teclado y mando)
local ultimaAccion, ultimaT = nil, 0
local pausaSel = 1

local function empezarGP(copa)
    G.gp = {copa = copa, carrera = 1, puntos = {}}
    for i = 1, #PILOTOS do G.gp.puntos[i] = 0 end
    nuevaCarrera(COPAS[copa].pistas[1])
end

local function irMenu()
    if SFX.motor then SFX.motor:stop() end
    G.estado = "menu"
    G.sel = 1
    G.gp = nil
    tocarMusica(3, -2)
end

local function mover(d, n, cols)
    cols = cols or 1
    local s = G.sel
    if d == "izq" then s = s - 1 elseif d == "der" then s = s + 1
    elseif d == "arriba" then s = s - cols elseif d == "abajo" then s = s + cols end
    if s >= 1 and s <= n then G.sel = s; sonar("mover") end
end

local function accion(a)
    local ahora = love.timer.getTime()
    if a == ultimaAccion and ahora - ultimaT < 0.09 then return end  -- la consola manda tecla y boton a la vez
    ultimaAccion, ultimaT = a, ahora
    local e = G.estado
    if e == "titulo" then
        if a == "aceptar" or a == "start" then sonar("ok"); irMenu() end
    elseif e == "menu" then
        if a == "arriba" or a == "abajo" then mover(a, #MENU)
        elseif a == "aceptar" or a == "start" then
            sonar("ok")
            if G.sel == 1 then G.modo = "gp"; G.estado = "dificultad"; G.sel = G.dif or 2
            elseif G.sel == 2 then G.modo = "libre"; G.estado = "dificultad"; G.sel = G.dif or 2
            elseif G.sel == 3 then G.modo = "crono"; G.estado = "piloto"; G.sel = save.piloto
            elseif G.sel == 4 then G.modo = "explorar"; G.estado = "piloto"; G.sel = save.piloto
            elseif G.sel == 5 then G.estado = "ajustes"; G.sel = 1
            else love.event.quit() end
        elseif a == "atras" then G.estado = "titulo" end
    elseif e == "dificultad" then
        if a == "izq" or a == "der" then mover(a, 3)
        elseif a == "aceptar" or a == "start" then sonar("ok"); G.dif = G.sel; G.estado = "piloto"; G.sel = save.piloto
        elseif a == "atras" then G.estado = "menu"; G.sel = G.modo == "gp" and 1 or 2 end
    elseif e == "piloto" then
        if a == "izq" or a == "der" or a == "arriba" or a == "abajo" then mover(a, #PILOTOS, 4)
        elseif a == "aceptar" or a == "start" then
            if not pilotoAbierto(G.sel) then sonar("no"); return end
            sonar("ok")
            G.piloto = G.sel
            save.piloto = G.sel
            guardar()
            if G.modo == "gp" then G.estado = "copa"; G.sel = 1
            elseif G.modo == "explorar" then G.gp = nil; nuevaCarrera(PISTA_EXPLORAR)
            else G.estado = "pista"; G.sel = math.min(G.pistaIdx or 1, N_LISTA) end
        elseif a == "atras" then
            if G.modo == "crono" then G.estado = "menu"; G.sel = 3
            elseif G.modo == "explorar" then G.estado = "menu"; G.sel = 4
            else G.estado = "dificultad"; G.sel = G.dif end
        end
    elseif e == "copa" then
        if a == "izq" or a == "der" then mover(a, #COPAS)
        elseif a == "aceptar" or a == "start" then
            if not copaAbierta(G.sel) then sonar("no"); return end
            sonar("ok"); empezarGP(G.sel)
        elseif a == "atras" then G.estado = "piloto"; G.sel = G.piloto end
    elseif e == "pista" then
        if a == "arriba" or a == "abajo" then mover(a, N_LISTA); fondo.pista = G.sel; fondo.z = 0
        elseif a == "aceptar" or a == "start" then
            if not pistaAbierta(G.sel) then sonar("no"); return end
            sonar("ok"); G.gp = nil; nuevaCarrera(G.sel)
        elseif a == "atras" then G.estado = "piloto"; G.sel = G.piloto; fondo.pista = 1 end
    elseif e == "ajustes" then
        if a == "arriba" or a == "abajo" then mover(a, #AJUSTES)
        elseif a == "aceptar" or a == "start" or ((a == "izq" or a == "der") and G.sel <= 3) then
            sonar("ok")
            if G.sel == 1 then save.sonido = not save.sonido
            elseif G.sel == 2 then
                save.musica = not save.musica
                if G.musica then if save.musica then G.musica:play() else G.musica:pause() end end
            elseif G.sel == 3 then save.auto = not save.auto
            elseif G.sel == 4 then G.estado = "controles"
            else G.estado = "menu"; G.sel = 5 end
            guardar()
        elseif a == "atras" then G.estado = "menu"; G.sel = 5 end
    elseif e == "controles" then
        if a == "atras" or a == "aceptar" or a == "start" then G.estado = "ajustes"; G.sel = 4 end
    elseif e == "carrera" then
        if a == "start" and not G.finT then
            G.estado = "pausa"; pausaSel = 1
            SFX.motor:stop()
            if G.musica then G.musica:pause() end
        elseif a == "objeto" then G.usar = true end
    elseif e == "pausa" then
        if a == "arriba" then pausaSel = math.max(1, pausaSel - 1); sonar("mover")
        elseif a == "abajo" then pausaSel = math.min(3, pausaSel + 1); sonar("mover")
        elseif a == "start" or a == "atras" or ((a == "aceptar") and pausaSel == 1) then
            G.estado = "carrera"
            if G.musica and save.musica then G.musica:play() end
        elseif a == "aceptar" then
            sonar("ok")
            if pausaSel == 2 then nuevaCarrera(G.pistaIdx) else irMenu() end
        end
    elseif e == "resultado" then
        if a == "aceptar" or a == "start" then
            sonar("ok")
            SFX.motor:stop()
            if G.gp then G.estado = "tabla"
            else G.estado = "pista"; G.sel = G.pistaIdx; fondo.pista = G.pistaIdx end
        end
    elseif e == "tabla" then
        if a == "aceptar" or a == "start" then
            sonar("ok")
            if G.gp.carrera < 4 then
                G.gp.carrera = G.gp.carrera + 1
                nuevaCarrera(COPAS[G.gp.copa].pistas[G.gp.carrera])
            else
                local tabla = standings()
                local lugar = 1
                for i, pi in ipairs(tabla) do if pi == G.piloto then lugar = i end end
                G.gp.lugar = lugar
                G.gp.avisos = {}
                local trofeo = lugar <= 3 and (4 - lugar) or 0
                local c = G.gp.copa
                local antes2, antesP7, antesP8 = copaAbierta(2), pilotoAbierto(7), pilotoAbierto(8)
                local antes3 = copaAbierta(3)
                if trofeo > (save.copas[c][G.dif] or 0) then save.copas[c][G.dif] = trofeo end
                if not antes2 and copaAbierta(2) then G.gp.avisos[#G.gp.avisos + 1] = "NUEVA COPA: COPA GALAXIA!" end
                if not antes3 and copaAbierta(3) then G.gp.avisos[#G.gp.avisos + 1] = "NUEVA COPA: COPA ESTELAR!" end
                if not antesP7 and pilotoAbierto(7) then G.gp.avisos[#G.gp.avisos + 1] = "NUEVO PILOTO: BRASA!" end
                if not antesP8 and pilotoAbierto(8) then G.gp.avisos[#G.gp.avisos + 1] = "NUEVO PILOTO: ASTRO!" end
                guardar()
                G.estado = "trofeo"
                tocarMusica(1, 2)
            end
        end
    elseif e == "trofeo" then
        if a == "aceptar" or a == "start" then sonar("ok"); irMenu() end
    end
end

local TECLAS_PC = {w = 1, a = 1, s = 1, d = 1, space = 1, j = 1, k = 1, e = 1, q = 1, lshift = 1, rshift = 1, f11 = 1, p = 1, backspace = 1, l = 1}

function love.keypressed(k)
    if TECLAS_PC[k] then usaTeclado = true end
    if k == "f11" then love.window.setFullscreen(not love.window.getFullscreen()); love.resize(lg.getDimensions()); return end
    local enCarrera = G.estado == "carrera"
    if k == "up" or k == "w" then accion("arriba")
    elseif k == "down" or k == "s" then accion("abajo")
    elseif k == "left" or k == "a" then accion("izq")
    elseif k == "right" or k == "d" then accion("der")
    elseif k == "space" or k == "z" or k == "j" then if not enCarrera then accion("aceptar") end
    elseif k == "e" or k == "q" or k == "l" then if enCarrera then accion("objeto") end
    elseif k == "return" or k == "kpenter" or k == "p" then accion("start")
    elseif k == "escape" then accion(enCarrera and "start" or "atras")
    elseif k == "x" or k == "backspace" then if not enCarrera then accion("atras") end
    end
end

function love.gamepadpressed(js, b)
    usaTeclado = false
    local enCarrera = G.estado == "carrera"
    if b == "dpup" then accion("arriba")
    elseif b == "dpdown" then accion("abajo")
    elseif b == "dpleft" then accion("izq")
    elseif b == "dpright" then accion("der")
    elseif b == "a" then if not enCarrera then accion("aceptar") end
    elseif b == "b" then if not enCarrera then accion("atras") end
    elseif b == "x" or b == "leftshoulder" then if enCarrera then accion("objeto") end
    elseif b == "start" then
        if js:isGamepadDown("back") then love.event.quit() else accion("start") end
    end
end

local stickListo = true
local function stickMenus()
    if G.estado == "carrera" then return end
    for _, js in ipairs(love.joystick.getJoysticks()) do
        if js:isGamepad() then
            local ax, ay = js:getGamepadAxis("leftx"), js:getGamepadAxis("lefty")
            if math.abs(ax) < 0.3 and math.abs(ay) < 0.3 then stickListo = true
            elseif stickListo then
                stickListo = false
                if math.abs(ay) > math.abs(ax) then accion(ay < 0 and "arriba" or "abajo")
                else accion(ax < 0 and "izq" or "der") end
            end
        end
    end
end

-- ------------------------------------------------------------------ LOVE
function love.load()
    lg.setDefaultFilter("nearest", "nearest")
    love.mouse.setVisible(false)
    crearFuente()
    cargarSprites()
    crearFondo()
    for i, def in ipairs(PISTAS_DEF) do PISTAS[i] = construirPista(def, i) end
    cargarSonidos()
    cargarGuardado()
    G.dif, G.piloto = 2, save.piloto
    love.resize(lg.getDimensions())
    tocarMusica(3, -2)
end

function love.resize(w, h)
    local s = math.min(w / W, h / H)
    -- escala = (s >= 1) and math.floor(s) or s  -- antes: solo saltos exactos (en 720 quedaba un cuadro de 600 con bordes negros)
    escala = s  -- MaximotOS: llena toda la pantalla (720 / 200 = 3.6)
    -- local nuevo = (escala >= 2) and math.min(6, math.floor(escala)) or 1
    local nuevo = (escala >= 2) and math.min(6, escala) or 1  -- MaximotOS: se dibuja directo a la resolucion de la pantalla
    if nuevo ~= RES or not canvas then
        RES = nuevo
        canvas = lg.newCanvas(math.floor(W * RES + 0.5), math.floor(H * RES + 0.5))
    end
    offX = math.floor((w - W * escala) / 2)
    offY = math.floor((h - H * escala) / 2)
end

function love.update(dt)
    dt = math.min(dt, 1 / 20)
    G.reloj = G.reloj + dt
    stickMenus()
    if G.estado == "carrera" then actualizarCarrera(dt)
    elseif G.estado ~= "pausa" and G.estado ~= "resultado" then
        fondo.z = (fondo.z + 6500 * dt) % PISTAS[fondo.pista].largo
        local s = PISTAS[fondo.pista].segs[segIdx(PISTAS[fondo.pista], fondo.z)]
        fondo.cx = (fondo.cx or 0) + s.curva * dt * 8
    end
    if G.estado == "resultado" and G.pista then
        -- la carrera sigue de fondo un ratito
        G.msgT = 0
    end
end

function love.draw()
    lg.setCanvas(canvas)
    lg.clear(C.fondo[1], C.fondo[2], C.fondo[3], 1)
    lg.push("all")
    lg.scale(RES, RES)
    lg.setLineStyle("rough")
    local e = G.estado
    if e == "carrera" or e == "pausa" or e == "resultado" then
        dibujarCarrera()
        if e == "pausa" then
            lg.setColor(C.fondo[1], C.fondo[2], C.fondo[3], 0.7); lg.rectangle("fill", 0, 0, W, H)
            centro("PAUSA", 50, 3, C.amarillo)
            for i, op in ipairs({"SEGUIR", "REINICIAR", "SALIR AL MENU"}) do
                local sel = i == pausaSel
                panel(50, 84 + (i - 1) * 22, 100, 18, sel and C.amarillo or C.oscuro)
                centro(op, 90 + (i - 1) * 22, 1, sel and C.amarillo or C.blanco)
            end
            botones({{"A", "OK"}, {"START", "SEGUIR"}}, 186)
        elseif e == "resultado" then dibujarResultado() end
    elseif e == "tabla" then dibujarTabla()
    elseif e == "trofeo" then dibujarTrofeoFinal()
    else dibujarMenus() end
    lg.pop()
    lg.setCanvas()
    lg.clear(0, 0, 0, 1)
    lg.setColor(1, 1, 1)
    lg.draw(canvas, offX, offY, 0, escala / RES, escala / RES)
end
