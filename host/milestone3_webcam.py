#!/usr/bin/env python3
"""Milestone 3 webcam demo: one 64x64 snapshot -> FPGA in grayscale and
black-and-white (two thresholds), checked against NumPy. See README.

  python host/milestone3_webcam.py --port COM9 [--thresholds 64 192]
  python host/milestone3_webcam.py --simulate        (no board)
"""

import argparse
import sys
import time
from pathlib import Path

import numpy as np

SIZE = 64
HEADER = bytes([0xAA, 0x55])
REPLY_TIMEOUT_S = 1.0


# Image capture and resizing
def capture_snapshot(camera_index: int):
    """Grab one BGR frame from the webcam (after a short warm-up)."""
    import cv2
    cap = cv2.VideoCapture(camera_index)
    if not cap.isOpened():
        raise RuntimeError(
            f"could not open camera {camera_index}. On macOS allow camera "
            "access for your terminal in System Settings > Privacy & Security "
            "> Camera, or try --camera 1.")
    try:
        # skip dark frames while auto-exposure settles
        frame = None
        for _ in range(15):
            ok, frame = cap.read()
            if not ok:
                frame = None
            time.sleep(0.03)
        if frame is None:
            raise RuntimeError("camera opened but returned no image")
        return frame
    finally:
        cap.release()


def load_image(path: str):
    import cv2
    frame = cv2.imread(path, cv2.IMREAD_COLOR)
    if frame is None:
        raise RuntimeError(f"could not read image file {path}")
    return frame


def to_rgb64(frame_bgr) -> np.ndarray:
    """Center-crop to a square, resize to 64x64, return RGB uint8 (64,64,3)."""
    import cv2
    h, w = frame_bgr.shape[:2]
    side = min(h, w)
    y0 = (h - side) // 2
    x0 = (w - side) // 2
    square = frame_bgr[y0:y0 + side, x0:x0 + side]
    small = cv2.resize(square, (SIZE, SIZE), interpolation=cv2.INTER_AREA)
    return cv2.cvtColor(small, cv2.COLOR_BGR2RGB).astype(np.uint8)


# Reference model (matches rtl/gray.v, rtl/bw.v)
def gray_ref(rgb: np.ndarray) -> np.ndarray:
    r = rgb[..., 0].astype(np.uint32)
    g = rgb[..., 1].astype(np.uint32)
    b = rgb[..., 2].astype(np.uint32)
    return ((77 * r + 150 * g + 29 * b) >> 8).astype(np.uint8)


def bw_ref(gray: np.ndarray, threshold: int) -> np.ndarray:
    return np.where(gray >= threshold, 255, 0).astype(np.uint8)


def expected_output(rgb: np.ndarray, mode: int, threshold: int) -> np.ndarray:
    gray = gray_ref(rgb)
    return bw_ref(gray, threshold) if mode else gray


# FPGA communication
def send_frame(ser, rgb: np.ndarray) -> np.ndarray:
    """Send one 64x64 RGB frame; return the 64x64 processed bytes."""
    pixels = rgb.reshape(-1, 3)
    out = np.zeros(len(pixels), dtype=np.uint8)

    ser.reset_input_buffer()
    ser.write(HEADER)
    start = time.time()
    for i, (r, g, b) in enumerate(pixels):
        ser.write(bytes((int(r), int(g), int(b))))
        reply = ser.read(1)
        if len(reply) != 1:
            raise TimeoutError(
                f"no reply for pixel {i} within {REPLY_TIMEOUT_S:.0f} s. Check "
                "the board is programmed with 'top', the port is right, then "
                "wait >0.5 s (FPGA timeout) and try again.")
        out[i] = reply[0]
        if (i + 1) % 512 == 0:
            print(f"    {i + 1:4d}/{len(pixels)} pixels  "
                  f"({time.time() - start:5.1f} s)", flush=True)
    print(f"    frame done in {time.time() - start:.1f} s")
    return out.reshape(SIZE, SIZE)


def simulate_frame(rgb: np.ndarray, mode: int, threshold: int) -> np.ndarray:
    """Software model of the FPGA."""
    return expected_output(rgb, mode, threshold)


# Checking and display
def check(result: np.ndarray, expected: np.ndarray, mode: int) -> dict:
    mismatches = int(np.count_nonzero(result != expected))
    non_binary = int(np.count_nonzero((result != 0) & (result != 255))) if mode else 0
    return {"mismatches": mismatches, "non_binary": non_binary,
            "ok": mismatches == 0 and non_binary == 0}


def switch_instructions(mode: int, threshold: int) -> str:
    if mode == 0:
        return "SW15 = 0 (down)  -> grayscale mode (SW7:SW0 ignored)"
    bits = format(threshold, "08b")
    return (f"SW15 = 1 (up), SW7..SW0 = {bits}  "
            f"(threshold {threshold} = 0x{threshold:02X}; 1 = up, SW7 is leftmost)")


