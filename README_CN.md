# MinerU Viewer Plus

[English](README.md) | [中文](README_CN.md)

[MinerU](https://github.com/opendatalab/MinerU) 的增强版交互式查看器与 Gradio 前端。

![arch](https://img.shields.io/badge/python-3.10+-blue) ![license](https://img.shields.io/badge/license-Apache%202.0-green)

## 这是什么？

MinerU 是一款优秀的 PDF/文档解析工具，能精准地将 PDF 转成 Markdown。但官方的 Gradio 网页界面有两个不足：

1. **Markdown 输出是白底纯文本** — 不能对照 PDF 原文查看，也没有识别框（bbox）叠在原文上
2. **没有翻译功能** — 读英文论文不方便

本项目补充了：

- **左右对照查看器**：左边用 pdf.js 渲染原 PDF，彩色半透明框叠在上面标注每块内容的类型（正文/标题/表格/图片等）；右边渲染 Markdown，包含图片、表格、LaTeX 公式。**鼠标悬停在任意识别框上，右边对应文字高亮；点击识别框，右边自动滚动到对应文字。**
- **LaTeX 公式渲染**：支持 `$...$`、`$$...$$`、`\(...\)`、`\[...\]` 四种分隔符，由 KaTeX 渲染成美观的数学公式
- **论文翻译**：默认**悬停翻译**模式，鼠标移到任何段落上，原文下方出现中文翻译。点击按钮可切换为**全文翻译**模式，全部替换为中文译文
- **嵌入 Gradio**：查看器以全宽 92vh 的 iframe 嵌入在 MinerU Gradio 界面中，上传 PDF 点击 Convert 后直接展现

### 界面示意

```
┌─────────────────────────────────────────────────────────────┐
│  MinerU Gradio                                              │
│  ┌──────────────────────┐ ┌──────────────────────────────┐ │
│  │ 上传 PDF  [Convert]  │ │  状态 / 下载结果              │ │
│  └──────────────────────┘ └──────────────────────────────┘ │
│  ┌─────────────────────────────────────────────────────────┐│
│  │              交互式查看器 (92vh 全宽)                    ││
│  │  ┌─────────────────┐ ┌──────────────────────────────┐  ││
│  │  │  PDF + 识别框   │ │  Markdown + 图片 + 公式      │  ││
│  │  │  悬停→类型标签  │ │  悬停→翻译 / 点击框→跳转    │  ││
│  │  └─────────────────┘ └──────────────────────────────┘  ││
│  └─────────────────────────────────────────────────────────┘│
└─────────────────────────────────────────────────────────────┘
```

## 架构

```
┌──────────────┐     ┌──────────────────┐     ┌──────────────────┐
│  浏览器      │────▶│  Viewer API      │────▶│  MinerU 输出     │
│  (查看器)    │     │  (FastAPI:8766)  │     │  目录(磁盘)      │
│              │◀────│  /mineru-viewer  │◀────│  .md, images/,   │
│  pdf.js      │     │  /api/viewer-data│     │  content_list    │
│  marked.js   │     │  /api/file       │     └──────────────────┘
│  KaTeX       │     │  /api/translate  │
└──────────────┘     └──────────────────┘
       ▲                    ▲
       │ iframe             │ HTTP API
       │                    │
┌──────┴────────────────────┴───────────────────────────────────┐
│  MinerU Gradio (端口 7860)                                     │
│  上传 PDF → mineru 解析 → 打开 iframe 指向解析结果目录       │
└──────────────────────────────────────────────────────────────┘
```

## 快速开始

### 环境要求

- Python 3.10 或更新
- MinerU 已正确安装（[官方安装指南](https://github.com/opendatalab/MinerU)）

### 1. 安装 MinerU

参照 [MinerU 官方文档](https://github.com/opendatalab/MinerU) 安装。最简单的命令：

```bash
pip install mineru
```

### 2. 克隆本仓库并安装依赖

```bash
git clone https://github.com/liwenyu2002/mineru-viewer-plus.git
cd mineru-viewer-plus
pip install -r requirements.txt
```

### 3. 启动

**Windows** — 双击 `start.cmd`，或在 PowerShell 中执行：

```powershell
.\start.ps1
```

**Linux / macOS**：

```bash
chmod +x start.sh
./start.sh
```

启动脚本会自动：
- 杀掉端口上的旧进程
- 依次启动 Viewer API 和 MinerU Gradio
- 打开浏览器

启动后会开启两个服务：

| 服务 | 地址 | 作用 |
|---------|-----|---------|
| Viewer API | `http://127.0.0.1:8766` | 提供查看器页面 + 数据接口 + 翻译接口 |
| MinerU Gradio | `http://127.0.0.1:7860` | 主要的网页操作界面 |

### 4. 使用

1. 浏览器打开 `http://127.0.0.1:7860`
2. 上传一篇英文 PDF 论文
3. 点击 **Convert**，等待解析完成
4. 解析完成后，下方会出现交互式查看器
5. 鼠标悬停在左侧 PDF 的彩色识别框上，右侧会高亮对应的 Markdown 文字
6. 鼠标悬停在右侧段落上，段落下方出现中文翻译
7. 点击右上角的翻译切换按钮，可以切换到"全文翻译"模式

## 单独使用查看器

不通过 Gradio 也可以直接用查看器，只需要把 `output_dir` 参数指向任意 MinerU 的输出目录：

```
http://127.0.0.1:8766/mineru-viewer?output_dir=/path/to/mineru/output
```

或者直接打开 `http://127.0.0.1:8766/mineru-viewer`，在输入框中粘贴 MinerU 输出目录路径，点击 Load。

## 环境变量

| 变量 | 默认值 | 说明 |
|----------|---------|-------------|
| `MVP_API_PORT` | `8766` | Viewer API 的监听端口 |
| `MVP_GRADIO_PORT` | `7860` | Gradio 界面的监听端口 |
| `MVP_API_URL` | `http://127.0.0.1:8766` | Viewer API 的基础地址（Gradio 用它拼 iframe 的 src） |
| `MINERU_LOG_LEVEL` | `INFO` | MinerU 日志级别 |

## 功能详解

### PDF 识别框标注

每个内容块用彩色半透明框叠在原 PDF 页面上，不同颜色代表不同类型：

| 颜色 | 类型 |
|-------|------|
| 蓝色 | 正文 / 标题 |
| 紫色 | 图片 / 表格 / 图片说明 |
| 灰色 | 页眉 / 页脚 / 脚注 / 页码 |
| 绿色 | 其他 |

鼠标悬停在框上会弹出类型标签，同时右侧对应 Markdown 文字高亮。点击框会跳转到右侧对应段落。

### LaTeX 公式渲染

支持四种常见分隔符格式：

- `$E = mc^2$` — 行内公式
- `$$F = ma$$` — 独立公式（居中显示）
- `\(a^2 + b^2 = c^2\)` — 行内公式（括号风格）
- `\[\sum_{i=1}^{n} x_i\]` — 独立公式（括号风格）

### 翻译

- **悬停翻译模式**（默认）：鼠标悬停在任意段落上，下方出现浅绿色边框的中文翻译。移开鼠标翻译消失
- **全文翻译模式**：点击按钮切换，所有原文被替换为中文译文
- 翻译结果在后端用 MD5 缓存，相同文本不会重复请求翻译
- 批量翻译每次发送 10 段文本（用 ` ||| ` 拼接），前端逐批更新，按钮实时显示进度 `翻译中 30/172`

## 项目结构

```
mineru-viewer-plus/
├── README.md               # 英文文档
├── README_CN.md            # 中文文档（本文）
├── requirements.txt        # Python 依赖
├── .gitignore
├── start.ps1               # Windows 启动脚本 (PowerShell)
├── start.sh                # Linux/Mac 启动脚本 (Bash)
├── start.cmd               # Windows 启动脚本（CMD 入口，双击用）
├── server/
│   └── app.py              # FastAPI 服务：查看器页面 + 数据API + 翻译API
├── viewer/
│   └── index.html          # 交互式查看器（单文件，零后端依赖）
└── gradio_app/
    └── app.py              # 定制版 MinerU Gradio 前端
```

查看器 `viewer/index.html` 是一个自包含的单页应用。所有外部依赖（pdf.js、marked.js、KaTeX）通过 CDN 加载，浏览器缓存后即可离线使用。

## 实现原理

1. **解析环节**：MinerU 引擎解析上传的 PDF，输出到指定目录：
   - `.md` 文件（Markdown 原文，内含相对路径的图片引用）
   - `content_list_v2.json`（每页每块的类型、bbox 坐标范围、文本内容）
   - `images/` 目录（提取的图片）
   - 原始 PDF 和标注版 PDF

2. **数据接口**（`/api/mineru-viewer-data`）：读取输出目录中的 Markdown 和 content_list，返回 JSON，并拼好图片代理 URL

3. **文件代理**（`/api/mineru-file`）：提供 PDF 和图片文件的 HTTP 访问，自动处理 `auto/` 子目录（MinerU 有时会把结果放在 `auto/` 下）

4. **前端渲染**：
   - `pdf.js` 将 PDF 逐页渲染到 canvas 上
   - 每页额外放一个"覆盖层" canvas，绘制彩色 bbox（坐标从标准化的 [0,1000]×[0,1000] 换算到像素坐标）
   - `marked.js` 加上自定义的 LaTeX 扩展，将 Markdown 转成 HTML
   - `KaTeX` 在 HTML 中渲染数学公式
   - 图片路径从相对路径（`images/xxx.jpg`）改写为文件代理 API 的绝对 URL

5. **翻译**（`/api/translate-batch`）：每批 10 段英文用 ` ||| ` 分隔符拼接，通过 Google 翻译一次性翻译，再按分隔符拆回。后端用 MD5 缓存，避免重复翻译。

## License

Apache 2.0 — 与 MinerU 保持一致。

## 致谢

- [MinerU](https://github.com/opendatalab/MinerU) by OpenDataLab — 核心 PDF 解析引擎
- [pdf.js](https://mozilla.github.io/pdf.js/) by Mozilla — 浏览器端 PDF 渲染
- [marked](https://marked.js.org/) — Markdown 解析器
- [KaTeX](https://katex.org/) — LaTeX 数学公式渲染
- [deep-translator](https://github.com/nidhaloff/deep-translator) — Google 翻译封装
