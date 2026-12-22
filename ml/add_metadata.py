"""Embed the label list in food_raw.tflite -> fruit_veg.tflite (for ML Kit).

Needs `tflite-support`; kept apart from training to avoid a library clash.
"""
import sys, types
# The unused task API crashes when tensorflow is installed next to it.
sys.modules["tflite_support.task"] = types.ModuleType("tflite_support.task")
from tflite_support.metadata_writers import image_classifier, writer_utils
from tflite_support import metadata
o = sys.argv[1]
w = image_classifier.MetadataWriter.create_for_inference(writer_utils.load_file(o + "/food_raw.tflite"), [127.5], [127.5], [o + "/food_labels.txt"])
writer_utils.save_file(w.populate(), o + "/fruit_veg.tflite")
print(metadata.MetadataDisplayer.with_model_file(o + "/fruit_veg.tflite").get_metadata_json()[:900])
