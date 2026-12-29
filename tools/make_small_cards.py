"""Versioni a meta' misura delle carte, per l'elenco dell'editor (assets/cards_small).
Da rifare quando cambiano le illustrazioni:  python tools/make_small_cards.py"""
import glob, os
from PIL import Image
os.makedirs('assets/cards_small', exist_ok=True)
for f in sorted(glob.glob('assets/cards/*.webp')):
    im = Image.open(f).convert('RGBA')
    im.resize((im.width // 2, im.height // 2), Image.LANCZOS).save('assets/cards_small/' + os.path.basename(f), quality=92, method=4)
print(len(glob.glob('assets/cards_small/*.webp')), 'carte')
