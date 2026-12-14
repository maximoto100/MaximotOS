"""MaximotOS - genera el tema del menu (EmulationStation) a partir del diseno C.

Paso 1 (este script, modo html): escribe render.html con todas las tarjetas de
consola y los fondos, mas render.json con donde recortar cada imagen.
Paso 2: Edge toma una captura de render.html y PowerShell recorta las imagenes.
Paso 3 (modo xml): escribe los theme.xml del tema en la carpeta maximotos.

Uso: python generar-tema.py html|xml CONSOLA.dc.html CARPETA_SALIDA
"""
import json, os, re, sys

MODO, CONSOLA, SALIDA = sys.argv[1], sys.argv[2], sys.argv[3]
TEMA = os.path.join(SALIDA, 'maximotos')

# carpeta: (nombre en el menu, tipo de dibujo, color, oscuro, pantalla, tinte)
S = {
 'ports': ('Juegos Maximot', 'maximot', '#ffc61a', '#2a2d38', '#8fe3ff', '#fff4cc'),
 'love2d': ('Juegos Maximot', 'maximot', '#ffc61a', '#2a2d38', '#8fe3ff', '#fff4cc'),
 'maximotogames': ('Maximoto Games', 'maximot', '#e3263b', '#2a2d38', '#ffd23f', '#fff4cc'),
 'nes': ('Consola 8 bits', 'nes', '#d3d5dd', '#c8364a', '#ff5a6e', '#fde6e9'),
 'famicom': ('8 bits japonesa', 'nes', '#e9e3d3', '#b8336a', '#ff5a6e', '#fbeaea'),
 'fds': ('8 bits con disquete', 'fds', '#f0f0f3', '#c8364a', '#ff5a6e', '#fde6e9'),
 'snes': ('Consola 16 bits', 'snes', '#c9cad6', '#7b6fd6', '#3ddc84', '#ecebfa'),
 'sfc': ('16 bits japonesa', 'snes', '#e4e4ea', '#e0404f', '#ffd23f', '#fbeaea'),
 'gb': ('Portátil clásica', 'gb', '#cfd0d8', '#b8336a', '#a9c46c', '#e8efe2'),
 'gbc': ('Portátil a color', 'gbc', '#2fb8a6', '#2a2d38', '#c8e6a0', '#dcf3ef'),
 'gba': ('Portátil avanzada', 'gba', '#6c5ce7', '#2b2470', '#8fe3ff', '#e9e6ff'),
 'megadrive': ('16 bits negra', 'md', '#24262e', '#e0404f', '#ff5a6e', '#e4e5ea'),
 'genesis': ('16 bits americana', 'md', '#2f323d', '#4f7bd9', '#8fe3ff', '#e2ecfb'),
 'psx': ('Consola de disco', 'psx', '#c4c7d2', '#6b6f80', '#4fa3ff', '#e2ecfb'),
 'n64': ('Consola 64 bits', 'n64', '#3a3d4c', '#21a35b', '#3ddc84', '#dff3e8'),
 'nds': ('Doble pantalla', 'nds', '#c9cbd4', '#8a8e9c', '#8fe3ff', '#ececf2'),
 'psp': ('Portátil de discos', 'psp', '#1f2027', '#5d6070', '#8fe3ff', '#e4e5ea'),
 'dreamcast': ('Consola 128 bits', 'dc', '#eef0f4', '#f08a24', '#8fe3ff', '#fdebd8'),
 'saturn': ('32 bits de discos', 'saturn', '#3a3d4c', '#e0404f', '#8fe3ff', '#e4e5ea'),
 'segacd': ('16 bits con disco', 'segacd', '#2a2c35', '#e0404f', '#8fe3ff', '#e4e5ea'),
 'sega32x': ('16 bits con hongo', 's32x', '#2f323d', '#e0404f', '#8fe3ff', '#fde6e9'),
 'pcenginecd': ('Consola mini con disco', 'pcecd', '#f0f0f3', '#e0404f', '#8fe3ff', '#fbeaea'),
 'mame2003': ('Arcade', 'arcade', '#4f7bd9', '#2a2d38', '#8fe3ff', '#e2ecfb'),
 'mame': ('Arcade', 'arcade', '#4f7bd9', '#2a2d38', '#8fe3ff', '#e2ecfb'),
 'arcade': ('Arcade variado', 'arcade', '#21a35b', '#2a2d38', '#ffd23f', '#dff3e8'),
 'fbneo': ('Arcade clásico', 'arcade', '#e0404f', '#2a2d38', '#ffd23f', '#fde6e9'),
 'hbmame': ('Arcade casero', 'arcade', '#f08a24', '#2a2d38', '#8fe3ff', '#fdebd8'),
 'neogeo': ('Arcade de casa', 'neogeo', '#1f2027', '#d4a017', '#8fe3ff', '#fff4cc'),
 'neogeocd': ('Arcade de casa con disco', 'neocd', '#2a2c35', '#d4a017', '#8fe3ff', '#fff4cc'),
 'cps1': ('Peleas arcade 1', 'candy', '#eceef4', '#4f7bd9', '#8fe3ff', '#e2ecfb'),
 'cps2': ('Peleas arcade 2', 'candy', '#f6d34a', '#2a2d38', '#8fe3ff', '#fff4cc'),
 'cps3': ('Peleas arcade 3', 'candy', '#3a3d4c', '#e0404f', '#ff9f43', '#e4e5ea'),
 'openbor': ('Peleas callejeras', 'openbor', '#e0404f', '#ffd23f', '#8fe3ff', '#fde6e9'),
 'mastersystem': ('8 bits negra', 'sms', '#23252d', '#e0404f', '#ff5a6e', '#fde6e9'),
 'gamegear': ('Portátil negra', 'gg', '#2a2c35', '#4f7bd9', '#8fe3ff', '#e4e5ea'),
 'pcengine': ('Consola mini', 'pce', '#f0f0f3', '#e0404f', '#8fe3ff', '#fbeaea'),
 'atari2600': ('Consola de madera', 'a2600', '#1f2027', '#8a5a2b', '#8fe3ff', '#f3e6d8'),
 'atari5200': ('Consola grande de palanca', 'sg1000', '#3a3d4c', '#c9ccd6', '#8fe3ff', '#ececf2'),
 'atari7800': ('Consola de palanca', 'sg1000', '#2a2c35', '#c9ccd6', '#8fe3ff', '#ececf2'),
 'atarilynx': ('Portátil larga', 'lynx', '#2a2c35', '#f08a24', '#8fe3ff', '#fdebd8'),
 'ngpc': ('Portátil de bolsillo', 'ngp', '#c4c7d2', '#2a2d38', '#a9c46c', '#eceef3'),
 'ngp': ('Portátil de bolsillo', 'ngp', '#9ea2ae', '#2a2d38', '#a9c46c', '#eceef3'),
 'wonderswancolor': ('Portátil delgada', 'ws', '#7bc4e8', '#2a2d38', '#c8e6a0', '#e2f2fb'),
 'wonderswan': ('Portátil delgada', 'ws', '#c4c7d2', '#2a2d38', '#c8e6a0', '#eceef3'),
 'virtualboy': ('Visor rojo 3D', 'vb', '#2a2c35', '#e0404f', '#ff5a6e', '#fde6e9'),
 'gameandwatch': ('Maquinita de pantalla', 'gw', '#d9d3c3', '#c8364a', '#c8d0b0', '#f3efe6'),
 'msx': ('Computadora con teclas', 'compu', '#2a2c35', '#5d6070', '#8fe3ff', '#e4e5ea'),
 'vectrex': ('Pantalla de vectores', 'vectrex', '#1f2027', '#e0404f', '#5ee7ff', '#e4e5ea'),
 'coleco': ('Consola de teclado', 'coleco', '#1f2027', '#8a8e9c', '#8fe3ff', '#ececf2'),
 'pokemonmini': ('Portátil mini', 'pokemini', '#6cb4ee', '#2a2d38', '#c8e6a0', '#e2f2fb'),
 'sg-1000': ('8 bits de palanca', 'sg1000', '#1f2027', '#e0404f', '#8fe3ff', '#fde6e9'),
 'dos': ('Computadora', 'dos', '#e7dfcf', '#a89f8c', '#1a2a8c', '#efe9dc'),
 'c64': ('Computadora clásica', 'compu', '#d9cfb8', '#8a7a5c', '#8fe3ff', '#efe9dc'),
 'pico-8': ('Consola de fantasía', 'pico8', '#ff77a8', '#1d2b53', '#00e436', '#ffe4ef'),
 'tic80': ('Fantasía 80', 'tic', '#333c57', '#94b0c2', '#8fe3ff', '#e6ebf2'),
 'j2me': ('Juegos de celular', 'phone', '#3a3d4c', '#8a8e9c', '#a9c46c', '#ececf2'),
 'scummvm': ('Aventuras de clic', 'aventura', '#3a6ea5', '#6b3e1f', '#8fe3ff', '#e2ecfb'),
 'easyrpg': ('Juegos de rol', 'rpg', '#6c5ce7', '#8a5a2b', '#8fe3ff', '#e9e6ff'),
 'doom': ('Disparos en pasillos', 'pasillo', '#3a3d4c', '#15171e', '#ff5a6e', '#e4e5ea'),
}
# resto de carpetas de la memoria: (carpeta, nombre, tipo de dibujo); color automatico
_PALETA = [('#4f7bd9', '#2a2d38', '#8fe3ff', '#e2ecfb'), ('#e0404f', '#2a2d38', '#ffd23f', '#fde6e9'),
           ('#21a35b', '#2a2d38', '#c8e6a0', '#dff3e8'), ('#f08a24', '#2a2d38', '#8fe3ff', '#fdebd8'),
           ('#6c5ce7', '#2b2470', '#8fe3ff', '#e9e6ff'), ('#3a3d4c', '#8a8e9c', '#8fe3ff', '#ececf2')]
