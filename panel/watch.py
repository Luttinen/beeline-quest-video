"""Read the short-lived quest marker emitted by Beeline Video in WoW."""
from __future__ import annotations

import ctypes
import json
from pathlib import Path
import re
import os
import time
from ctypes import wintypes
from urllib.parse import urlencode, urlsplit

import mss
import numpy as np

from wincap import client_region, grab as grab_window, user32

ADDON = Path(os.environ["BEELINE_VIDEO_ADDON"])
SYNC = np.array([(238, 33, 194), (40, 220, 236), (243, 184, 28)], dtype=np.int16)
PALETTE = np.array([
    (208 if n & 8 else 48, 208 if n & 4 else 48, 40 + 56 * (n & 3))
    for n in range(16)
], dtype=np.int16)

# WoW's capture can contain display-transformed colors (observed on its D3D12
# output). The original values are still used by other graphics settings.
DISPLAY_SYNC = np.array([(255, 51, 234), (61, 255, 255), (255, 224, 43)], dtype=np.int16)
DISPLAY_PALETTE = np.array([
    (247 if n & 8 else 72, 247 if n & 4 else 72, (61, 132, 192, 247)[n & 3])
    for n in range(16)
], dtype=np.int16)


user32.GetForegroundWindow.restype = wintypes.HWND
user32.GetWindowThreadProcessId.argtypes = [wintypes.HWND, ctypes.POINTER(wintypes.DWORD)]
kernel = ctypes.windll.kernel32
kernel.OpenProcess.argtypes = [wintypes.DWORD, wintypes.BOOL, wintypes.DWORD]
kernel.OpenProcess.restype = wintypes.HANDLE
kernel.QueryFullProcessImageNameW.argtypes = [
    wintypes.HANDLE, wintypes.DWORD, wintypes.LPWSTR, ctypes.POINTER(wintypes.DWORD)
]
kernel.CloseHandle.argtypes = [wintypes.HANDLE]


def read_marker(image):
    """Return (quest ID, force search, click counter) from a validated strip."""
    pixels = image.astype(np.int16)
    return _decode_strip(pixels, SYNC, PALETTE) or _decode_strip(pixels, DISPLAY_SYNC, DISPLAY_PALETTE)


def _decode_strip(pixels, sync, palette):
    starts = np.max(np.abs(pixels - sync[0]), axis=2) <= 20
    for row in np.flatnonzero(starts.any(axis=1)):
        edges = np.flatnonzero(np.diff(np.r_[False, starts[row], False]))
        for left, right in zip(edges[::2], edges[1::2]):
            width = right - left
            if not 3 <= width <= 32:
                continue
            # Infer a fractional cell width from all three synchronization colors.
            stop = left
            centers = None
            for color in sync:
                line = pixels[row, stop:stop + 36]
                close = np.max(np.abs(line - color), axis=1) <= 22
                if not len(close) or not close[0]:
                    break
                end = np.flatnonzero(~close)
                stop += int(end[0]) if len(end) else len(close)
            else:
                span = (stop - left) / 3
                if 3 <= span <= 32:
                    centers = np.floor(left + (np.arange(13) + .5) * span).astype(int)
                else:
                    continue
            if centers is None:
                continue
            if centers[-1] >= pixels.shape[1]:
                continue
            colors = pixels[row, centers]
            if np.max(np.abs(colors[:3] - sync)) > 22:
                continue
            distances = np.max(np.abs(colors[3:, None] - palette), axis=2)
            decoded = distances.argmin(axis=1)
            if np.any(distances.min(axis=1) > 24):
                continue
            a, b, c, nonce, checksum = (decoded[::2] * 16 + decoded[1::2]).tolist()
            quest = (a * 65536 + b * 256 + c) // 2
            if quest and (a + b + c + nonce + 91) % 256 == checksum:
                return quest, bool(c & 1), nonce
    return None


def forever_window(hwnd):
    if not hwnd:
        return False
    pid = wintypes.DWORD()
    user32.GetWindowThreadProcessId(hwnd, ctypes.byref(pid))
    process = kernel.OpenProcess(0x1000, False, pid.value)
    if not process:
        return False
    try:
        name = ctypes.create_unicode_buffer(2048)
        length = wintypes.DWORD(len(name))
        if not kernel.QueryFullProcessImageNameW(process, 0, name, ctypes.byref(length)):
            return False
        path = Path(name.value)
        return path.name.casefold() == "wow.exe" and path.parent.name.casefold() == "_forever_"
    finally:
        kernel.CloseHandle(process)


def quest_url(quest, force_search):
    if not force_search:
        try:
            links = (ADDON / "Links.lua").read_text(encoding="utf-8-sig")
            pattern = rf'^\s*\[{quest}\]\s*=\s*["\']([^"\']+)["\']'
            found = re.search(pattern, links, re.M)
            if found:
                url = urlsplit(found[1])
                if url.scheme == "https" and url.netloc in {"youtube.com", "www.youtube.com", "youtu.be"}:
                    return found[1]
        except OSError:
            pass
    return "https://www.youtube.com/results?" + urlencode({"search_query": f"wow classic quest {quest}"})


def emit(**data):
    print(json.dumps(data), flush=True)


def run():
    last_marker = None
    last_marker_time = 0.0
    next_window_capture = 0.0
    last_region = None
    last_hwnd = None
    is_forever = False
    with mss.MSS() as capture:
        while True:
            hwnd = user32.GetForegroundWindow()
            if hwnd != last_hwnd:
                is_forever = forever_window(hwnd)
                last_hwnd = hwnd
            region = client_region(hwnd) if is_forever else None
            if region != last_region:
                emit(kind="foreground", region=region)
                last_region = region
            if region:
                now = time.monotonic()
                area = {**region, "width": min(region["width"], 420), "height": min(region["height"], 170)}
                try:
                    image = np.asarray(capture.grab(area))[:, :, 2::-1]
                    marker = read_marker(image)
                except mss.exception.ScreenShotError:
                    marker = None
                # D3D12 can draw directly to the display. Also sample the WoW
                # window itself when the desktop capture misses its marker.
                if marker is None and now >= next_window_capture:
                    next_window_capture = now + .5
                    frame = grab_window(hwnd)
                    if frame is not None:
                        marker = read_marker(frame[:area["height"], :area["width"]])
                if marker is not None:
                    if marker != last_marker or now - last_marker_time > 2.0:
                        emit(kind="quest", quest=marker[0], url=quest_url(*marker[:2]), region=region)
                    last_marker = marker
                    last_marker_time = now
            time.sleep(.13 if region else .35)


if __name__ == "__main__":
    run()
