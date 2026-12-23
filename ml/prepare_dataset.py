"""Merge all photo sources into <out>/{train,test}/<food>/ for train_food_model.py.

Usage: python prepare_dataset.py <download dir> <extra dir> <out dir>

<download dir>  from download_food_images.py, download_negatives.py, add_grocery_photos.py
<extra dir>     holds clones / downloads of:
  vegetableopencv         github.com/moumouy188-lang/vegetableopencv  (train part of the "Vegetable Image
  Klasifikasi_Sayuran     github.com/NazwaChantika/Klasifikasi_Sayuran  Dataset": phone photos, S. Asian markets; test part)
  Learn-Fruits-Vegetables-Classification  github.com/agiftsanyazhar/... (Kaggle "Fruits and Vegetables Image Recognition")
  RawRipe                 github.com/ai-agriculture-circuits-and-systems/RawRipe  (CC BY 4.0)
  data-of-dates           github.com/simonsmithdatascience/data-of-dates (UCI Ajwa or Medjool, CC BY 4.0)
  Banana_Guava-Quality-Classification-using-CNN  github.com/saaadiii/...
  lvis_v1_train.json, lvis_v1_val.json    LVIS boxes on COCO photos, downloaded here from the public S3 buckets
  open_images/<food>/     extra Open Images photos
curated_photos.json lists the hand-checked Open Images ids for small classes, whose
labels were often wrong (olive oil bottles, pizzas, flowers).
"""
import collections, concurrent.futures as cf, glob, hashlib, io, json, os, random, sys
import numpy as np, requests
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
src, ext, out = map(os.path.abspath, sys.argv[1:4])
KEEP = json.load(open(HERE + "/curated_photos.json"))
CAP = {"openimages": 420, "market": 200, "web": 100, "rawripe": 200, "lvis": 120, "guava_paper": 40, "dates": 130}
random.seed(3)
MARKET = {"Bean": "green_beans", "Bitter_Gourd": "bitter_gourd", "Bottle_Gourd": "bottle_gourd", "Brinjal": "eggplant", "Broccoli": "broccoli",
          "Cabbage": "cabbage", "Capsicum": "bell_pepper", "Carrot": "carrot", "Cauliflower": "cauliflower", "Cucumber": "cucumber",
          "Papaya": "papaya", "Potato": "potato", "Pumpkin": "pumpkin", "Radish": "radish", "Tomato": "tomato"}
WEB = {"bell pepper": "bell_pepper", "capsicum": "bell_pepper", "paprika": "bell_pepper", "chilli pepper": "chili_pepper", "jalepeno": "chili_pepper",
       "corn": "corn", "sweetcorn": "corn", "raddish": "radish", "sweetpotato": "sweet_potato", "soy beans": None}
RAWRIPE = {"apples": "apple", "bananas": "banana", "coconuts": "coconut", "guavas": "guava", "litchis": "lychee", "mangoes": "mango", "oranges": "orange",
           "papayas": "papaya", "pomegranates": "pomegranate", "strawberries": "strawberry"}
LVIS = {"apple": "apple", "artichoke": "artichoke", "asparagus": "asparagus", "avocado": "avocado", "banana": "banana", "bell_pepper": "bell_pepper",
        "blackberry": "blackberry", "blueberry": "blueberry", "broccoli": "broccoli", "brussels_sprouts": "brussels_sprouts", "cantaloup": "cantaloupe",
        "carrot": "carrot", "cauliflower": "cauliflower", "celery": "celery", "cherry": "cherry", "coconut": "coconut", "cucumber": "cucumber",
        "edible_corn": "corn", "eggplant": "eggplant", "garlic": "garlic", "ginger": "ginger", "grape": "grapes", "green_bean": "green_beans",
        "green_onion": "spring_onion", "kiwi_fruit": "kiwi", "lemon": "lemon", "lettuce": "lettuce", "lime": "lime", "mandarin_orange": "orange",
        "mushroom": "mushroom", "onion": "onion", "orange_(fruit)": "orange", "papaya": "papaya", "peach": "peach", "pear": "pear", "pea_(food)": "peas",
        "persimmon": "persimmon", "pineapple": "pineapple", "potato": "potato", "pumpkin": "pumpkin", "radish": "radish", "raspberry": "raspberry",
        "strawberry": "strawberry", "sweet_potato": "sweet_potato", "tomato": "tomato", "turnip": "turnip", "watermelon": "watermelon", "zucchini": "zucchini"}
pics = lambda d: sorted(f for f in glob.glob(d + "/**/*", recursive=True) if f.lower().endswith((".jpg", ".jpeg", ".png")))
name = lambda f: os.path.splitext(os.path.basename(f))[0]
jobs = []  # (split, food, source, file or (url, box))


def add(food, source, files, split=None, share=.15):
    files = list(files); random.shuffle(files)
    n = 0 if split else max(4, round(share * len(files)))
    jobs.extend(("test", food, source, f) for f in files[:n])
    jobs.extend((split or "train", food, source, f) for f in files[n:][:CAP.get(source, 10**9)])


