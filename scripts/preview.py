#!/usr/bin/env python3
"""Serve a private, auto-reloading Branch Rush build from this checkout."""

import argparse
import hashlib
import io
import json
import mimetypes
import os
import re
import subprocess
import tempfile
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlsplit
from zipfile import BadZipFile, ZipFile

ROOT = Path(__file__).resolve().parents[1]
GODOT = os.environ.get("GODOT", "godot")
# Never serve the checkout or share the release build directory.
EXPORTS = (
    "index.html",
    "index.js",
    "index.wasm",
    "index.icon.png",
    "index.apple-touch-icon.png",
    "index.audio.worklet.js",
    "index.audio.position.worklet.js",
)
CLIENT = (ROOT / "scripts/preview.js").read_bytes()
files = {}
state = {"version": "", "status": "Building preview…"}
changed = threading.Condition()


def snapshot():
    paths = [ROOT / name for name in ("project.godot", "export_presets.cfg", "scripts/preview.js")]
    paths.extend(ROOT.glob("*.tscn"))
    for folder in ("game", "assets", "web"):
        paths.extend((ROOT / folder).rglob("*"))
    result = {}
    for path in paths:
        if path.name.startswith(".") or path.name.endswith(("~", ".swp", ".tmp")):
            continue
        try:
            if path.is_file():
                info = path.stat()
                result[path.relative_to(ROOT).as_posix()] = (info.st_mtime_ns, info.st_size)
        except FileNotFoundError:
            pass  # An editor replaced the file between scans.
    return result


def godot(*args):
    result = subprocess.run(
        [GODOT, "--headless", *args],
        cwd=ROOT,
        check=False,
        timeout=90,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
    )
    # Godot can exit successfully even on script errors.
    if result.returncode or "ERROR:" in result.stdout:
        print(result.stdout, flush=True)
        raise RuntimeError("Godot build failed")


def update_scripts(pack, edits):
    # Godot accepts source scripts in ZIP packs. Replace only changed scripts
    # and drop the remaps that would otherwise load their stale compiled copies.
    replace = {p + suffix for p in edits for suffix in ("", "c", ".remap")}
    with ZipFile(io.BytesIO(files["game.zip"][0])) as old, ZipFile(pack, "w") as new:
        for name in old.namelist():
            if name not in replace:
                new.writestr(name, old.read(name))
        for name in edits:
            new.write(ROOT / name, name)


def build(kind, edits):
    with tempfile.TemporaryDirectory(prefix="branch-rush-") as stage:
        folder = Path(stage)
        pack = folder / "game.zip"
        names = ("game.zip",)
        if kind == "Full export":
            godot("--export-release", "Web", folder / "index.html")
            (folder / "game.webmanifest").write_bytes((ROOT / "web/game.webmanifest").read_bytes())
            client = ROOT / "scripts/preview.js"
            (folder / "preview.js").write_bytes(client.read_bytes() if client.exists() else CLIENT)
            names += (*EXPORTS, "game.webmanifest", "preview.js")
        if kind == "Scripts":
            update_scripts(pack, edits)
        else:
            godot("--export-pack", "Web", pack)
        # Load the actual exported scripts before replacing the last playable version.
        godot("--main-pack", pack, "--quit-after", "2")
        updated = files.copy()
        for name in names:
            data = (folder / name).read_bytes()
            if not data:
                raise RuntimeError(f"Empty export: {name}")
            updated[name] = (data, '"' + hashlib.sha256(data).hexdigest() + '"')
        return updated


def publish(status, updated=None):
    global files
    with changed:
        if updated is not None:
            files = updated
            state["version"] = str(time.time_ns())
        state["status"] = status
        changed.notify_all()


def watch():
    previous = {}
    published = {}
    while True:
        current = snapshot()
        if current == previous:
            time.sleep(0.18)
            continue
        time.sleep(0.18)
        if current != snapshot():
            continue
        edits = {p for p in current.keys() | published.keys() if current.get(p) != published.get(p)}
        if not published or any(
            p.startswith("web/")
            or p
            in ("export_presets.cfg", "project.godot", "assets/branch-rush.svg", "scripts/preview.js")
            for p in edits
        ):
            kind = "Full export"
        elif all(p.endswith(".gd") and p in current and p in published for p in edits):
            kind = "Scripts"
        else:
            kind = "Game pack"
        previous = current
        start = time.monotonic()
        publish("Building preview…")
        try:
            updated = build(kind, edits)
            if current != snapshot():
                continue  # More edits arrived while Godot was working.
            publish("", updated)
            print(f"{kind} ready in {time.monotonic() - start:.2f}s", flush=True)
            published = current
        except (OSError, RuntimeError, BadZipFile, subprocess.TimeoutExpired) as error:
            print(error, flush=True)
            publish("Build failed. Waiting for the next edit.")


class Preview(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, *args):
        pass

    def events(self):
        self.send_response(200)
        self.send_header("Content-Type", "text/event-stream")
        self.send_header("Cache-Control", "no-store")
        self.send_header("Connection", "close")
        self.end_headers()
        while True:
            with changed:
                message = json.dumps(state)
            self.wfile.write(f"data: {message}\n\n".encode())
            with changed:
                changed.wait_for(lambda last=message: json.dumps(state) != last, timeout=15)

    def do_GET(self):
        try:
            self.serve()
        except (BrokenPipeError, ConnectionResetError):
            pass

    def do_HEAD(self):
        self.serve()

    def serve(self):
        host = self.headers.get("Host", "").split(":")[0]
        if host not in ("127.0.0.1", "localhost"):
            return self.send_error(403)
        path = urlsplit(self.path).path
        if path == "/events" and self.command == "GET":
            return self.events()
        name = "index.html" if path == "/" else path.removeprefix("/")
        with changed:
            version, status, site = state["version"], state["status"], files
        etag = None
        if name == "index.html":
            if not site:
                data = f'<meta charset="utf-8"><meta http-equiv="refresh" content="2">{status}'.encode()
            else:
                html = site[name][0].decode()
                tag = f'<script src="preview.js" data-version="{version}"></script>'
                html = html.replace('<script src="index.js">', tag + '<script src="index.js">', 1)
                html = re.sub(r'"index\.pck":\d+', f'"game.zip":{len(site["game.zip"][0])}', html)
                html = html.replace(
                    "new Engine(config)", 'new Engine({...config, mainPack: "game.zip"})'
                )
                data = html.encode()
        elif name in site:
            data, etag = site[name]
        else:
            return self.send_error(404)
        if etag and self.headers.get("If-None-Match") == etag:
            self.send_response(304)
            self.end_headers()
            return
        self.send_response(200)
        self.send_header("Content-Type", mimetypes.guess_type(name)[0] or "application/octet-stream")
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-cache" if etag else "no-store")
        if etag:
            self.send_header("ETag", etag)
        self.end_headers()
        if self.command == "GET":
            self.wfile.write(data)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--port", type=int, default=4780)
    port = parser.parse_args().port
    with ThreadingHTTPServer(("127.0.0.1", port), Preview) as server:
        print(f"Watching {ROOT} at http://127.0.0.1:{port}/", flush=True)
        threading.Thread(target=watch, daemon=True).start()
        server.serve_forever()
