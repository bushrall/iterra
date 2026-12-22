"""A local stand-in for the two Cloudinary endpoints the backend uses, so the
real Cloudinary SDK code path (request signing, multipart body, HTTP status
handling, answer parsing) can be exercised without an account or network.

It is a FAKE. It models Cloudinary's behaviour as documented and as reported
by Cloudinary support; it has not been compared with a real account. See the
reliability report for how to check the same scenario against a real one.

Endpoints:

- ``POST /v1_1/<cloud>/image/upload`` (Upload API): checks the request
  signature with the API secret, stores the file under its public id
  (``<folder>/<public_id>``). When ``overwrite=0`` and that public id is
  already stored, nothing is stored or changed and the answer is the
  duplicate answer: ``"existing": true`` and *not* a normal upload result
  (see ``DUPLICATE_ANSWER_FIELDS``).
- ``GET /v1_1/<cloud>/resources/image/upload/<public_id>`` (Admin API):
  requires HTTP Basic auth ``api_key:api_secret``; answers the stored asset
  or ``404 {"error": {"message": "Resource not found - ..."}}``.
- ``POST /__control`` (test only, JSON): ``{"lose_next_upload_answer": true}``
  makes the next upload store the asset and then close the connection
  without answering (the "answer lost" case); ``{"reset": true}`` forgets
  everything.

Run on its own (for the Flutter live tests)::

    python -m tests.fake_cloudinary --port 8787 --cloud demo-cloud \\
        --api-key 123456789012345 --api-secret s3cr3t-API-secret-value
"""

from __future__ import annotations

import argparse
import base64
import hashlib
import json
import threading
from dataclasses import dataclass, field
from email.parser import BytesParser
from email.policy import HTTP
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import unquote, urlsplit

# What the duplicate answer carries. Cloudinary's answer for an existing
# public id with overwrite=false is flagged `"existing": true`; which other
# fields it carries is not something this backend relies on. The fake
# returns only identifiers (no secure_url, size or format), the strictest
# case, so the backend must read the stored asset to recover it.
DUPLICATE_ANSWER_FIELDS = ("asset_id", "public_id", "version", "existing")


@dataclass
class StoredAsset:
    public_id: str
    version: int
    format: str
    bytes: int
    width: int
    height: int
    data: bytes
    asset_id: str


@dataclass
class FakeCloudinaryState:
    cloud: str
    api_key: str
    api_secret: str
    assets: dict[str, StoredAsset] = field(default_factory=dict)
    upload_requests: list[dict] = field(default_factory=list)  # form fields of each upload (no file)
    upload_answers: list[dict | None] = field(default_factory=list)  # None = answer lost
    admin_requests: list[str] = field(default_factory=list)  # public ids asked for
    lose_next_upload_answer: bool = False
    # Fields of the stored asset copied into the duplicate answer.
    duplicate_fields: tuple[str, ...] = DUPLICATE_ANSWER_FIELDS
    # Public ids the Admin API answers 404 for (deleted between two calls).
    hidden_from_admin_api: set[str] = field(default_factory=set)
    next_version: int = 1700000000
    lock: threading.Lock = field(default_factory=threading.Lock)

    def full_result(self, a: StoredAsset) -> dict:
        """A normal upload result / Admin API resource for asset `a`."""
        return {
            "asset_id": a.asset_id,
            "public_id": a.public_id,
            "version": a.version,
            "format": a.format,
            "resource_type": "image",
            "type": "upload",
            "bytes": a.bytes,
            "width": a.width,
            "height": a.height,
            "url": f"http://res.cloudinary.com/{self.cloud}/image/upload/v{a.version}/{a.public_id}.{a.format}",
            "secure_url": f"https://res.cloudinary.com/{self.cloud}/image/upload/v{a.version}/{a.public_id}.{a.format}",
        }


def _sniff(data: bytes) -> str | None:
    if data.startswith(b"\xff\xd8\xff"):
        return "jpg"
    if data.startswith(b"\x89PNG\r\n\x1a\n"):
        return "png"
    if len(data) >= 12 and data[:4] == b"RIFF" and data[8:12] == b"WEBP":
        return "webp"
    return None


def _parse_multipart(content_type: str, body: bytes) -> tuple[dict[str, str], bytes | None]:
    msg = BytesParser(policy=HTTP).parsebytes(f"Content-Type: {content_type}\r\n\r\n".encode() + body)
    fields: dict[str, str] = {}
    file_data = None
    for part in msg.iter_parts():
        name = part.get_param("name", header="content-disposition")
        payload = part.get_payload(decode=True) or b""
        if name == "file":
            file_data = payload
        elif name.endswith("[]"):
            prev = fields.get(name[:-2])
            fields[name[:-2]] = payload.decode() if prev is None else f"{prev},{payload.decode()}"
        else:
            fields[name] = payload.decode()
    return fields, file_data


def _signature_ok(fields: dict[str, str], secret: str) -> bool:
    from cloudinary.utils import api_sign_request

    sent = fields.get("signature")
    to_sign = {k: v for k, v in fields.items() if k not in ("signature", "api_key", "file")}
    return bool(sent) and api_sign_request(to_sign, secret) == sent