_MAS = [
 ('wolf', 'Disparos en laberinto', 'pasillo'), ('atari800', 'Computadora de 8 bits', 'compu'),
 ('atarixegs', 'Computadora consola', 'compu'), ('atarist', 'Computadora de 16 bits', 'compu'),
 ('amiga', 'Computadora de discos', 'compu'), ('amigacd32', 'Consola de CD 32', 'psx'),
 ('amstradcpc', 'Computadora con casete', 'compu'), ('zxspectrum', 'Computadora mini', 'compu'),
 ('zx81', 'Computadora pequeñita', 'compu'), ('c16', 'Computadora 16', 'compu'), ('c128', 'Computadora 128', 'compu'),
 ('vic20', 'Computadora 20', 'compu'), ('bbcmicro', 'Computadora escolar', 'compu'), ('dragon32', 'Computadora dragón', 'compu'),
 ('coco3', 'Computadora a color', 'compu'), ('thomson', 'Computadora francesa', 'compu'), ('tvc', 'Computadora tele', 'compu'),
 ('enterprise', 'Computadora empresa', 'compu'), ('x1', 'Computadora japonesa', 'compu'), ('x68000', 'Computadora arcade', 'compu'),
 ('pc98', 'Computadora japonesa 98', 'compu'), ('apple2', 'Computadora de manzana', 'compu'), ('ti99', 'Computadora 99', 'compu'),
 ('msx2', 'Computadora con teclas 2', 'compu'), ('vmac', 'Computadora clásica mini', 'compu'), ('gx4000', 'Consola de casete', 'md'),
 ('atomiswave', 'Arcade moderno', 'arcade'), ('naomi', 'Arcade 128 bits', 'arcade'), ('alg', 'Arcade de pistola', 'arcade'),
 ('daphne', 'Arcade de caricatura', 'arcade'), ('cavestory', 'Aventura en la cueva', 'rpg'), ('solarus', 'Aventuras de acción', 'rpg'),
 ('3do', 'Consola de discos 3D', 'psx'), ('pcfx', 'Consola de discos mini', 'pcecd'), ('atarijaguar', 'Consola 64 bits negra', 'md'),
 ('channelf', 'Consola pionera', 'a2600'), ('odyssey2', 'Consola con teclado', 'coleco'), ('intellivision', 'Consola de disco de control', 'coleco'),
 ('astrocde', 'Consola arcade de casa', 'a2600'), ('advision', 'Visor de luces', 'vb'), ('scv', 'Consola casera japonesa', 'sg1000'),
 ('supervision', 'Portátil de bolsillo verde', 'gb'), ('megaduck', 'Portátil pato', 'gb'), ('satellaview', '16 bits por satélite', 'snes'),
 ('sufami', '16 bits de cartuchos dobles', 'snes'), ('snesmsu1', '16 bits con música CD', 'snes'), ('snes-hacks', '16 bits modificados', 'snes'),
 ('sgb', 'Portátil en la tele', 'gb'), ('msumd', '16 bits negra con música', 'md'), ('supergrafx', 'Consola mini súper', 'pce'),
 ('turbografx', 'Consola mini americana', 'pce'), ('turbografxcd', 'Consola mini con disco 2', 'pcecd'), ('n64dd', '64 bits con disco', 'n64'),
 ('pspminis', 'Portátil de discos mini', 'psp'), ('vmu', 'Memoria con pantalla', 'pokemini'), ('uzebox', 'Consola casera', 'pico8'),
 ('arduboy', 'Consola tarjetita', 'pokemini'), ('wasm4', 'Fantasía 4 colores', 'tic'), ('lowresnx', 'Fantasía baja resolución', 'tic'),
 ('vircon32', 'Consola virtual 32', 'pico8'), ('puzzlescript', 'Rompecabezas', 'tic'), ('gametank', 'Consola tanque', 'pico8'),
 ('pico', 'Consola de dibujar', 'pico8'), ('onscripter', 'Novelas visuales', 'aventura'), ('pymo', 'Novelas visuales 2', 'aventura'),
 ('krkr2', 'Novelas visuales 3', 'aventura'), ('palm', 'Agenda de bolsillo', 'phone'), ('flash', 'Juegos de navegador', 'aventura'),
 ('mv', 'Consola de cartuchos', 'sg1000'), ('piece', 'Portátil pieza', 'gb'), ('bbk', 'Consola educativa', 'compu'),
 ('makecode', 'Juegos para crear', 'tic'), ('native32', 'Juegos de computadora', 'dos'), ('spmp8000', 'Reproductor de juegos', 'phone'),
 ('gc', 'Consola de cubo', 'n64'), ('wii', 'Consola de movimiento', 'psx'), ('ps2', 'Consola de discos 2', 'psx'),
 ('3ds', 'Portátil doble 3D', 'nds'), ('neogeocd', 'Arcade de casa con disco', 'neocd'), ('atari2600', 'Consola de madera', 'a2600'),
 ('wonderswan', 'Portátil delgada', 'ws'), ('ngp', 'Portátil de bolsillo', 'ngp'), ('pokemonmini', 'Portátil mini', 'pokemini'),
]
for _i, (_c, _n, _t) in enumerate(_MAS):
    if _c not in S:
        S[_c] = (_n, _t) + _PALETA[_i % len(_PALETA)]

