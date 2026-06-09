

import os
from PIL import Image
from tqdm import tqdm

INPUT_DIR = 'train'
OUTPUT_DIR = 'train_resized1'

SIZE = 512
QUALITY = 85


os.makedirs(OUTPUT_DIR, exist_ok=True)

files = [f for f in os.listdir(INPUT_DIR) if f.lower().endswith(".jpeg")]
print(f"Found {len(files)} images")

for fname in tqdm(files):
    in_path = os.path.join(INPUT_DIR, fname)
    out_path = os.path.join(OUTPUT_DIR, fname)

    try:
        img = Image.open(in_path).convert("RGB")

        w, h = img.size
        scale = SIZE / max(w, h)
        nw, nh = int(w * scale), int(h * scale)

        img = img.resize((nw, nh), Image.BICUBIC)

        canvas = Image.new("RGB", (SIZE, SIZE), (0, 0, 0))
        canvas.paste(img, ((SIZE - nw) // 2, (SIZE - nh) // 2))

        canvas.save(out_path, "JPEG", quality=QUALITY)

    except Exception as e:
        print("Skipping:", fname, e)
