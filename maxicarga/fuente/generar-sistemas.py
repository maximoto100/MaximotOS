# Genera Sistemas.cs (carpeta, nombre en espanol, extensiones) a partir de:
#  - el informe de la consola (es_systems.cfg real: nombre, ruta, extensiones)
#  - los nombres en espanol del tema (generar-tema.py)
# Uso: python -I generar-sistemas.py informe-consola.txt generar-tema.py Sistemas.cs
import re, sys

informe, tema, salida = sys.argv[1:4]
txt = open(informe, encoding='utf-8', errors='replace').read()
ini = txt.index('ES: sistemas')
fin = txt.index('=====================', ini + 30)
bloque = txt[ini:fin]

sistemas = []  # (carpeta, [ext])
for m in re.finditer(r'<name>(.*?)</name>\s*<path>(.*?)</path>\s*<extension>(.*?)</extension>', bloque, re.S):
    nombre_es = m.group(1).strip()  # nombre del sistema en la consola = carpeta del tema
    ruta = m.group(2).strip().rstrip('/')
    if not ruta.startswith('/roms/'):
        continue  # options, retroarch: no son juegos
    carpeta = ruta[len('/roms/'):]  # ej. pico-8/carts
    exts = sorted({e.lower() for e in m.group(3).split() if e.startswith('.')})
    if carpeta and exts and carpeta not in [s[0] for s in sistemas]:
        sistemas.append((carpeta, exts, nombre_es))

t = open(tema, encoding='utf-8').read()
nombres = {}
for m in re.finditer(r"^\s*'([\w\-]+)':\s*\('([^']+)'", t, re.M):
    nombres.setdefault(m.group(1), m.group(2))
for m in re.finditer(r"\('([\w\-]+)',\s*'([^']+)',\s*'\w+'\)", t):
    nombres.setdefault(m.group(1), m.group(2))

def cs(s):
    return '"' + s.replace('\\', '\\\\').replace('"', '\\"') + '"'

lin = ['// Generado por generar-sistemas.py. No editar a mano.',
       'namespace MaxiCarga {', 'static class SistemasDatos {',
       '  public static readonly string[][] Tabla = new string[][] {']
for carpeta, exts, nombre_es in sistemas:
    extra = {'mame2000': 'Arcade 2000', 'videopac': 'Consola con teclado 2', 'movies': 'Videos',
             'pico-8/carts': nombres.get('pico-8', 'Consola de fantasía')}
    nombre = nombres.get(carpeta) or nombres.get(nombre_es) or extra.get(carpeta, carpeta)
    lin.append('    new[] { %s, %s, %s, %s },' % (cs(carpeta), cs(nombre), cs(' '.join(exts)), cs(nombre_es)))
lin += ['  };', '}', '}']
open(salida, 'w', encoding='utf-8').write('\n'.join(lin) + '\n')
print('sistemas:', len(sistemas), ' sin nombre:', [c for c, _, n in sistemas if c not in nombres and n not in nombres])