# colecciones automaticas del menu: dibujo propio
COLECCION = {
 'auto-favorites': ('Mis favoritos', 'like', '#5b3fd9', '#fff4cc'),
 'auto-lastplayed': ('Jugados hace poco', 'reloj', '#2f8cf0', '#e2ecfb'),
 'auto-allgames': ('Todos los juegos', 'todos', '#1fae6b', '#dff3e8'),
 'options': ('Opciones', 'engrane', '#5d6070', '#ececf2'),
 'tools': ('Opciones', 'engrane', '#5d6070', '#ececf2'),
}
ICONOS = {
 'like': '<path d="M110 96 h22 v64 h-22z M136 160 V98 l26 -44 c8 -12 26 -6 22 10 l-8 28 h38 c10 0 18 10 15 20 l-14 40 c-2 6 -8 10 -15 10z" fill="#fff"/>',
 'reloj': '<circle cx="150" cy="104" r="62" fill="#fff"/><path d="M150 66 V106 L176 122" stroke="{c}" stroke-width="12" fill="none" stroke-linecap="round"/>',
 'engrane': '<g transform="translate(150 104)"><g fill="#fff">' + ''.join(f'<rect x="-12" y="-70" width="24" height="30" rx="5" transform="rotate({a})"/>' for a in range(0, 360, 45)) + '</g><circle r="50" fill="#fff"/><circle r="20" fill="{c}"/></g>',
 'todos': '<g fill="#fff"><rect x="96" y="50" width="48" height="48" rx="10"/><rect x="156" y="50" width="48" height="48" rx="10"/><rect x="96" y="110" width="48" height="48" rx="10"/><rect x="156" y="110" width="48" height="48" rx="10"/></g>',
}
FONDOS = ['liso', 'flores', 'arcoiris', 'cubos', 'galaxia']
FONDO_NOMBRE = {'liso': 'Liso', 'flores': 'Flores', 'arcoiris': 'Arcoíris', 'cubos': 'Cubos y monedas', 'galaxia': 'Galaxia'}


