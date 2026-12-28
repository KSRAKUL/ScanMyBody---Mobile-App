"""
Measures the shipped model and the MRI validator on a labelled image folder.

    python -m backend.training.evaluate "path/to/Testing" --exclude "path/to/Training"

The folder needs one sub-folder per class. --exclude skips images that also
appear (byte for byte) in another folder, such as the training split.
"""

import argparse
import hashlib
from pathlib import Path

import numpy as np

from backend.services.inference import classifier
from backend.services.preprocessing import decode_image
from backend.services.validator import validate_mri


def digest(path: Path) -> str:
    return hashlib.md5(path.read_bytes()).hexdigest()


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("folder", type=Path)
    parser.add_argument("--exclude", type=Path)
    args = parser.parse_args()

    classifier.load()
    names = classifier.classes
    seen = {digest(p) for p in args.exclude.glob("*/*")} if args.exclude else set()
    matrix = np.zeros((len(names), len(names)), dtype=int)
    skipped = rejected = 0

    for actual, name in enumerate(names):
        for path in sorted((args.folder / name).iterdir()):
            if digest(path) in seen:
                skipped += 1
                continue
            image = decode_image(path.read_bytes())
            if image is None:
                continue
            rejected += validate_mri(image) is not None
            matrix[actual, classifier.predict(image).index] += 1

    total = matrix.sum()
    print(f"Images: {total} (skipped {skipped} duplicates)")
    print(f"Accuracy: {matrix.trace() / total:.2%}")
    print(f"Scans rejected by validator: {rejected} ({rejected / total:.2%})")
    print("\nConfusion matrix (rows: actual, columns: predicted)")
    print(" " * 12 + "".join(f"{n:>12}" for n in names))
    for name, row in zip(names, matrix):
        print(f"{name:12}" + "".join(f"{v:12}" for v in row))
    print("\nClass         Precision   Recall")
    for i, name in enumerate(names):
        precision = matrix[i, i] / max(matrix[:, i].sum(), 1)
        recall = matrix[i, i] / max(matrix[i].sum(), 1)
        print(f"{name:12}{precision:11.2%}{recall:9.2%}")


if __name__ == "__main__":
    main()
