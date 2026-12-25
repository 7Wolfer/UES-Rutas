"""Regenera los íconos de la app con la llama bien proporcionada y centrada.

La llama del logosímbolo es alta y angosta (136:356). Se extrae de
assets/brand/ues_llama_base.png (alfa), se escala SIN deformar (misma escala en
x e y) y se centra con el margen indicado para cada pieza.
Uso: python3 scripts/regenerar_iconos.py
"""
from PIL import Image

ORANGE = (255, 108, 14)


def llama():
    src = Image.open("assets/brand/ues_llama_base.png").convert("RGBA")
    return src.crop(src.split()[3].getbbox())


def componer(tam, frac_alto, fondo, destino):
    fl = llama()
    alto = round(tam * frac_alto)
    ancho = round(fl.width * alto / fl.height)  # relación de aspecto intacta
    fl = fl.resize((ancho, alto), Image.LANCZOS)
    lienzo = Image.new("RGBA", (tam, tam), fondo)
    lienzo.alpha_composite(fl, ((tam - ancho) // 2, (tam - alto) // 2))
    lienzo.save(destino)


# frac_alto: parte del alto del lienzo que ocupa la llama.
componer(1024, 0.80, (255, 255, 255, 255), "assets/brand/icono_app.png")
componer(1024, 0.56, (0, 0, 0, 0), "assets/brand/icono_adaptivo_fg.png")  # zona segura 66 %
componer(512, 0.90, (0, 0, 0, 0), "assets/brand/icono_web.png")
for t in (192, 512):
    componer(t, 0.90, (0, 0, 0, 0), f"web/icons/Icon-{t}.png")
    componer(t, 0.58, (255, 255, 255, 255), f"web/icons/Icon-maskable-{t}.png")
componer(64, 0.92, (0, 0, 0, 0), "web/favicon.png")