def dibujos():
    c = open(CONSOLA, encoding='utf-8').read()
    viejos = {'esMaximot': 'maximot', 'esGb': 'gb', 'esGba': 'gba', 'esNes': 'nes', 'esSnes': 'snes',
              'esMd': 'md', 'esPsx': 'psx', 'esN64': 'n64'}
    out = {}
    for m in re.finditer(r'<sc-if value="\{\{ (\S+) \}\}"[^>]*>\s*(<svg.*?</svg>)\s*</sc-if>', c, re.S):
        k = m.group(1)
        t = viejos.get(k, k[3:] if k.startswith('es.') else k)
        out[t] = m.group(2)
    return out


def svg_de(base, color, oscuro, pantalla):
    s = base.replace('{{color}}', color).replace('{{oscuro}}', oscuro).replace('{{pantalla}}', pantalla)
    s = s.replace('style="width: 100%; height: 100%"', 'width="300" height="200"')
    return s


def esc(t):
    return t.replace('&', '&amp;').replace('<', '&lt;')


TW, TH = 640, 480  # tarjeta de consola


def tarjeta(nombre, svg, tinte, oscuro_txt='#14161d'):
    # El nombre ya NO va dibujado en la tarjeta: va como texto del tema (nombre.xml de cada consola)
    # para que se pueda cambiar desde MaxiCarga o desde la consola sin volver a dibujar la imagen.
    return f'<div class="t" style="background:{tinte}"><div class="d">{svg}</div></div>'
    # antes: f'<div class="n" style="color:{oscuro_txt}">{esc(nombre)}</div>'


