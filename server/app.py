"""MinerU Viewer Plus — standalone FastAPI server.

Serves the interactive viewer and provides:
  - /mineru-viewer           — viewer HTML
  - /api/mineru-viewer-data   — markdown + content_list + file paths
  - /api/mineru-file          — file proxy (PDF, images)
  - /api/translate-batch      — EN→ZH batch translation
"""

from __future__ import annotations

import asyncio
import hashlib
import json
import os
import threading
from pathlib import Path
from typing import Any

import uvicorn
from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import HTMLResponse, Response, FileResponse
from pydantic import BaseModel, Field

# ── App ───────────────────────────────────────────────────────────

app = FastAPI(title="MinerU Viewer Plus", version="1.0.0")
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


# ── viewer HTML ────────────────────────────────────────────────────

VIEWER_HTML = Path(__file__).resolve().parent.parent / "viewer" / "index.html"


@app.get("/mineru-viewer")
async def viewer_page() -> Response:
    html = VIEWER_HTML.read_text(encoding="utf-8")
    return HTMLResponse(content=html)


# ── viewer data API ─────────────────────────────────────────────────

@app.get("/api/mineru-viewer-data")
async def get_mineru_viewer_data(output_dir: str = "") -> dict[str, Any]:
    """Return content_list_v2, markdown, and file paths for the interactive viewer."""
    out_path = Path(output_dir)
    if not out_path.exists():
        raise HTTPException(status_code=404, detail=f"Output directory not found: {output_dir}")

    candidates = [out_path, out_path / "auto"]
    md_file: Path | None = None
    cl_file: Path | None = None
    pdf_file: Path | None = None

    for base in candidates:
        if not base.exists():
            continue
        for f in sorted(base.iterdir()):
            name = f.name.lower()
            if name.endswith(".md") and md_file is None:
                md_file = f
            elif "content_list_v2" in name and cl_file is None:
                cl_file = f
            elif name.endswith("_origin.pdf") and pdf_file is None:
                pdf_file = f

    if md_file is None or cl_file is None:
        raise HTTPException(status_code=404, detail=f"Required files not found in {output_dir}")

    md_content = ""
    try:
        md_content = md_file.read_text(encoding="utf-8")
    except Exception:
        pass

    content_list: list[Any] = []
    try:
        content_list = json.loads(cl_file.read_text(encoding="utf-8"))
    except Exception:
        pass

    pdf_name = pdf_file.name if pdf_file else ""
    if md_file.parent.name == "auto":
        img_prefix = "auto/images/"
    else:
        img_prefix = "images/"

    return {
        "output_dir": str(out_path),
        "md_content": md_content,
        "content_list": content_list,
        "pdf_name": pdf_name,
        "pdf_url": f"/api/mineru-file?output_dir={out_path.as_posix()}&file={pdf_name}" if pdf_name else "",
        "image_base": f"/api/mineru-file?output_dir={out_path.as_posix()}&file={img_prefix}",
    }


# ── file proxy ──────────────────────────────────────────────────────

@app.get("/api/mineru-file")
async def get_mineru_file(output_dir: str = "", file: str = "") -> Response:
    """Serve a file from within a MinerU output directory (PDF, image, etc.)."""
    out_path = Path(output_dir)
    if not out_path.exists():
        raise HTTPException(status_code=404, detail="Output dir not found")

    target = (out_path / file).resolve()
    if not str(target).startswith(str(out_path.resolve())):
        raise HTTPException(status_code=403, detail="Path traversal denied")

    if not target.exists():
        target_auto = (out_path / "auto" / file).resolve()
        if not str(target_auto).startswith(str(out_path.resolve())):
            raise HTTPException(status_code=403, detail="Path traversal denied")
        if not target_auto.exists():
            raise HTTPException(status_code=404, detail=f"File not found: {file}")
        target = target_auto

    return FileResponse(target)


# ── translation API ─────────────────────────────────────────────────

_translation_cache: dict[str, str] = {}
_translation_lock = threading.Lock()


class TranslateRequest(BaseModel):
    texts: list[str] = Field(default_factory=list)


@app.post("/api/translate-batch")
async def translate_batch(req: TranslateRequest) -> dict[str, Any]:
    """Translate a batch of English texts to Chinese. Results are cached."""
    if not req.texts:
        return {"translations": []}

    uncached: list[tuple[int, str]] = []
    results: list[str] = [""] * len(req.texts)

    for i, text in enumerate(req.texts):
        t = text.strip()
        if not t:
            results[i] = t
            continue
        key = hashlib.md5(t.encode()).hexdigest()
        with _translation_lock:
            cached = _translation_cache.get(key)
        if cached is not None:
            results[i] = cached
        else:
            uncached.append((i, t))

    if uncached:
        from deep_translator import GoogleTranslator
        translator = GoogleTranslator(source="en", target="zh-CN")
        chunk_size = 10
        for chunk_start in range(0, len(uncached), chunk_size):
            chunk = uncached[chunk_start:chunk_start + chunk_size]
            texts_to_translate = [t for _, t in chunk]
            try:
                joined = " ||| ".join(texts_to_translate)
                translated_joined = translator.translate(joined)
                translated_parts = translated_joined.split(" ||| ")
                if len(translated_parts) == len(chunk):
                    for j, (i, text) in enumerate(chunk):
                        translated = translated_parts[j].strip()
                        results[i] = translated
                        key = hashlib.md5(text.encode()).hexdigest()
                        with _translation_lock:
                            _translation_cache[key] = translated
                else:
                    raise ValueError("Split mismatch")
            except Exception:
                for j, (i, text) in enumerate(chunk):
                    try:
                        translated = translator.translate(text)
                        results[i] = translated
                        key = hashlib.md5(text.encode()).hexdigest()
                        with _translation_lock:
                            _translation_cache[key] = translated
                    except Exception:
                        results[i] = text
                    if j < len(chunk) - 1:
                        await asyncio.sleep(0.15)
            if chunk_start + chunk_size < len(uncached):
                await asyncio.sleep(0.2)

    return {"translations": results}


# ── main ────────────────────────────────────────────────────────────

def create_server(host: str = "127.0.0.1", port: int = 8766) -> uvicorn.Server:
    config = uvicorn.Config(app, host=host, port=port, log_level="info")
    return uvicorn.Server(config)


def main() -> None:
    host = os.getenv("MVP_API_HOST", "127.0.0.1")
    port = int(os.getenv("MVP_API_PORT", "8766"))
    uvicorn.run(app, host=host, port=port, log_level="info")


if __name__ == "__main__":
    main()
