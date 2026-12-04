from pathlib import Path
from PIL import Image, ImageDraw


def remove_solid_background(input_path, output_path, tolerance=20):
    """
    Removes a connected background starting from the top-left corner and saves
    the result as a transparent PNG.

    Args:
        input_path (Path | str): Path to the source image.
        output_path (Path | str): Path to save the resulting .png with transparency.
        tolerance (int): Color matching threshold for flood fill (0 = exact match).
    """
    # 1. Open source image in RGBA mode
    img = Image.open(input_path).convert("RGBA")

    # 2. Flood-fill a working copy with a sentinel color so we can detect
    #    which connected pixels belong to the background.
    filled = img.copy()
    sentinel = (255, 0, 255, 255)
    ImageDraw.floodfill(
        filled,
        xy=(0, 0),
        value=sentinel,
        thresh=tolerance,
    )

    # 3. Make every pixel marked with the sentinel color transparent in `img`
    src_pixels = img.load()
    filled_pixels = filled.load()
    width, height = img.size

    for y in range(height):
        for x in range(width):
            if filled_pixels[x, y] == sentinel:
                r, g, b, _ = src_pixels[x, y]
                src_pixels[x, y] = (r, g, b, 0)

    # 4. Save as PNG to preserve transparency
    img.save(output_path, format="PNG")
    print(f"Saved: {output_path}")


def process_directory(directory, tolerance=20, include_jpg=False):
    """
    Finds matching JPEG files in `directory` (non-recursively) and writes
    transparent PNGs alongside them.
    """
    folder = Path(directory)
    patterns = ["*.jpeg", "*.JPEG"]
    if include_jpg:
        patterns.extend(["*.jpg", "*.JPG"])

    files = []
    for pattern in patterns:
        files.extend(folder.glob(pattern))

    unique_files = sorted({f.resolve() for f in files})

    if not unique_files:
        print(f"No matching files found in {folder.resolve()}")
        return

    for input_file in unique_files:
        output_file = input_file.with_suffix(".png")
        remove_solid_background(input_file, output_file, tolerance=tolerance)


if __name__ == "__main__":
    script_dir = Path(__file__).resolve().parent
    process_directory(script_dir, tolerance=20, include_jpg=False)