def fondo(k):
    w = 720
    if k == 'liso':
        return f'<svg width="{w}" height="{w}"><rect width="{w}" height="{w}" fill="#f3f4f7"/></svg>'
    if k == 'flores':
        flores = ''
        pos = [(60, 80), (200, 40), (380, 90), (560, 50), (680, 160), (40, 300), (690, 360), (90, 560), (260, 660), (470, 640), (650, 600), (330, 230), (560, 300), (150, 430)]
        cols = ['#ff8fab', '#ffd23f', '#7bc4e8', '#b39ddb', '#ff9f43']
        for i, (x, y) in enumerate(pos):
            col = cols[i % len(cols)]
            pet = ''.join(f'<circle cx="{x + 16 * __import__("math").cos(a * 1.2566)}" cy="{y + 16 * __import__("math").sin(a * 1.2566)}" r="13" fill="{col}"/>' for a in range(5))
            flores += pet + f'<circle cx="{x}" cy="{y}" r="9" fill="#fff6d6"/>'
        return f'<svg width="{w}" height="{w}"><rect width="{w}" height="{w}" fill="#eef8e6"/><g opacity=".55">{flores}</g></svg>'
    if k == 'arcoiris':
        arcos = ''
        for (x, y, s) in [(110, 140, 1), (560, 110, .8), (360, 420, 1.2), (90, 640, .9), (640, 650, 1)]:
            for i, col in enumerate(['#ff6b6b', '#ffa94d', '#ffd43b', '#69db7c', '#4dabf7', '#9775fa']):
                r = (70 - i * 9) * s
                arcos += f'<path d="M{x - r} {y} A{r} {r} 0 0 1 {x + r} {y}" fill="none" stroke="{col}" stroke-width="{9 * s}"/>'
            arcos += f'<ellipse cx="{x - 60 * s}" cy="{y}" rx="{30 * s}" ry="{14 * s}" fill="#fff"/><ellipse cx="{x + 60 * s}" cy="{y}" rx="{30 * s}" ry="{14 * s}" fill="#fff"/>'
        return f'<svg width="{w}" height="{w}"><rect width="{w}" height="{w}" fill="#eaf6ff"/><g opacity=".5">{arcos}</g></svg>'
    if k == 'cubos':
        cosas = ''
        cols = ['#ffb000', '#e3263b', '#3ddc84', '#4f7bd9']
        for i, (x, y) in enumerate([(40, 60), (600, 40), (300, 110), (90, 330), (640, 300), (420, 560), (40, 600), (600, 610), (240, 460)]):
            cosas += f'<rect x="{x}" y="{y}" width="56" height="56" rx="6" fill="{cols[i % 4]}" stroke="#14081f" stroke-width="4"/>'
        for (x, y) in [(200, 60), (480, 140), (180, 250), (520, 420), (330, 660), (140, 520), (680, 480)]:
            cosas += f'<circle cx="{x}" cy="{y}" r="20" fill="#ffd23f" stroke="#14081f" stroke-width="4"/><rect x="{x - 4}" y="{y - 12}" width="8" height="24" rx="3" fill="#c99300"/>'
        return f'<svg width="{w}" height="{w}"><rect width="{w}" height="{w}" fill="#dff1ff"/><g opacity=".5">{cosas}</g></svg>'
    if k == 'galaxia':
        import random
        rnd = random.Random(7)
        est = ''.join(f'<circle cx="{rnd.randint(0, w)}" cy="{rnd.randint(0, w)}" r="{rnd.choice([1, 1.5, 2, 2.5])}" fill="#fff" opacity="{rnd.choice([.5, .7, .9])}"/>' for _ in range(120))
        naves = ''
        for (x, y, r) in [(110, 120, -20), (600, 200, 15), (140, 590, 10), (580, 600, -10), (360, 60, 0)]:
            naves += (f'<g transform="translate({x} {y}) rotate({r}) scale(.5)"><path d="M0 -60 C16 -40 22 -10 22 16 L44 44 L44 60 L20 48 L16 60 H-16 L-20 48 L-44 60 L-44 44 L-22 16 C-22 -10 -16 -40 0 -60z" fill="#e3263b"/>'
                      f'<circle cx="0" cy="-12" r="12" fill="#7ee8ff"/><path d="M-10 60 L0 86 L10 60z" fill="#ffd23f"/></g>')
        return f'<svg width="{w}" height="{w}"><rect width="{w}" height="{w}" fill="#120c2e"/>{est}<g opacity=".7">{naves}</g></svg>'


