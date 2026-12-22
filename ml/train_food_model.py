"""Train the fruit / vegetable classifier that ML Kit runs in the scanner.

MobileNetV2 (ImageNet weights) with its last blocks fine-tuned on Open Images
photos plus phone photos from shops (add_grocery_photos.py). Exported as a fully integer-quantised TFLite model with label metadata,
the format ML Kit's custom image labeler expects.

Usage: python train_food_model.py <download dir> <out dir> [min images per food]
Then:  python add_metadata.py <out dir>
"""
import glob, json, os, random, sys
import numpy as np, tensorflow as tf
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt

src, out = sys.argv[1], sys.argv[2]
MIN = int(sys.argv[3]) if len(sys.argv) > 3 else 25
CUT, S = "block_12_add", 224
random.seed(3); tf.keras.utils.set_random_seed(3)
os.makedirs(out, exist_ok=True)

files = {os.path.basename(d): sorted(glob.glob(d + "/*.jpg")) for d in sorted(glob.glob(src + "/img/*"))}
shop = lambda split, k: sorted(glob.glob(f"{src}/grocery/{split}/{k}/*.jpg"))
labels = [k for k, v in files.items() if len(v) + len(shop("train", k)) >= MIN]
train, test = [], []
for c, k in enumerate(labels):
    v = files[k]; random.shuffle(v); n = max(5, round(.15 * len(v)))
    test += [(f, c) for f in v[:n] + shop("test", k)]; train += [(f, c) for f in v[n:] + shop("train", k)]
random.shuffle(train)
print(len(labels), "foods", len(train), "train", len(test), "test", flush=True)

base = tf.keras.applications.MobileNetV2((S, S, 3), include_top=False, weights="imagenet")
bottom = tf.keras.Model(base.input, base.get_layer(CUT).output)


def load(items, augment):
    def one(p):
        im = tf.image.convert_image_dtype(tf.image.decode_jpeg(tf.io.read_file(p), 3), tf.float32)
        if augment:
            b, sz, _ = tf.image.sample_distorted_bounding_box(tf.shape(im), tf.zeros([1, 0, 4]),
                area_range=(.35, 1), aspect_ratio_range=(.8, 1.25), use_image_if_no_bounding_boxes=True)
            im = tf.slice(im, b, sz); im.set_shape([None, None, 3])
            im = tf.image.random_flip_left_right(tf.image.resize(im, (S, S)))
            im = tf.image.random_brightness(im, .2); im = tf.image.random_contrast(im, .7, 1.3)
            im = tf.image.random_saturation(tf.clip_by_value(im, 0, 1), .7, 1.3)
        else:
            m = tf.reduce_min(tf.shape(im)[:2]); im = tf.image.resize(tf.image.resize_with_crop_or_pad(im, m, m), (S, S))
        return tf.clip_by_value(im, 0, 1) * 2 - 1
    ds = tf.data.Dataset.from_tensor_slices([f for f, _ in items]).map(one, tf.data.AUTOTUNE).batch(64)
    return ds.prefetch(2)


feats = lambda items, aug: bottom.predict(load(items, aug), verbose=0).astype("float16")
ytr, yte = np.array([c for _, c in train]), np.array([c for _, c in test])
AUG = 5
xtr = np.concatenate([feats(train, a > 0) for a in range(AUG + 1)]); yall = np.tile(ytr, AUG + 1)
xte = feats(test, False); print("features", xtr.shape, flush=True)

inp = tf.keras.Input(xtr.shape[1:])
top_base = tf.keras.models.clone_model(tf.keras.Model(base.get_layer("block_13_expand").input, base.output))
for l in top_base.layers:
    if l.weights: l.set_weights(base.get_layer(l.name).get_weights())
    if isinstance(l, tf.keras.layers.BatchNormalization): l.trainable = False
h = tf.keras.layers.GlobalAveragePooling2D()(top_base(inp, training=False))
o = tf.keras.layers.Dense(len(labels), "softmax", kernel_regularizer=tf.keras.regularizers.l2(1e-4))(tf.keras.layers.Dropout(.4)(h))
top = tf.keras.Model(inp, o)
n = np.bincount(ytr, minlength=len(labels)); cw = dict(enumerate((n.mean() / n) ** .5))
eye = np.eye(len(labels), dtype="float32")
STEPS = 4 * len(train) // 64


