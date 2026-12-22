"""Sort phone photos from GroceryStoreDataset (MIT, Klasson et al. 2019) by food.

These are taken with a phone in real shops, so they are the closest public match
to what the scanner sees. The dataset's own test split is kept for testing.

git clone --depth 1 https://github.com/marcusklasson/GroceryStoreDataset.git
Usage: python add_grocery_photos.py <GroceryStoreDataset dir> <download dir>
"""
import glob, os, sys

src, out = sys.argv[1], sys.argv[2]
FOODS = {
    "Apple": "apple", "Avocado": "avocado", "Banana": "banana", "Kiwi": "kiwi", "Lemon": "lemon", "Lime": "lime",
    "Mango": "mango", "Cantaloupe": "cantaloupe", "Watermelon": "watermelon", "Orange": "orange", "Papaya": "papaya",
    "Peach": "peach", "Pear": "pear", "Pineapple": "pineapple", "Plum": "plum", "Pomegranate": "pomegranate",
    "Red-Grapefruit": "grapefruit", "Asparagus": "asparagus", "Aubergine": "eggplant", "Brown-Cap-Mushroom": "mushroom",
    "Mushroom": "mushroom", "Cabbage": "cabbage", "Carrots": "carrot", "Cucumber": "cucumber", "Garlic": "garlic",
    "Ginger": "ginger", "Onion": "onion", "Pepper": "bell_pepper", "Potato": "potato", "Sweet-Potato": "sweet_potato",
    "Red-Beet": "beetroot", "Tomato": "tomato", "Zucchini": "zucchini",
}
count = 0
for split in ("train", "val", "test"):
    for f in glob.glob(f"{src}/dataset/{split}/*/**/*.jpg", recursive=True):
        # The most specific known folder wins: Potato/Sweet-Potato is sweet_potato.
        parts = os.path.relpath(f, f"{src}/dataset/{split}").split(os.sep)[1:-1]
        food = next((FOODS[p] for p in reversed(parts) if p in FOODS), None)
        if food is None: continue
        folder = f"{out}/grocery/{'test' if split == 'test' else 'train'}/{food}"
        os.makedirs(folder, exist_ok=True)
        link = f"{folder}/{split}_{os.path.basename(f)}"
        if not os.path.exists(link): os.symlink(os.path.abspath(f), link)
        count += 1
print(count, "photos")