def modo_html():
    D = dibujos()
    piezas, recortes = [], []
    x = y = 0
    fila = 0
    n = 0
    for carpeta, (nombre, tipo, color, oscuro, pant, tinte) in S.items():
        svg = svg_de(D[tipo], color, oscuro, pant)
        piezas.append((carpeta, tarjeta(nombre, svg, tinte)))
    for carpeta, (nombre, ico, col, tinte) in COLECCION.items():
        svg = f'<svg width="300" height="200" viewBox="0 0 300 200"><circle cx="150" cy="104" r="84" fill="{col}"/>{ICONOS[ico].format(c=col)}</svg>'
        piezas.append((carpeta, tarjeta(nombre, svg, tinte)))
    columnas = 6
    html = ['<!DOCTYPE html><html><head><meta charset="utf-8">'
            '<link href="https://fonts.googleapis.com/css2?family=Space+Grotesk:wght@700&display=swap" rel="stylesheet">'
            '<style>body{margin:0;background:transparent}'
            f'.t{{position:absolute;width:{TW - 20}px;height:{TH - 20}px;margin:10px;border-radius:52px;display:flex;flex-direction:column;align-items:center;justify-content:center;box-sizing:border-box;padding-top:8px}}'
            '.d svg{display:block;width:560px;height:374px}'
            ".n{font:700 50px 'Space Grotesk',sans-serif;letter-spacing:-.5px;text-align:center;line-height:1.05;padding:0 16px}"
            '.f{position:absolute}</style></head><body>']
    for i, (carpeta, h) in enumerate(piezas):
        cx, cy = (i % columnas) * TW, (i // columnas) * TH
        html.append(h.replace('class="t" style="', f'class="t" style="left:{cx}px;top:{cy}px;', 1))
        recortes.append({'archivo': f'{carpeta}/system.png', 'x': cx, 'y': cy, 'w': TW, 'h': TH})
    filas = (len(piezas) + columnas - 1) // columnas
    fy = filas * TH
    for i, k in enumerate(FONDOS):
        html.append(f'<div class="f" style="left:{i * 720}px;top:{fy}px">{fondo(k)}</div>')
        recortes.append({'archivo': f'_inc/fondo-{k}.png', 'x': i * 720, 'y': fy, 'w': 720, 'h': 720})
    html.append('</body></html>')
    open(os.path.join(SALIDA, 'render.html'), 'w', encoding='utf-8').write(''.join(html))
    ancho = max(columnas * TW, len(FONDOS) * 720)
    json.dump({'ancho': ancho, 'alto': fy + 720, 'recortes': recortes}, open(os.path.join(SALIDA, 'render.json'), 'w'))
    print(f'piezas: {len(piezas)}  lienzo: {ancho}x{fy + 720}')


SISTEMA = '''<theme>
	<formatVersion>7</formatVersion>
	<include>./../theme.xml</include>
	<view name="system">
		<image name="logo"><path>./system.png</path></image>
	</view>
	<view name="basic,detailed,video">
		<image name="logo_juegos" extra="true">
			<origin>0.5 0</origin><pos>0.79 0.035</pos><maxSize>0.36 0.24</maxSize>
			<path>./system.png</path><zIndex>4</zIndex>
		</image>
	</view>
	<include>./nombre.xml</include>
</theme>
'''

# nombre.xml: SOLO el nombre que se ve. MaxiCarga lo reescribe cuando alguien renombra la consola.
NOMBRE = '''<?xml version="1.0" encoding="UTF-8"?>
<theme>
	<formatVersion>7</formatVersion>
	<view name="system">
		<text name="nombre_consola" extra="true"><text>{n}</text></text>
	</view>
	<view name="basic,detailed,video">
		<text name="nombre_juegos" extra="true"><text>{n}</text></text>
	</view>
</theme>
'''


def modo_xml():
    f = '../_inc/fonts/Cabin-Bold.ttf'
    os.makedirs(os.path.join(TEMA, '_inc'), exist_ok=True)
    subset = '\n'.join(f'\t\t<include name="{k}" displayName="{FONDO_NOMBRE[k]}">./_inc/fondo-{k}.xml</include>' for k in FONDOS)
    open(os.path.join(TEMA, 'theme.xml'), 'w', encoding='utf-8').write(f'''<?xml version="1.0" encoding="UTF-8"?>
<!-- Tema MaximotOS (diseno C, mosaico claro). Fondos fijos, sin animacion, para no calentar la consola. -->
<theme>
	<formatVersion>7</formatVersion>
	<include>./main.xml</include>
	<subset name="Fondo" displayName="Fondo">
{subset}
	</subset>
</theme>
''')
    open(os.path.join(TEMA, 'main.xml'), 'w', encoding='utf-8').write(f'''<?xml version="1.0" encoding="UTF-8"?>
<theme>
	<formatVersion>7</formatVersion>

	<view name="system">
		<image name="fondo" extra="true">
			<pos>0 0</pos><size>1 1</size><zIndex>1</zIndex>
		</image>
		<text name="marca" extra="true">
			<text>maximotOS</text>
			<pos>0.05 0.04</pos><size>0.6 0.07</size>
			<fontPath>./_inc/fonts/Cabin-Bold.ttf</fontPath><fontSize>0.06</fontSize>
			<color>14161d</color><alignment>left</alignment><zIndex>5</zIndex>
		</text>
		<text name="lema" extra="true">
			<text>Elige una consola</text>
			<pos>0.05 0.11</pos><size>0.6 0.05</size>
			<fontPath>./_inc/fonts/Cabin-Bold.ttf</fontPath><fontSize>0.035</fontSize>
			<color>5b5f70</color><alignment>left</alignment><zIndex>5</zIndex>
		</text>
		<carousel name="systemcarousel">
			<type>horizontal</type>
			<pos>0 0.16</pos><size>1 0.56</size>
			<logoSize>0.8 0.54</logoSize><logoScale>1</logoScale>
			<maxLogoCount>1</maxLogoCount>
			<color>00000000</color><zIndex>5</zIndex>
		</carousel>
		<text name="nombre_consola" extra="true">
			<pos>0.04 0.72</pos><size>0.92 0.09</size>
			<fontPath>./_inc/fonts/Cabin-Bold.ttf</fontPath><fontSize>0.068</fontSize>
			<color>14161d</color><alignment>center</alignment><zIndex>6</zIndex>
		</text>
		<text name="systemInfo">
			<pos>0 0.81</pos><size>1 0.06</size>
			<fontPath>./_inc/fonts/Cabin-Bold.ttf</fontPath><fontSize>0.042</fontSize>
			<color>14161d</color><backgroundColor>00000000</backgroundColor>
			<alignment>center</alignment><zIndex>5</zIndex>
		</text>
		<helpsystem name="help">
			<pos>0.03 0.94</pos>
			<fontPath>./_inc/fonts/Cabin-Bold.ttf</fontPath><fontSize>0.03</fontSize>
			<textColor>3d4150</textColor><iconColor>3d4150</iconColor>
		</helpsystem>
	</view>

	<view name="basic,detailed,video">
		<image name="fondo" extra="true">
			<pos>0 0</pos><size>1 1</size><zIndex>1</zIndex>
		</image>
		<image name="panel" extra="true">
			<pos>0.025 0.025</pos><size>0.56 0.9</size>
			<path>./_inc/panel.png</path><zIndex>2</zIndex>
		</image>
		<textlist name="gamelist">
			<pos>0.045 0.05</pos><size>0.52 0.85</size>
			<fontPath>./_inc/fonts/Cabin-Bold.ttf</fontPath><fontSize>0.036</fontSize>
			<lineSpacing>1.6</lineSpacing>
			<selectorColor>5b3fd9</selectorColor><selectedColor>ffffff</selectedColor>
			<primaryColor>14161d</primaryColor><secondaryColor>5b3fd9</secondaryColor>
			<alignment>left</alignment><horizontalMargin>0.012</horizontalMargin>
			<forceUppercase>0</forceUppercase><zIndex>3</zIndex>
		</textlist>
		<text name="nombre_juegos" extra="true">
			<pos>0.61 0.28</pos><size>0.36 0.05</size>
			<fontPath>./_inc/fonts/Cabin-Bold.ttf</fontPath><fontSize>0.036</fontSize>
			<color>14161d</color><alignment>center</alignment><zIndex>4</zIndex>
		</text>
		<helpsystem name="help">
			<pos>0.03 0.945</pos>
			<fontPath>./_inc/fonts/Cabin-Bold.ttf</fontPath><fontSize>0.028</fontSize>
			<textColor>3d4150</textColor><iconColor>3d4150</iconColor>
		</helpsystem>
	</view>

	<view name="detailed">
		<image name="md_image">
			<origin>0.5 0.5</origin><pos>0.79 0.55</pos><maxSize>0.38 0.34</maxSize><zIndex>4</zIndex>
		</image>
	</view>
	<!-- vista con video: solo el video (antes se encimaba con la portada); la portada se muestra
	     dentro del mismo cuadro mientras el video empieza (showSnapshot) -->
	<view name="video">
		<image name="md_image">
			<pos>2 2</pos><size>0 0</size><visible>false</visible>
		</image>
		<video name="md_video">
			<origin>0.5 0.5</origin><pos>0.79 0.55</pos><maxSize>0.38 0.34</maxSize><zIndex>5</zIndex>
			<delay>1</delay><showSnapshotNoVideo>true</showSnapshotNoVideo><showSnapshotDelay>true</showSnapshotDelay>
		</video>
	</view>
	<view name="detailed,video">
		<text name="md_description"><pos>2 2</pos><size>0 0</size></text>
		<text name="md_lbl_rating, md_lbl_releasedate, md_lbl_developer, md_lbl_publisher, md_lbl_genre, md_lbl_players, md_lbl_lastplayed, md_lbl_playcount">
			<pos>2 2</pos>
		</text>
		<rating name="md_rating"><pos>2 2</pos></rating>
		<datetime name="md_releasedate, md_lastplayed"><pos>2 2</pos></datetime>
		<text name="md_developer, md_publisher, md_genre, md_players, md_playcount"><pos>2 2</pos></text>
	</view>

	<view name="screen">
		<batteryIndicator name="batteryIndicator">
			<pos>0.9 0.035</pos><size>0.06 0.06</size>
		</batteryIndicator>
	</view>
</theme>
''')
    for k in FONDOS:
        oscuro = k == 'galaxia'
        txt = 'ffffff' if oscuro else '14161d'
        sub = 'c8b8ff' if oscuro else '5b5f70'
        open(os.path.join(TEMA, '_inc', f'fondo-{k}.xml'), 'w', encoding='utf-8').write(f'''<theme>
	<formatVersion>7</formatVersion>
	<view name="system,basic,detailed,video">
		<image name="fondo"><path>./fondo-{k}.png</path></image>
	</view>
	<view name="system">
		<text name="marca"><color>{txt}</color></text>
		<text name="lema"><color>{sub}</color></text>
		<text name="systemInfo"><color>{txt}</color></text>
		<helpsystem name="help"><textColor>{txt}</textColor><iconColor>{txt}</iconColor></helpsystem>
	</view>
	<view name="basic,detailed,video">
		<helpsystem name="help"><textColor>{txt}</textColor><iconColor>{txt}</iconColor></helpsystem>
	</view>
</theme>
''')
    for carpeta in list(S) + list(COLECCION):
        d = os.path.join(TEMA, carpeta)
        os.makedirs(d, exist_ok=True)
        open(os.path.join(d, 'theme.xml'), 'w', encoding='utf-8').write(SISTEMA)
        nombre = S[carpeta][0] if carpeta in S else COLECCION[carpeta][0]
        open(os.path.join(d, 'nombre.xml'), 'w', encoding='utf-8').write(NOMBRE.format(n=esc(nombre)))
    print('xml listos:', len(S) + len(COLECCION), 'consolas')


if __name__ == '__main__':
    modo_html() if MODO == 'html' else modo_xml()
