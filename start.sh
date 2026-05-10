#!/usr/bin/env bash
# ───────────────────────────────────────────────────────────
# MinerU Viewer Plus — Launcher (Linux / macOS)
# ───────────────────────────────────────────────────────────
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
API_PORT="${MVP_API_PORT:-8766}"
GRADIO_PORT="${MVP_GRADIO_PORT:-7860}"

echo "========================================"
echo " MinerU Viewer Plus Launcher"
echo "========================================"
echo ""

# ── Kill old processes on our ports ──
for port in "$API_PORT" "$GRADIO_PORT"; do
    pid=$(lsof -ti ":$port" 2>/dev/null || true)
    if [ -n "$pid" ]; then
        kill -9 $pid 2>/dev/null || true
        echo "[OK] Killed old process on port $port (PID $pid)"
    fi
done
sleep 1

# ── Find python ──
PYTHON=""
for cmd in python3 python py; do
    if command -v "$cmd" &>/dev/null; then
        PYTHON="$cmd"
        break
    fi
done

if [ -z "$PYTHON" ]; then
    echo "[ERROR] Python not found in PATH."
    exit 1
fi
echo "[OK] Python: $($PYTHON --version)"

# ── Viewer API server ──
echo ""
echo "[...] Starting Viewer API on http://127.0.0.1:$API_PORT ..."
"$PYTHON" -m uvicorn server.app:app --host 127.0.0.1 --port "$API_PORT" &
API_PID=$!
sleep 2

if kill -0 $API_PID 2>/dev/null; then
    echo "[OK] Viewer API started (PID $API_PID)"
else
    echo "[ERROR] Viewer API failed to start"
    exit 1
fi

# ── MinerU Gradio app ──
echo ""
echo "[...] Starting MinerU Gradio on http://127.0.0.1:$GRADIO_PORT ..."
MVP_API_URL="http://127.0.0.1:$API_PORT" "$PYTHON" gradio_app/app.py --server-name 127.0.0.1 --server-port "$GRADIO_PORT" &
GRADIO_PID=$!
sleep 4

if kill -0 $GRADIO_PID 2>/dev/null; then
    echo "[OK] MinerU Gradio started (PID $GRADIO_PID)"
else
    echo "[WARN] MinerU Gradio may still be starting..."
fi

# ── Print summary ──
echo ""
echo "========================================"
echo " Services:"
echo "   Viewer API   http://127.0.0.1:$API_PORT"
echo "   MinerU Gradio http://127.0.0.1:$GRADIO_PORT"
echo "========================================"
echo ""
echo "Press Ctrl+C to stop all services."

# Wait for either process to exit
trap "kill $API_PID $GRADIO_PID 2>/dev/null; exit 0" INT TERM
wait
