"""Add foods to assets/data/foods.json with values per 100 g from USDA SR28.

Usage: python ml/build_foods.py <folder with ABBREV.txt>   (then run the README command for the admin copy)
Every row in foods.json keeps its USDA number, so any value can be checked.
"""
import json, os, sys

HERE = os.path.dirname(os.path.abspath(__file__)); PATH = HERE + "/../assets/data/foods.json"
F, V = "fruit", "vegetable"
NEW = [  # id, name, category, USDA number, tip
    ("olive", "Olive (Zaitoon)", F, "09193", "Good fats but salty: rinse them. Values are for black olives; green ones have more fat."),
    ("green_olive", "Green olive (Hara zaitoon)", F, "09195", "Pickled in salt, so keep to a few if you have high blood pressure."),
    ("medjool_dates", "Medjool dates (Khajoor)", F, "09421", "Very high in natural sugar: one or two are enough."),
    ("tangerine", "Tangerine (Kinnow)", F, "09218", "Eat the segments whole instead of juicing to keep the fibre."),
    ("clementine", "Clementine", F, "09433", "An easy, low-calorie snack rich in vitamin C."),
    ("honeydew", "Honeydew melon (Garma)", F, "09184", "Mostly water, so it is refreshing and light."),
    ("casaba_melon", "Casaba melon (Sarda)", F, "09183", "One of the lowest-calorie sweet fruits."),
    ("jamun", "Jamun (Java plum)", F, "09145", "Low in sugar for a sweet fruit. Eat it whole."),
    ("mulberry", "Mulberry (Shahtoot)", F, "09190", "Wash gently just before eating: they spoil fast."),
    ("loquat", "Loquat (Lokaat)", F, "09174", "Remove the seeds: they must not be eaten."),
    ("sugar_apple", "Custard apple (Shareefa)", F, "09321", "Sweet and filling. Do not eat the seeds."),
    ("cherimoya", "Cherimoya", F, "09062", "Eat only the soft white flesh, never the seeds."),
    ("jujube", "Jujube (Ber)", F, "09146", "Fresh ones have far less sugar than dried ones."),
    ("tamarind", "Tamarind (Imli)", F, "09322", "High in sugar for its size: use it as a flavouring."),
    ("sapodilla", "Sapodilla (Cheeku)", F, "09313", "High in fibre but quite sweet: one fruit is a portion."),
    ("star_fruit", "Star fruit (Kamrakh)", F, "09060", "Not safe for people with kidney disease."),
    ("gooseberry", "Gooseberry", F, "09107", "Tart and low in sugar. Not the same fruit as amla."),
    ("cape_gooseberry", "Cape gooseberry (Rasbhari)", F, "09138", "Eat only when fully ripe and golden."),
    ("nectarine", "Nectarine", F, "09191", "Eat it with the skin for more fibre."),
    ("quince", "Quince (Bahi)", F, "09296", "Usually cooked: use little sugar."),
    ("prickly_pear", "Prickly pear (Nagphani)", F, "09287", "High in fibre. Peel carefully to remove the spines."),
    ("passion_fruit", "Passion fruit", F, "09231", "The seeds are edible and give it a lot of fibre."),
    ("cranberry", "Cranberry", F, "09078", "Fresh ones are low in sugar; dried ones usually have sugar added."),
    ("blackcurrant", "Blackcurrant", F, "09083", "Very rich in vitamin C."),
    ("redcurrant", "Redcurrant", F, "09084", "Tart and high in fibre."),
    ("elderberry", "Elderberry", F, "09088", "Always cook them: raw ones can upset the stomach."),
    ("acerola", "Acerola cherry", F, "09001", "One of the richest sources of vitamin C."),
    ("pomelo", "Pomelo (Chakotra)", F, "09295", "It can affect some medicines. Ask your doctor if you take any."),
    ("kumquat", "Kumquat", F, "09149", "Eaten whole with the peel, so it is high in fibre."),
    ("longan", "Longan", F, "09172", "Similar to lychee: a small bowl is a portion."),
    ("durian", "Durian", F, "09422", "Rich and high in calories: a small piece is enough."),
    ("breadfruit", "Breadfruit", F, "09059", "Starchy like potato: count it as your carbs."),
    ("soursop", "Soursop", F, "09315", "Eat the flesh only, not the seeds."),
    ("feijoa", "Feijoa", F, "09334", "Scoop it out of the skin like a kiwi."),
    ("rose_apple", "Rose apple", F, "09312", "Crisp, watery and very low in calories."),
    ("mamey_sapote", "Mamey sapote", F, "09314", "Rich and sweet: share one."),
    ("plantain", "Plantain (Kacha kela)", F, "09277", "Boil or bake it instead of frying."),
    ("crabapple", "Crab apple", F, "09077", "Very sour raw. Do not eat the seeds."),
    ("rhubarb", "Rhubarb", V, "09307", "Eat only the stalks: the leaves are poisonous."),
    ("mint", "Mint (Pudina)", V, "02065", "Great in raita and chutney with no added salt."),
    ("parsley", "Parsley", V, "11297", "A handful adds vitamins and almost no calories."),
    ("basil", "Basil (Niazbo)", V, "02044", "Adds flavour, so you can use less salt."),
    ("dill", "Dill (Soya)", V, "02045", "Good with fish, yoghurt and potatoes."),
    ("mustard_greens", "Mustard greens (Sarson)", V, "11270", "Make saag with less butter or ghee."),
    ("amaranth_leaves", "Amaranth leaves (Chaulai)", V, "11003", "A good plant source of iron and calcium."),
    ("purslane", "Purslane (Kulfa)", V, "11427", "Low in calories. High in oxalate, so limit it with kidney stones."),
    ("beet_greens", "Beet greens (Chukandar ke pattay)", V, "11086", "Do not throw them away: cook them like spinach."),
    ("turnip_greens", "Turnip greens (Shalgam ke pattay)", V, "11568", "Rich in calcium. Cook them like saag."),
    ("taro", "Taro root (Arvi)", V, "11518", "Always cook it well: raw taro irritates the mouth."),
    ("taro_leaves", "Taro leaves (Arvi ke pattay)", V, "11520", "Must be fully cooked before eating."),
    ("ridge_gourd", "Luffa gourd (Turai)", V, "11220", "Very light. Cook it with little oil."),
    ("ash_gourd", "Ash gourd (Petha)", V, "11593", "Very low in calories as a vegetable, but not as petha sweets."),
    ("drumstick", "Drumstick pods (Sohanjna)", V, "11620", "Suck out the soft inside and leave the woody skin."),
    ("moringa_leaves", "Moringa leaves (Sohanjna ke pattay)", V, "11222", "High in protein for a leafy vegetable."),
    ("lotus_root", "Lotus root (Bhee / Kamal kakri)", V, "11254", "High in fibre. Wash the holes well and cook it."),
    ("yam", "Yam", V, "11601", "Cook it well. It is starchy, so count it as carbs."),
    ("cassava", "Cassava", V, "11134", "Never eat it raw: peel it and cook it fully."),
    ("daikon", "Oriental radish (Safaid mooli)", V, "11430", "Crunchy and very low in calories."),
    ("spring_onion", "Spring onion (Hara pyaaz)", V, "11291", "Use both the white and green parts."),
    ("leek", "Leek", V, "11246", "Wash well between the layers to remove sand."),
    ("shallot", "Shallot", V, "11677", "Stronger than onion, so you need less."),
    ("chives", "Chives", V, "11156", "Add at the end of cooking for flavour without salt."),
    ("red_cabbage", "Red cabbage (Lal band gobi)", V, "11112", "Has more vitamin C than green cabbage."),
    ("chinese_cabbage", "Chinese cabbage (Napa)", V, "11119", "Very light: good in soups and stir-fries."),
    ("bok_choy", "Bok choy", V, "11116", "Low in calories and a good source of calcium."),
    ("brussels_sprouts", "Brussels sprouts", V, "11098", "Roast them lightly: overcooking makes them bitter."),
    ("kale", "Kale", V, "11233", "Very rich in vitamin K. Ask your doctor if you take blood thinners."),
    ("collard_greens", "Collard greens (Karam saag)", V, "11161", "High in fibre and calcium for very few calories."),
    ("swiss_chard", "Swiss chard", V, "11147", "Cook the stems a little longer than the leaves."),
    ("arugula", "Arugula (Rocket)", V, "11959", "Peppery leaves that make salads tasty without much dressing."),
    ("watercress", "Watercress", V, "11591", "Wash very well before eating it raw."),
    ("endive", "Endive", V, "11213", "Crisp and almost calorie-free in salads."),
    ("radicchio", "Radicchio", V, "11952", "Its bitter taste goes well with fruit in salads."),
    ("fennel", "Fennel bulb (Saunf ki ganth)", V, "11957", "Eat it raw in salad or roasted."),
    ("parsnip", "Parsnip", V, "11298", "Sweeter and higher in carbs than carrot."),
    ("rutabaga", "Rutabaga", V, "11435", "A lower-carb swap for potato."),
    ("kohlrabi", "Kohlrabi (Ganth gobi)", V, "11241", "Peel it and eat it raw or cooked."),
    ("celeriac", "Celery root (Celeriac)", V, "11141", "Mash it instead of potato to cut carbs."),
    ("jicama", "Jicama", V, "11603", "Eat only the peeled root, never the seeds or leaves."),
    ("butternut_squash", "Butternut squash", V, "11485", "Rich in vitamin A. Roast it with little oil."),
    ("acorn_squash", "Acorn squash", V, "11482", "A filling, starchy vegetable: count it as carbs."),
    ("yellow_squash", "Yellow squash", V, "11467", "Very light. Cook it quickly so it stays firm."),
    ("chayote", "Chayote", V, "11149", "Mild and very low in calories."),
    ("tomatillo", "Tomatillo", V, "11954", "Remove the papery skin and wash off the sticky layer."),
    ("snow_peas", "Snow peas", V, "11300", "Eaten with the pod, so they have more fibre."),
    ("broad_beans", "Broad beans (Baqla)", V, "11088", "People with G6PD deficiency (favism) must avoid them."),
    ("cowpeas", "Fresh cowpeas (Lobia)", V, "11191", "Cook them well. A good source of fibre."),
    ("hyacinth_beans", "Hyacinth beans (Sem phali)", V, "11224", "Always cook them fully before eating."),
    ("soybeans", "Green soybeans (Edamame)", V, "11450", "High in protein. Cook them before eating."),
    ("mung_sprouts", "Mung bean sprouts", V, "11043", "Rinse well and cook lightly to be safe."),
    ("bamboo_shoots", "Bamboo shoots", V, "11026", "Must be boiled before eating."),
    ("water_chestnut", "Water chestnut", V, "11588", "Crunchy and starchy. Peel and wash it well."),
]
OTHER = [  # not in SR28 as raw fruit; carbs include fibre, as in SR28
    {"id": "dragon_fruit", "name": "Dragon fruit", "category": F, "calories": 68.0, "carbs": 16.2, "protein": 0.68, "fat": 0.21, "fiber": 1.8,
     "tip": "Mild and juicy. Eat the seeds too: they add fibre.", "source": "USDA FoodData Central 2709234"},
    {"id": "rambutan", "name": "Rambutan", "category": F, "calories": 75.0, "carbs": 18.5, "protein": 1.0, "fat": 0.4, "fiber": 2.8,
     "tip": "Peel it and eat the white flesh, not the seed.", "source": "Australian Food Composition Database F007612"},
]
data = json.load(open(PATH, encoding="utf8")); have = {d["id"] for d in data}
data += [d for d in OTHER if d["id"] not in have]
for d in data:
    if d["id"] == "zucchini": d["name"] = "Zucchini"  # turai is a different vegetable (ridge_gourd)
usda = {}
for line in open(sys.argv[1] + "/ABBREV.txt", encoding="latin1"):
    f = [x.strip("~ \r\n") for x in line.split("^")]; usda[f[0]] = f
for i, name, cat, no, tip in NEW:
    if i in have: continue
    f = usda.get(no)
    if f is None: print("skipped, no USDA row:", i); continue
    if not f[8]: tip += " Fibre was not measured, so 0 g is not a real value."
    num = lambda k: float(f[k] or 0)
    data.append({"id": i, "name": name, "category": cat, "calories": num(3), "carbs": num(7), "protein": num(4), "fat": num(5), "fiber": num(8), "tip": tip, "usda": no})
    print(f"{f[1][:48]:50}{name}")
data.sort(key=lambda d: d["id"])
open(PATH, "w", encoding="utf8").write("[\n" + ",\n".join(json.dumps(d, ensure_ascii=False) for d in data) + "\n]\n")
print(len(data), "foods")
