
import json
from pathlib import Path
from collections import Counter

dataset = Path("dataset")

annotation_files = list(dataset.rglob("_annotations.coco.json"))

if not annotation_files:
    print("Walay COCO annotation JSON nga nakit-an.")
    raise SystemExit

for json_file in annotation_files:
    print("\n" + "=" * 60)
    print("DATASET:", json_file.parent.name)

    with open(json_file, "r", encoding="utf-8") as f:
        data = json.load(f)

    categories = {
        item["id"]: item["name"]
        for item in data.get("categories", [])
    }

    images = {
        item["id"]: item["file_name"]
        for item in data.get("images", [])
    }

    counts = Counter()
    milkfish_images = []

    for annotation in data.get("annotations", []):
        category = categories.get(annotation["category_id"], "Unknown")
        counts[category] += 1

        if category.lower() == "milkfish":
            filename = images.get(annotation["image_id"], "Unknown")
            milkfish_images.append(filename)

    print("\nCATEGORY COUNTS:")
    for name, count in counts.items():
        print(f"{name}: {count}")

    print("\nMILKFISH SAMPLE IMAGES:")
    for filename in milkfish_images[:15]:
        print(filename)

    print("\nTotal Milkfish annotations:", counts.get("Milkfish", 0))
    print("Total Milkfish sample images:", len(set(milkfish_images)))