def save_png(path: Path, img: np.ndarray, scale: int = 8):
    """Save enlarged (nearest-neighbour) PNG."""
    import cv2
    big = np.kron(img, np.ones((scale, scale, 1) if img.ndim == 3 else (scale, scale),
                               dtype=np.uint8))
    if big.ndim == 3:
        big = cv2.cvtColor(big, cv2.COLOR_RGB2BGR)
    cv2.imwrite(str(path), big)


def show_results(rgb, panels, out_dir: Path, show: bool):
    import matplotlib
    if not show:
        matplotlib.use("Agg")
    import matplotlib.pyplot as plt

    n = 1 + len(panels)
    fig, axes = plt.subplots(1, n, figsize=(3.2 * n, 3.6))
    axes[0].imshow(rgb, interpolation="nearest")
    axes[0].set_title("Original 64x64")
    for ax, (title, img, res) in zip(axes[1:], panels):
        ax.imshow(img, cmap="gray", vmin=0, vmax=255, interpolation="nearest")
        status = "match" if res["ok"] else f"{res['mismatches']} mismatches"
        ax.set_title(f"{title}\n{status}")
    for ax in axes:
        ax.axis("off")
    fig.suptitle("ECE351 Milestone 3 - FPGA processing of one webcam snapshot")
    fig.tight_layout(rect=(0, 0, 1, 0.9))
    path = out_dir / "milestone3_comparison.png"
    fig.savefig(path, dpi=150)
    print(f"Saved {path}")
    if show:
        plt.show()


# Main
def main() -> int:
    p = argparse.ArgumentParser(description="ECE351 Milestone 3 webcam demo")
    p.add_argument("--port", help="serial port, e.g. COM9 or /dev/cu.usbserial-XXXX")
    p.add_argument("--baud", type=int, default=115200)
    p.add_argument("--camera", type=int, default=0, help="webcam index (default 0)")
    p.add_argument("--image", help="use this image file instead of the webcam")
    p.add_argument("--thresholds", type=int, nargs="+", default=[64, 192],
                   help="black-and-white thresholds to run (default: 64 192)")
    p.add_argument("--out", default="results", help="output folder (default results/)")
    p.add_argument("--simulate", action="store_true",
                   help="no FPGA: use the software model instead of the board")
    p.add_argument("--yes", action="store_true",
                   help="do not wait for Enter before each run")
    p.add_argument("--no-show", action="store_true", help="save figures only")
    args = p.parse_args()

    if not args.simulate and not args.port:
        p.error("--port is required unless --simulate is used")
    for t in args.thresholds:
        if not 0 <= t <= 255:
            p.error(f"threshold {t} is outside 0..255")

    out_dir = Path(args.out)
    out_dir.mkdir(parents=True, exist_ok=True)

    # One snapshot reused for every run
    if args.image:
        print(f"Loading {args.image}")
        frame = load_image(args.image)
    else:
        print(f"Capturing one snapshot from camera {args.camera} ...")
        frame = capture_snapshot(args.camera)
    rgb = to_rgb64(frame)
    np.save(out_dir / "snapshot_rgb64.npy", rgb)
    save_png(out_dir / "snapshot_original.png", rgb)
    print(f"Snapshot resized to {SIZE}x{SIZE}, saved in {out_dir}/")

    runs = [("Grayscale", 0, 0)] + [(f"B/W thr={t}", 1, t) for t in args.thresholds]

    ser = None
    if not args.simulate:
        import serial
        ser = serial.Serial(port=args.port, baudrate=args.baud,
                            bytesize=serial.EIGHTBITS, parity=serial.PARITY_NONE,
                            stopbits=serial.STOPBITS_ONE, timeout=REPLY_TIMEOUT_S)

    panels = []
    all_ok = True
    try:
        for title, mode, thr in runs:
            print("-" * 60)
            print(f"{title}: set {switch_instructions(mode, thr)}")
            if not args.simulate and not args.yes:
                input("  Set the switches, then press Enter to send the frame...")
            if args.simulate:
                result = simulate_frame(rgb, mode, thr)
            else:
                result = send_frame(ser, rgb)
            exp = expected_output(rgb, mode, thr)
            res = check(result, exp, mode)
            all_ok &= res["ok"]
            msg = (f"  {SIZE * SIZE - res['mismatches']}/{SIZE * SIZE} pixels match "
                   f"the NumPy reference")
            if mode:
                msg += f"; non-binary values: {res['non_binary']}"
            print(msg + ("  -> PASS" if res["ok"] else "  -> FAIL"))
            if not res["ok"]:
                print("  Hint: if every pixel is off, check the switches match the "
                      "line above (they are read when the frame starts).")
            tag = "gray" if mode == 0 else f"bw_{thr}"
            np.save(out_dir / f"fpga_{tag}.npy", result)
            save_png(out_dir / f"fpga_{tag}.png", result)
            panels.append((title, result, res))
    finally:
        if ser is not None:
            ser.close()

    print("-" * 60)
    print("ALL RUNS MATCH THE REFERENCE" if all_ok else "SOME RUNS FAILED")
    show_results(rgb, panels, out_dir, show=not args.no_show)
    return 0 if all_ok else 1


if __name__ == "__main__":
    sys.exit(main())