# The first Open Images split and the shop photos stay as they were, so new models are tested on the same photos.
first = json.load(open(HERE + "/first_test_split.json"))
for d in sorted(glob.glob(src + "/img/*")):
    food = os.path.basename(d)
    fs = [f for f in pics(d) if food not in KEEP or name(f) in KEEP[food]]
    if food in first:
        t = set(first[food]); add(food, "openimages", [f for f in fs if name(f) in t], "test")
        add(food, "openimages" if food != "none" else "none", [f for f in fs if name(f) not in t], "train")
    else: add(food, "openimages", fs, share=.2 if food in KEEP else .15)
for d in sorted(glob.glob(ext + "/open_images/*")):
    food = os.path.basename(d)
    fs = [f for f in pics(d) if food not in KEEP or name(f) in KEEP[food]]
    if food in first or food in KEEP or food in ("guava", "turnip", "lychee", "celery"): add(food, "none" if food == "none" else "openimages", fs, share=.2 if food in KEEP else .15)
for s in ("train", "test"):
    for d in glob.glob(f"{src}/grocery/{s}/*"): add(os.path.basename(d), "shop", pics(d), s)
for k, food in MARKET.items():
    add(food, "market", pics(f"{ext}/vegetableopencv/dataset/train/{k}"), "train")
    add(food, "market", pics(f"{ext}/Klasifikasi_Sayuran/src/test/{k}")[::4], "test")
for s, t in (("train", "train"), ("test", "test")):
    for d in glob.glob(f"{ext}/Learn-Fruits-Vegetables-Classification/Fruits_Vegetables/{s}/*"):
        k = os.path.basename(d); food = WEB.get(k, k)
        if food: add(food, "web", pics(d), t)
for k, food in RAWRIPE.items(): add(food, "rawripe", pics(f"{ext}/RawRipe/{k}"))
for k in ("Ajwa", "Medjool"): add("dates", "dates", pics(f"{ext}/data-of-dates/date_data/date_data/{k}"))
add("guava", "guava_paper", pics(ext + "/Banana_Guava-Quality-Classification-using-CNN/Fruits_data/Guava*"), "train")
for s in ("train", "val"):
    d = json.load(open(f"{ext}/lvis_v1_{s}.json")); cat = {c["id"]: LVIS.get(c["name"]) for c in d["categories"]}
    url = {i["id"]: i["coco_url"].replace("http://images.cocodataset.org", "https://s3.amazonaws.com/images.cocodataset.org") for i in d["images"]}
    best = {}
    for a in d["annotations"]:
        food, b = cat[a["category_id"]], a["bbox"]; k = (a["image_id"], food)
        if food and min(b[2:]) >= 80 and (k not in best or b[2] * b[3] > best[k][2] * best[k][3]): best[k] = b
    per = collections.defaultdict(list)
    for (i, food), b in best.items(): per[food].append((url[i], b))
    for food, v in per.items(): add(food, "lvis", v, "train")

http = requests.Session(); http.mount("https://", requests.adapters.HTTPAdapter(pool_maxsize=32))


def dhash(im):
    a = np.asarray(im.convert("L").resize((9, 8)), int); return np.packbits(a[:, 1:] > a[:, :-1])


def save(job):
    split, food, source, f = job
    key = f if isinstance(f, str) else str(f)
    p = f"{out}/{split}/{food}/{source}_{hashlib.md5(key.encode()).hexdigest()[:12]}.jpg"
    try:
        if not os.path.exists(p):
            if isinstance(f, str): im = Image.open(f).convert("RGB")
            else:
                im = Image.open(io.BytesIO(http.get(f[0], timeout=30).content)).convert("RGB"); x, y, w, h = f[1]
                m = .15 * max(w, h); im = im.crop((max(0, x - m), max(0, y - m), min(im.width, x + w + m), min(im.height, y + h + m)))
            k = 256 / min(im.size)
            if k < 1: im = im.resize((round(im.width * k), round(im.height * k)))
            os.makedirs(os.path.dirname(p), exist_ok=True); im.save(p, quality=90)
        return split, food, source, p, dhash(Image.open(p))
    except Exception as e: return None


with cf.ThreadPoolExecutor(24) as ex: done = [r for r in ex.map(save, jobs) if r]
print(len(done), "of", len(jobs), "photos")
# Drop training photos that are (almost) the same picture as a test photo of that food.
drop = 0
for food in {d[1] for d in done}:
    T = [d for d in done if d[1] == food and d[0] == "test"]; R = [d for d in done if d[1] == food and d[0] == "train"]
    if not T or not R: continue
    bits = lambda v: np.unpackbits(np.stack([d[4] for d in v]), axis=1).astype("int16")
    near = (bits(R)[:, None] != bits(T)[None]).sum(2).min(1)
    for d, n in zip(R, near):
        if n <= 4: os.remove(d[3]) if os.path.exists(d[3]) else None; drop += 1
print("near-duplicates of test photos removed from training:", drop)
for s in ("train", "test"):
    print(s, sum(len(os.listdir(d)) for d in glob.glob(f"{out}/{s}/*")), {os.path.basename(d): len(os.listdir(d)) for d in sorted(glob.glob(f"{out}/{s}/*"))})
