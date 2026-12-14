"""Privacy-preserving stop occupancy: track dwell in a rectangular ROI, send counts only.

Run --help for camera/video and preview options. No video is saved or uploaded.
"""
from __future__ import annotations

import argparse
import json
import math
import os
import time
import urllib.error
import urllib.request
from datetime import datetime, timezone


class DwellCounter:
    """Count visible tracks only after continuous presence; drop tracks after a short gap."""

    def __init__(self, dwell_seconds: float = 3, max_gap: float = 1):
        if dwell_seconds < 0 or max_gap <= 0:
            raise ValueError("Invalid dwell or tracking gap")
        self.dwell_seconds = dwell_seconds
        self.max_gap = max_gap
        self.tracks: dict[int, tuple[float, float]] = {}

    def update(self, visible_inside: set[int], now: float) -> int:
        for track_id in list(self.tracks):
            if now - self.tracks[track_id][1] > self.max_gap:
                del self.tracks[track_id]
        for track_id in visible_inside:
            first, _ = self.tracks.get(track_id, (now, now))
            self.tracks[track_id] = (first, now)
        return sum(now - self.tracks[track_id][0] >= self.dwell_seconds for track_id in visible_inside)


def parse_roi(value: str) -> tuple[float, float, float, float]:
    try:
        x1, y1, x2, y2 = map(float, value.split(","))
    except ValueError as error:
        raise argparse.ArgumentTypeError("ROI must be x1,y1,x2,y2, normalized to 0..1") from error
    if not all(math.isfinite(x) for x in (x1, y1, x2, y2)) or not (0 <= x1 < x2 <= 1 and 0 <= y1 < y2 <= 1):
        raise argparse.ArgumentTypeError("ROI must satisfy 0 <= x1 < x2 <= 1 and 0 <= y1 < y2 <= 1")
    return x1, y1, x2, y2


def post_count(base: str, key: str, stop: str, people: int, source: str) -> None:
    body = json.dumps({"stopId": stop, "people": people, "source": source,
                       "observedAt": datetime.now(timezone.utc).isoformat()}).encode()
    request = urllib.request.Request(base.rstrip("/") + "/api/panel/operations/transit/count", data=body,
                                     headers={"Content-Type": "application/json", "X-Admin-Key": key}, method="POST")
    with urllib.request.urlopen(request, timeout=3) as response:
        response.read()


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", default="0", help="Webcam index, local video path or camera stream URL")
    parser.add_argument("--stop", default="university", choices=["university", "center", "hospital"])
    parser.add_argument("--server", default="http://localhost:8080")
    parser.add_argument("--model", default="yolo11n.pt", help="Local weights or YOLO model name (first use downloads weights)")
    parser.add_argument("--roi", type=parse_roi, help="Normalized rectangle x1,y1,x2,y2. Omit to select it in preview.")
    parser.add_argument("--dwell", type=float, default=3, help="Seconds in ROI before being counted")
    parser.add_argument("--headless", action="store_true")
    parser.add_argument("--no-post", action="store_true", help="Preview/count without contacting the server")
    parser.add_argument("--max-frames", type=int, default=0, help="Stop after N frames (0 = unlimited)")
    args = parser.parse_args()
    if not math.isfinite(args.dwell) or args.dwell < 0 or args.max_frames < 0:
        parser.error("dwell and max-frames must be non-negative")
    if args.headless and args.roi is None:
        parser.error("--headless requires --roi")
    key = os.environ.get("ADMIN_KEY", "")
    if not args.no_post and not key:
        parser.error("Set ADMIN_KEY in the environment, or use --no-post")
    # Lazy imports keep core logic tests independent of model and camera dependencies.
    try:
        import cv2
        from ultralytics import YOLO
    except ImportError:
        parser.exit(2, "Install dependencies first: python -m pip install -r requirements.txt\n")
    is_camera = args.source.isdigit() or args.source.startswith(("rtsp://", "http://", "https://"))
    capture = cv2.VideoCapture(int(args.source) if args.source.isdigit() else args.source)
    if not capture.isOpened():
        parser.exit(2, "Camera/video could not be opened. Check source and camera permission.\n")
    model = YOLO(args.model)
    counter = DwellCounter(args.dwell)
    roi = args.roi
    last_post, processed = -10.0, 0
    fps = capture.get(cv2.CAP_PROP_FPS)
    if not math.isfinite(fps) or fps <= 0:
        fps = 25
    started = time.monotonic()
    post_status = "Preview only" if args.no_post else "Waiting for first count"
    try:
        while True:
            ok, frame = capture.read()
            if not ok:
                break
            processed += 1
            height, width = frame.shape[:2]
            if roi is None:
                x, y, w, h = cv2.selectROI("Select stop waiting area; ENTER to confirm", frame, fromCenter=False)
                cv2.destroyAllWindows()
                if w <= 0 or h <= 0:
                    break
                roi = (x / width, y / height, (x + w) / width, (y + h) / height)
            x1, y1, x2, y2 = int(roi[0]*width), int(roi[1]*height), int(roi[2]*width), int(roi[3]*height)
            result = model.track(frame, persist=True, classes=[0], conf=.35, tracker="bytetrack.yaml", verbose=False)[0]
            visible_inside: set[int] = set()
            boxes = result.boxes
            if boxes is not None and boxes.id is not None:
                for box, track in zip(boxes.xyxy.cpu().tolist(), boxes.id.int().cpu().tolist()):
                    bx1, by1, bx2, by2 = box
                    # Feet (bottom-center), not head or face, determine membership in the waiting area.
                    px, py = (bx1 + bx2)/2, by2
                    if x1 <= px <= x2 and y1 <= py <= y2:
                        visible_inside.add(track)
                        cv2.rectangle(frame, (int(bx1), int(by1)), (int(bx2), int(by2)), (60, 210, 80), 2)
            clock_value = time.monotonic() - started if is_camera else processed/fps
            people = counter.update(visible_inside, clock_value)
            now = time.monotonic()
            if now - last_post >= 2:
                last_post = now
                if not args.no_post:
                    try:
                        post_count(args.server, key, args.stop, people, "CAMERA" if is_camera else "VIDEO")
                        post_status = "Count sent (simulated fleet)"
                    except (urllib.error.URLError, TimeoutError, OSError):
                        post_status = "Server unavailable - retrying"
                print(f"{args.stop}: {people} | {post_status}", flush=True)
            if not args.headless:
                cv2.rectangle(frame, (x1, y1), (x2, y2), (255, 180, 0), 2)
                cv2.putText(frame, f"Waiting: {people} | {post_status}", (15, 30), cv2.FONT_HERSHEY_SIMPLEX, .6, (255, 180, 0), 2)
                cv2.imshow("Stop count - Q to exit", frame)
                if cv2.waitKey(1) & 0xFF == ord("q"):
                    break
            if args.max_frames and processed >= args.max_frames:
                break
    finally:
        capture.release()
        cv2.destroyAllWindows()
    # No final zero is sent: losing the feed is unknown, not an empty stop. Counts expire on the server.


if __name__ == "__main__":
    main()
