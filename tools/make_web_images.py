"""Crea le immagini del sito: anteprima dei link (web/anteprima.jpg), favicon.ico e icona-192.png.
Uso:  python tools/make_web_images.py     Servono Pillow e Chrome."""
import os, subprocess, tempfile
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
CHROME = os.environ.get("CHROME", r"C:\Program Files\Google\Chrome\Application\chrome.exe")
CARDS = ["05_BLUE", "20_RED", "10_GREEN", "09_PURPLE"]   # una per colore
uri = lambda p: (ROOT / p).as_uri()

cards = "".join(f'<img src="{uri(f"assets/cards/{c}.webp")}" style="transform:translateY({abs(i - 1.5) * 16 - 8}px) rotate({(i - 1.5) * 7}deg)">'
                for i, c in enumerate(CARDS))
html = f"""<meta charset="utf-8"><style>
@font-face {{ font-family: Metal; src: url({uri('assets/fonts/MetalMania-Regular.ttf')}); }}
@font-face {{ font-family: Testo; src: url({uri('assets/fonts/ChakraPetch-Medium.ttf')}); }}
body {{ margin: 0; width: 1200px; height: 630px; overflow: hidden; text-align: center; color: #fff1c9; font: 34px Testo;
  background: radial-gradient(circle at 20% 75%, #0d3aa8, transparent 55%), radial-gradient(circle at 82% 25%, #4a1a9c, transparent 55%), #02040f; }}
h1 {{ font: 400 168px/1 Metal; margin: 26px 0 0; background: linear-gradient(#e2faff 20%, #3f86ff 85%); -webkit-background-clip: text; color: transparent; }}
p {{ margin: 2px 0 26px; }}
img {{ width: 236px; border-radius: 12px; margin: 0 -4px; box-shadow: 0 0 34px #000c; }}
</style><h1>Treasure Rush</h1><p>Duelli di carte, gratis nel browser</p>{cards}"""
with tempfile.TemporaryDirectory() as t:
    page, png = Path(t) / "a.html", Path(t) / "a.png"
    page.write_text(html, encoding="utf-8")
    subprocess.run([CHROME, "--headless", "--disable-gpu", "--hide-scrollbars", "--allow-file-access-from-files", f"--user-data-dir={t}/p",
                    "--window-size=1200,800", "--virtual-time-budget=4000", f"--screenshot={png}", page.as_uri()], check=True, capture_output=True, timeout=50)
    Image.open(png).convert("RGB").crop((0, 0, 1200, 630)).save(ROOT / "web/anteprima.jpg", quality=86, optimize=True)   # WhatsApp vuole un file leggero
icon = Image.open(ROOT / "icon.png")
icon.save(ROOT / "web/favicon.ico", sizes=[(16, 16), (32, 32), (48, 48)])
icon.resize((192, 192), Image.LANCZOS).save(ROOT / "web/icona-192.png")
