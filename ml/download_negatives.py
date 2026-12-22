"""Add a "none" class: everyday Open Images photos with no food in them, so the
scanner can say "not a fruit or vegetable" instead of guessing.

Usage: python download_negatives.py <same out dir as download_food_images.py> [count]
"""
import concurrent.futures as cf, csv, io, os, random, sys, urllib.request
from PIL import Image
import requests

out, n = sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else 600
GCS = "https://storage.googleapis.com/openimages/"
names = dict(csv.reader(io.TextIOWrapper(urllib.request.urlopen(GCS + "v7/oidv7-class-descriptions-boxable.csv"), "utf8")))
FOOD = {"Food", "Fruit", "Vegetable", "Apple", "Artichoke", "Banana", "Bell pepper", "Broccoli", "Cabbage", "Cantaloupe", "Carrot", "Common fig",
        "Common sunflower", "Cucumber", "Garden Asparagus", "Grape", "Grapefruit", "Lemon", "Mango", "Mushroom", "Orange", "Peach", "Pear", "Pineapple",
        "Pomegranate", "Potato", "Pumpkin", "Radish", "Squash (Plant)", "Strawberry", "Tomato", "Watermelon", "Winter melon", "Zucchini", "Coconut",
        "Salad", "Tree", "Plant", "Juice", "Baked goods", "Snack", "Dessert", "Fast food", "Dairy Product", "Seafood"}
seen = {}
for r in csv.DictReader(io.TextIOWrapper(urllib.request.urlopen(GCS + "v5/validation-annotations-bbox.csv"), "utf8")):
    seen.setdefault(r["ImageID"], set()).add(names.get(r["LabelName"], "?"))
ids = sorted(i for i, l in seen.items() if not l & FOOD)
random.seed(2); random.shuffle(ids); d = os.path.join(out, "img", "none"); os.makedirs(d, exist_ok=True)

def get(i):
    try:
        im = Image.open(io.BytesIO(requests.get(f"https://open-images-dataset.s3.amazonaws.com/validation/{i}.jpg", timeout=30).content))
        im.draft("RGB", (512, 512)); im = im.convert("RGB"); k = 256 / min(im.size)
        im.resize((round(im.width * k), round(im.height * k))).save(os.path.join(d, i + ".jpg"), quality=90); return 1
    except Exception: return 0

with cf.ThreadPoolExecutor(32) as ex: print(sum(ex.map(get, ids[:n])), "negatives of", len(ids), "candidates")
