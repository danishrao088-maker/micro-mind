"""Download human-verified Open Images photos for each fruit / vegetable.

Usage: python download_food_images.py <out dir> [max images per food]
Images (CC BY 2.0) come from the public Open Images S3 bucket; labels from the
Open Images human-verified image-level annotations. Needs: pillow, requests.
"""
import collections, concurrent.futures as cf, csv, io, json, os, random, subprocess, sys, urllib.request
from PIL import Image
import requests

HERE = os.path.dirname(os.path.abspath(__file__))
CLASSES = json.load(open(os.path.join(HERE, "food_classes.json")))  # food id -> Open Images names
out, cap = sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else 350
os.makedirs(out, exist_ok=True)
GCS = "https://storage.googleapis.com/openimages/"

names = collections.defaultdict(list)
for mid, name in csv.reader(io.TextIOWrapper(urllib.request.urlopen(GCS + "v6/oidv6-class-descriptions.csv"), "utf8")):
    names[name.lower()].append(mid)
mid2food = {m: f for f, ns in CLASSES.items() for n in ns for m in names[n.lower()]}

labels = os.path.join(out, "labels.csv")
if not os.path.exists(labels):  # filter the 1.5 GB label file while it streams
    pat = os.path.join(out, "pat"); open(pat, "w").write("\n".join(f",{m},1" for m in mid2food))
    subprocess.run(f"curl -sf {GCS}v5/train-annotations-human-imagelabels.csv | LC_ALL=C grep -F -f {pat} > {labels}", shell=True, check=True)

foods = collections.defaultdict(set)
for row in csv.reader(open(labels)):
    if len(row) == 4 and row[2] in mid2food: foods[row[0]].add(mid2food[row[2]])
per = collections.defaultdict(list)
for img, fs in foods.items():
    if len(fs) == 1: per[next(iter(fs))].append(img)  # skip pictures showing several foods
random.seed(1); jobs = []
for f, ids in per.items():
    ids.sort(); random.shuffle(ids); os.makedirs(os.path.join(out, "img", f), exist_ok=True)
    jobs += [(f, i) for i in ids[:cap]]
s = requests.Session(); s.mount("https://", requests.adapters.HTTPAdapter(pool_maxsize=48))

def get(job):
    f, i = job; p = os.path.join(out, "img", f, i + ".jpg")
    if os.path.exists(p): return 1
    try:
        r = s.get(f"https://open-images-dataset.s3.amazonaws.com/train/{i}.jpg", timeout=30)
        if r.status_code != 200: return 0
        im = Image.open(io.BytesIO(r.content)); im.draft("RGB", (512, 512)); im = im.convert("RGB")
        k = 256 / min(im.size); im.resize((round(im.width * k), round(im.height * k))).save(p, quality=90); return 1
    except Exception: return 0

with cf.ThreadPoolExecutor(32) as ex: ok = sum(ex.map(get, jobs))
print(f"{ok} of {len(jobs)} images available")