def make_handler(state: FakeCloudinaryState):
    class Handler(BaseHTTPRequestHandler):
        protocol_version = "HTTP/1.1"

        def log_message(self, *args):  # keep test output clean
            pass

        def _send(self, status: int, payload: dict) -> None:
            data = json.dumps(payload).encode()
            self.send_response(status)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)

        def _error(self, status: int, message: str) -> None:
            self._send(status, {"error": {"message": message}})

        def do_POST(self):  # noqa: N802
            path = urlsplit(self.path).path
            body = self.rfile.read(int(self.headers.get("Content-Length") or 0))
            if path == "/__control":
                cmd = json.loads(body or b"{}")
                with state.lock:
                    if cmd.get("reset"):
                        state.assets.clear()
                        state.upload_requests.clear()
                        state.upload_answers.clear()
                        state.admin_requests.clear()
                        state.lose_next_upload_answer = False
                    if "lose_next_upload_answer" in cmd:
                        state.lose_next_upload_answer = bool(cmd["lose_next_upload_answer"])
                return self._send(200, {"ok": True, "assets": sorted(state.assets)})
            if path != f"/v1_1/{state.cloud}/image/upload":
                return self._error(404, "Unknown endpoint")
            fields, data = _parse_multipart(self.headers.get("Content-Type", ""), body)
            with state.lock:
                state.upload_requests.append(dict(fields))
            if fields.get("api_key") != state.api_key or not _signature_ok(fields, state.api_secret):
                return self._error(401, "Invalid Signature")
            fmt = _sniff(data or b"")
            if fmt is None:
                return self._error(400, "Invalid image file")
            allowed = fields.get("allowed_formats")
            if allowed and fmt not in allowed.split(","):
                return self._error(400, f"Image file format {fmt} not allowed")
            folder = fields.get("folder", "").strip("/")
            pid = fields.get("public_id") or f"auto{len(state.assets) + 1}"
            full_id = f"{folder}/{pid}" if folder else pid
            overwrite = fields.get("overwrite", "1") not in ("0", "false")
            with state.lock:
                existing = state.assets.get(full_id)
                if existing is not None and not overwrite:
                    # Nothing stored or changed; the duplicate answer.
                    full = state.full_result(existing)
                    answer = {k: full[k] for k in state.duplicate_fields if k in full}
                    answer["existing"] = True
                    state.upload_answers.append(answer)
                    return self._send(200, answer)
                state.next_version += 1
                asset = StoredAsset(
                    public_id=full_id,
                    version=state.next_version,
                    format=fmt,
                    bytes=len(data),
                    width=1,
                    height=1,
                    data=data,
                    asset_id=hashlib.md5(full_id.encode()).hexdigest(),
                )
                state.assets[full_id] = asset
                if state.lose_next_upload_answer:
                    # Stored, but the answer never reaches the backend.
                    state.lose_next_upload_answer = False
                    state.upload_answers.append(None)
                    self.close_connection = True
                    self.connection.shutdown(2)
                    return None
                answer = state.full_result(asset)
                state.upload_answers.append(answer)
            return self._send(200, answer)

        def do_GET(self):  # noqa: N802
            path = urlsplit(self.path).path
            prefix = f"/v1_1/{state.cloud}/resources/image/upload/"
            if not path.startswith(prefix):
                return self._error(404, "Unknown endpoint")
            expected = "Basic " + base64.b64encode(f"{state.api_key}:{state.api_secret}".encode()).decode()
            if self.headers.get("Authorization") != expected:
                return self._error(401, "Invalid credentials")
            public_id = unquote(path[len(prefix):])
            with state.lock:
                state.admin_requests.append(public_id)
                asset = None if public_id in state.hidden_from_admin_api else state.assets.get(public_id)
            if asset is None:
                return self._error(404, f"Resource not found - {public_id}")
            return self._send(200, state.full_result(asset))

    return Handler


class FakeCloudinaryServer:
    """Runs the fake on 127.0.0.1 in a background thread."""

    def __init__(self, cloud: str, api_key: str, api_secret: str, port: int = 0) -> None:
        self.state = FakeCloudinaryState(cloud=cloud, api_key=api_key, api_secret=api_secret)
        self._server = ThreadingHTTPServer(("127.0.0.1", port), make_handler(self.state))
        self._thread = threading.Thread(target=self._server.serve_forever, daemon=True)

    @property
    def url(self) -> str:
        return f"http://127.0.0.1:{self._server.server_port}"

    def __enter__(self) -> "FakeCloudinaryServer":
        self._thread.start()
        return self

    def __exit__(self, *exc) -> None:
        self._server.shutdown()
        self._server.server_close()


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    p.add_argument("--port", type=int, default=8787)
    p.add_argument("--cloud", required=True)
    p.add_argument("--api-key", required=True)
    p.add_argument("--api-secret", required=True)
    a = p.parse_args()
    server = FakeCloudinaryServer(a.cloud, a.api_key, a.api_secret, a.port)
    print(f"Fake Cloudinary on {server.url} (cloud {a.cloud})", flush=True)
    try:
        server._server.serve_forever()
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
