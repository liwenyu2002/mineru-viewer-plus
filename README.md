# MinerU Viewer Plus

[English](README.md) | [中文](README_CN.md)

Enhanced interactive viewer and Gradio frontend for [MinerU](https://github.com/opendatalab/MinerU) — a powerful PDF/document parsing tool.

![arch](https://img.shields.io/badge/python-3.10+-blue) ![license](https://img.shields.io/badge/license-Apache%202.0-green)

## What is this?

MinerU does an excellent job parsing PDFs into Markdown, but the default Gradio web UI has two limitations:

1. **The markdown output is plain white-background text** — no PDF side-by-side comparison, no bbox overlay
2. **No translation support** for reading English papers in your native language

This project adds:

- **Interactive side-by-side viewer**: left panel shows the original PDF with colored bbox overlays (text, title, table, image, etc.), right panel shows rendered Markdown with images, tables, and LaTeX formulas. Click any bbox to jump to the corresponding text.
- **LaTeX formula rendering**: formulas in `$...$`, `$$...$$`, `\(...\)`, `\[...\]` all render beautifully via KaTeX
- **Hover translation**: mouse over any paragraph to see its Chinese translation. Toggle to "full-text translation" mode to replace all text with translations.
- **Embedded in Gradio**: the viewer runs as a full-width iframe inside the MinerU Gradio app

### Screenshot

```
┌─────────────────────────────────────────────────────────────┐
│  MinerU Gradio                                              │
│  ┌──────────────────────┐ ┌──────────────────────────────┐ │
│  │ Upload PDF [Convert] │ │  Status / Download            │ │
│  └──────────────────────┘ └──────────────────────────────┘ │
│  ┌─────────────────────────────────────────────────────────┐│
│  │           Interactive Viewer (92vh iframe)              ││
│  │  ┌─────────────────┐ ┌──────────────────────────────┐  ││
│  │  │   PDF + bboxes  │ │  Markdown + images + LaTeX   │  ││
│  │  │   (click→jump)  │ │  (hover→translate)           │  ││
│  │  └─────────────────┘ └──────────────────────────────┘  ││
│  └─────────────────────────────────────────────────────────┘│
└─────────────────────────────────────────────────────────────┘
```

## Architecture

```
┌──────────────┐     ┌──────────────────┐     ┌──────────────────┐
│  Browser     │────▶│  Viewer API      │────▶│  MinerU output   │
│  (viewer)    │     │  (FastAPI:8766)  │     │  dir on disk     │
│              │◀────│  /mineru-viewer  │◀────│  .md, images,    │
│  pdf.js      │     │  /api/viewer-data│     │  content_list    │
│  marked.js   │     │  /api/file       │     └──────────────────┘
│  KaTeX       │     │  /api/translate  │
└──────────────┘     └──────────────────┘
       ▲                    ▲
       │ iframe             │ HTTP API
       │                    │
┌──────┴────────────────────┴───────────────────────────────────┐
│  MinerU Gradio (port 7860)                                     │
│  Upload PDF → mineru parse → open viewer iframe with       │
│  output_dir pointing to the parsed result                     │
└──────────────────────────────────────────────────────────────┘
```

## Quick Start

### Prerequisites

- Python 3.10 or newer
- MinerU installed and working ([official guide](https://github.com/opendatalab/MinerU))

### 1. Install MinerU

Follow the [MinerU installation guide](https://github.com/opendatalab/MinerU). The simplest way:

```bash
pip install mineru
```

### 2. Clone and install deps

```bash
git clone https://github.com/liwenyu2002/mineru-viewer-plus.git
cd mineru-viewer-plus
pip install -r requirements.txt
```

### 3. Launch

**Windows** — double-click `start.cmd`, or:

```powershell
.\start.ps1
```

**Linux / macOS**:

```bash
chmod +x start.sh
./start.sh
```

This starts two services:

| Service | URL | Purpose |
|---------|-----|---------|
| Viewer API | `http://127.0.0.1:8766` | Serves viewer HTML + data/translation APIs |
| MinerU Gradio | `http://127.0.0.1:7860` | The main web UI |

### 4. Use

1. Open `http://127.0.0.1:7860` in your browser
2. Upload a PDF (English academic papers work best)
3. Click **Convert** and wait for parsing to finish
4. The interactive viewer loads in the large area below
5. Hover over colored bboxes on the PDF to highlight corresponding markdown text
6. Hover over paragraphs on the right to see Chinese translations
7. Click the translation toggle button (top-right) to switch to full-text translation mode

## Standalone Viewer

You can also use the viewer without Gradio — just point it at any MinerU output directory:

```
http://127.0.0.1:8766/mineru-viewer?output_dir=/path/to/mineru/output
```

Or open the viewer directly and paste a MinerU output directory path into the input box.

## Environment Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `MVP_API_PORT` | `8766` | Viewer API server port |
| `MVP_GRADIO_PORT` | `7860` | Gradio app port |
| `MVP_API_URL` | `http://127.0.0.1:8766` | Viewer API base URL (used by Gradio to build iframe src) |
| `MINERU_LOG_LEVEL` | `INFO` | MinerU log level |

## Features

### PDF Annotation Overlay

Colored bounding boxes overlay on PDF pages, with type labels:

| Color | Type |
|-------|------|
| Blue | Text / Title |
| Purple | Image / Table / Caption |
| Gray | Header / Footer / Footnote |
| Green | Other |

### LaTeX Formula Rendering

All four common delimiter styles are supported:

- `$E = mc^2$` — inline math
- `$$F = ma$$` — display math
- `\(a^2 + b^2 = c^2\)` — inline (bracket style)
- `\[\sum_{i=1}^{n} x_i\]` — display (bracket style)

### Translation

- **Hover mode** (default): mouse over any paragraph to see its Chinese translation below
- **Full-text mode**: toggle to replace all original text with translations
- Translations are cached on the backend (MD5-based), so repeated views are instant
- Chunked batch translation (10 texts per API call) with incremental progress display

## Project Structure

```
mineru-viewer-plus/
├── README.md
├── requirements.txt
├── start.ps1              # Windows launcher
├── start.sh               # Linux/Mac launcher
├── start.cmd              # Windows CMD wrapper
├── server/
│   └── app.py             # FastAPI: viewer HTML + data API + translation
├── viewer/
│   └── index.html         # Interactive viewer (pdf.js + marked.js + KaTeX)
└── gradio_app/
    └── app.py             # Customized MinerU Gradio frontend
```

The viewer (`viewer/index.html`) is a self-contained single-page application. All external dependencies (pdf.js, marked.js, KaTeX) are loaded from CDN, so it works offline once cached by the browser.

## How it works

1. **Parsing**: MinerU's `mineru` engine parses the uploaded PDF into:
   - A `.md` markdown file (with relative image paths)
   - A `content_list_v2.json` file (bbox coordinates, types, content for each block on each page)
   - An `images/` directory with extracted figures
   - The original and layout PDF files

2. **Viewer data API** (`/api/mineru-viewer-data`): reads the markdown and content_list from the output directory, returns them as JSON with properly constructed image proxy URLs

3. **File proxy** (`/api/mineru-file`): serves PDF and image files from the output directory (handles both direct and `auto/` subdirectory layouts)

4. **Frontend rendering**:
   - `pdf.js` renders PDF pages onto canvases
   - A second "overlay" canvas per page draws colored bboxes from the content_list coordinates (normalized [0,1000]×[0,1000])
   - `marked.js` with a custom LaTeX extension renders the Markdown
   - `KaTeX` renders formulas inside the rendered HTML
   - Image paths are rewritten from relative (`images/xxx.jpg`) to the file proxy API

5. **Translation** (`/api/translate-batch`): chunks of up to 10 English texts are joined by a separator, translated via Google Translate in one call, then split back. MD5 caching avoids re-translating the same text.

## License

Apache 2.0 — same as MinerU.

## Credits

- [MinerU](https://github.com/opendatalab/MinerU) by OpenDataLab — the core PDF parsing engine
- [pdf.js](https://mozilla.github.io/pdf.js/) by Mozilla — client-side PDF rendering
- [marked](https://marked.js.org/) — Markdown parser
- [KaTeX](https://katex.org/) — LaTeX math rendering
- [deep-translator](https://github.com/nidhaloff/deep-translator) — Google Translate wrapper