def batches():
    """Random augmented batches with mixup, which keeps the small dataset from being memorised."""
    rng = np.random.default_rng(3)
    while True:
        a, b = rng.integers(len(xtr), size=(2, 64)); lam = rng.beta(.3, .3, 64).astype("float32")
        t = eye[yall[a]] * lam[:, None] + eye[yall[b]] * (1 - lam[:, None])
        m = lam[:, None, None, None]
        w = np.array([cw[c] for c in yall[a]], "float32") * lam + np.array([cw[c] for c in yall[b]], "float32") * (1 - lam)
        yield xtr[a].astype("float32") * m + xtr[b].astype("float32") * (1 - m), t * .95 + .05 / len(labels), w


gen = tf.data.Dataset.from_generator(batches, output_signature=(tf.TensorSpec((64, *xtr.shape[1:])),
      tf.TensorSpec((64, len(labels))), tf.TensorSpec((64,)))).prefetch(4)
val = (xte.astype("float32"), np.eye(len(labels), dtype="float32")[yte])
top_base.trainable = False
top.compile(tf.keras.optimizers.Adam(2e-3), "categorical_crossentropy", ["accuracy"])
h1 = top.fit(gen, validation_data=val, epochs=2, steps_per_epoch=STEPS, verbose=2)
top_base.trainable = True
for l in top_base.layers:
    if isinstance(l, tf.keras.layers.BatchNormalization): l.trainable = False
EP = 8
top.compile(tf.keras.optimizers.Adam(tf.keras.optimizers.schedules.CosineDecay(3e-4, EP * STEPS)), "categorical_crossentropy", ["accuracy"])
h2 = top.fit(gen, validation_data=val, epochs=EP, steps_per_epoch=STEPS, verbose=2)

full = tf.keras.Model(bottom.input, top(bottom.output))
cal = [b.numpy() for b in load(random.sample(train, 256), False)]
conv = tf.lite.TFLiteConverter.from_keras_model(full)
conv.optimizations = [tf.lite.Optimize.DEFAULT]
conv.representative_dataset = lambda: ([x[i:i + 1]] for x in cal for i in range(len(x)))
conv.target_spec.supported_ops = [tf.lite.OpsSet.TFLITE_BUILTINS_INT8]
conv.inference_input_type = conv.inference_output_type = tf.uint8
tfl = conv.convert(); open(out + "/food_raw.tflite", "wb").write(tfl)
open(out + "/food_labels.txt", "w").write("\n".join(labels))

it = tf.lite.Interpreter(model_content=tfl, num_threads=4); it.allocate_tensors()
i, od = it.get_input_details()[0], it.get_output_details()[0]
P = []
for b in load(test, False):
    for x in b.numpy():
        it.set_tensor(i["index"], np.round((x + 1) * 127.5).astype("uint8")[None]); it.invoke()
        P.append(it.get_tensor(od["index"])[0] / 255)
P = np.array(P); pred = P.argmax(1)
top3 = np.mean([y in np.argsort(-p)[:3] for y, p in zip(yte, P)])
none = labels.index("none"); food = yte != none; phone = np.array(["/grocery/" in f for f, _ in test])
acc = lambda m: round(float((pred == yte)[m].mean()), 4)


def at(t):
    """What the user sees when the app only answers above confidence t."""
    shown = (P.max(1) >= t) & (pred != none)
    return {"food_answered": round(float(shown[food].mean()), 3), "correct_when_answered": acc(shown & food),
            "phone_photos_answered": round(float(shown[phone].mean()), 3), "phone_photos_correct": acc(shown & phone),
            "false_alarm_on_non_food": round(float(shown[~food].mean()), 3)}


res = {"evaluated": "quantised .tflite on held-out photos", "labels": len(labels), "train_images": len(train), "test_images": len(test),
       "top1": acc(food), "top3": round(float(top3), 4), "top1_phone_photos": acc(phone), "top1_open_images": acc(food & ~phone),
       "non_food_recognised": acc(~food), "confidence_threshold": {str(t): at(t) for t in (.3, .4, .5, .6, .7, .8)},
       "per_food_recall": {l: round(float((pred[yte == c] == c).mean()), 3) for c, l in enumerate(labels)}}
json.dump(res, open(out + "/food_metrics.json", "w"), indent=1); print(json.dumps(res, indent=1))
plt.figure(figsize=(6, 3.6)); plt.plot(h1.history["accuracy"] + h2.history["accuracy"], label="train")
plt.plot(h1.history["val_accuracy"] + h2.history["val_accuracy"], label="held-out"); plt.xlabel("Epoch"); plt.ylabel("Accuracy"); plt.legend()
plt.title("Fruit / vegetable model"); plt.tight_layout(); plt.savefig(out + "/food_results.png", dpi=130)
