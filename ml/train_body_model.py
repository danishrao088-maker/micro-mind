"""Train the NutriScan AI body-type classifier (Underweight / Normal / Overweight).

Data: ANSUR II (2012 US Army Anthropometric Survey, public release) - 6,068
adults whose stature, weight and body breadths were physically measured.

The app never feeds a raw photo to this model. It extracts a front-view
silhouette on the phone (ML Kit) and measures four scale-free ratios, the same
ones computed here from the tape-measured breadths:

    waist / height, hip / height, shoulder / height, waist / shoulder

Usage: python train_body_model.py <dir with the two ANSUR II CSV files> <out dir>
Requires: tensorflow, pandas, scikit-learn, matplotlib
"""
import glob, json, os, sys
import numpy as np, pandas as pd, tensorflow as tf
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
from sklearn.metrics import classification_report, confusion_matrix, balanced_accuracy_score
from sklearn.model_selection import StratifiedKFold

LABELS = ["Underweight", "Normal", "Overweight"]
src, out = sys.argv[1], sys.argv[2]
os.makedirs(out, exist_ok=True)
rng = np.random.default_rng(7); tf.random.set_seed(7)

frames = []
for f in glob.glob(os.path.join(src, "*.csv")):
    d = pd.read_csv(f, encoding="latin1"); d.columns = d.columns.str.lower(); frames.append(d)
df = pd.concat(frames)
bmi = (df.weightkg / 10 / (df.stature / 1000) ** 2).to_numpy()
y = np.digitize(bmi, [18.5, 25.0])
raw = df[["waistbreadth", "hipbreadth", "bideltoidbreadth", "stature"]].to_numpy(float)


def ratios(m):
    w, h, s, t = m.T
    return np.stack([w / t, h / t, s / t, w / s], 1).astype("float32")


def photo_noise(m):
    """Clothing makes a silhouette wider; the mask edge adds a few % of jitter."""
    n = len(m)
    m = m * np.array([1, 1, 1, 1]) * rng.normal(1, .02, m.shape)
    m[:, :3] *= rng.uniform(1.0, 1.06, (n, 1))
    return m


def build(x):
    norm = tf.keras.layers.Normalization(); norm.adapt(x)
    m = tf.keras.Sequential([tf.keras.Input((4,)), norm,
        tf.keras.layers.Dense(24, "relu"), tf.keras.layers.Dense(12, "relu"),
        tf.keras.layers.Dense(3, "softmax")])
    m.compile(tf.keras.optimizers.Adam(3e-3), "sparse_categorical_crossentropy", ["accuracy"])
    return m


def fit(idx):
    # Balance classes by resampling; each copy gets different photo noise.
    per = 6000
    pick = np.concatenate([rng.choice(idx[y[idx] == c], per) for c in range(3)])
    x = ratios(photo_noise(raw[pick])); model = build(x)
    h = model.fit(x, y[pick], epochs=12, batch_size=256, verbose=0)
    return model, h


pred = np.zeros_like(y)
for tr, te in StratifiedKFold(5, shuffle=True, random_state=7).split(raw, y):
    m, _ = fit(tr)
    pred[te] = m.predict(ratios(photo_noise(raw[te])), verbose=0).argmax(1)
report = classification_report(y, pred, target_names=LABELS, output_dict=True, digits=3)
cm = confusion_matrix(y, pred)
print(classification_report(y, pred, target_names=LABELS, digits=3)); print(cm)
print("balanced accuracy", balanced_accuracy_score(y, pred))

model, hist = fit(np.arange(len(y)))
tfl = tf.lite.TFLiteConverter.from_keras_model(model).convert()
open(os.path.join(out, "body_type.tflite"), "wb").write(tfl)

it = tf.lite.Interpreter(model_content=tfl); it.allocate_tensors()
i, o = it.get_input_details()[0], it.get_output_details()[0]
def lite(v):
    it.set_tensor(i["index"], np.array([v], "float32")); it.invoke(); return it.get_tensor(o["index"])[0]
for c in range(3):  # sanity check: TFLite equals Keras on real rows
    v = ratios(raw[y == c])[:1]
    assert np.allclose(lite(v[0]), model.predict(v, verbose=0)[0], atol=1e-4)
    print(LABELS[c], np.round(v[0], 4).tolist(), np.round(lite(v[0]), 3).tolist())

json.dump({"evaluation": "5-fold cross-validation with simulated photo noise",
           "samples": {l: int((y == c).sum()) for c, l in enumerate(LABELS)},
           "accuracy": report["accuracy"], "balanced_accuracy": balanced_accuracy_score(y, pred),
           "per_class": {l: report[l] for l in LABELS}, "confusion_matrix": cm.tolist()},
          open(os.path.join(out, "body_type_metrics.json"), "w"), indent=1)
fig, ax = plt.subplots(1, 2, figsize=(9, 3.6))
ax[0].plot(hist.history["accuracy"]); ax[0].set(title="Training accuracy (final model)", xlabel="Epoch")
ax[1].imshow(cm / cm.sum(1, keepdims=True), cmap="Blues", vmin=0, vmax=1)
for r in range(3):
    for c in range(3): ax[1].text(c, r, cm[r, c], ha="center", va="center")
ax[1].set(title="Confusion matrix (5-fold CV)", xticks=range(3), yticks=range(3),
          xticklabels=LABELS, yticklabels=LABELS, xlabel="Predicted", ylabel="Actual")
plt.tight_layout(); plt.savefig(os.path.join(out, "body_type_results.png"), dpi=130)
