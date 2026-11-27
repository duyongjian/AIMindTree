@echo off
REM ============================================================
REM  AIMindTree LLM Server 启动脚本（llama-server 需另行启动，本脚本只检查端口）
REM
REM  用法：
REM     scripts\run_llm_server.bat              默认 8787 端口
REM     scripts\run_llm_server.bat --port 8788  端口被占时换一个
REM
REM  它做两件事：
REM    1) 探测 llama-server 是否在 127.0.0.1:8085 跑着 —— 仅作 WARN 提示，不影响启动
REM    2) 启动 LLM Server（Python）—— http://127.0.0.1:8787
REM
REM  llm_server 现在是多后端管理后台 + 任务队列 + 配置中心，本地 llama.cpp 没起也能启动：
REM  管理后台 / 云端后端（MiniMax 等）仍可用，只有本地推理会失败。
REM  需要本地推理时，另开 scripts\run_llama_server.bat（它只起 llama-server，不起 Python 服务端）。
REM
REM  启动后：
REM    管理后台   http://127.0.0.1:8787/admin
REM    健康检查   http://127.0.0.1:8787/health
REM    推理后端   http://127.0.0.1:8085/health
REM  退出：在本窗口按 Ctrl+C（llama-server 是独立进程/窗口，需单独关）
REM ============================================================
setlocal EnableDelayedExpansion

set "REPO=%~dp0.."
set "VENV=C:\Users\ASUS\.workbuddy\binaries\python\envs\aimindtree-llm\Scripts\python.exe"
set "BASE=C:\Users\ASUS\.workbuddy\binaries\python\versions\3.13.12\python.exe"
set "LLAMA_HOST=127.0.0.1"
set "LLAMA_PORT=8085"

REM 清空代理：本机系统代理 127.0.0.1:44166 会把 127.0.0.1 的请求送给代理，
REM 表现为「本地后端连不上」的假故障（服务端默认 trust_env=False，这里双保险）。
set "HTTP_PROXY="
set "HTTPS_PROXY="
set "http_proxy="
set "https_proxy="
set "NO_PROXY=localhost,127.0.0.1,::1"
set "no_proxy=localhost,127.0.0.1,::1"

REM ---------- Python 解释器 ----------
if exist "%VENV%" (
    set "PY=%VENV%"
    echo [llm_server] using venv: %VENV%
) else (
    set "PY=%BASE%"
    echo [llm_server] venv not found, using base python: %BASE%
    echo [llm_server] if dependencies are missing, run:
    echo     "%BASE%" -m pip install -r "%REPO%\llm_server\requirements.txt"
)

REM ---------- [1/2] 探测 llama-server（仅提示，不阻断启动） ----------
REM llm_server 的角色是管理后台 + 多后端推理代理 + 任务队列；本地 llama.cpp 不在
REM 并不影响它启动（config.yaml 亦约定「没起不影响 llm_server 启动」）。
REM 这里只做软性探测：在线打印 OK，不在线打印 WARN 后继续往下走。
echo [llm_server] [1/2] probing llama-server on %LLAMA_HOST%:%LLAMA_PORT% ...

curl -s -m 3 http://%LLAMA_HOST%:%LLAMA_PORT%/health >nul 2>&1
if not errorlevel 1 goto :llama_ready

echo [llm_server] WARN: llama-server 未在 %LLAMA_HOST%:%LLAMA_PORT% 响应。
echo [llm_server] llm_server 仍将启动（管理后台 / 云端后端可用）；
echo [llm_server] 本地 llama.cpp 推理会失败，需要时请另开 scripts\run_llama_server.bat

:llama_ready
echo [llm_server] llama-server probe done（http://%LLAMA_HOST%:%LLAMA_PORT%/health）


REM ---------- [2/2] LLM Server ----------
echo [llm_server] [2/2] starting LLM Server ...
echo [llm_server] repo: %REPO%
echo.

"%PY%" "%REPO%\llm_server\run.py" %*

if errorlevel 1 (
    echo.
    echo [llm_server] exited with error. Common causes:
    echo   1^) dependencies missing  -^> pip install -r llm_server\requirements.txt
    echo   2^) port 8787 occupied    -^> run_llm_server.bat --port 8788
    echo   3^) config.yaml broken    -^> check llm_server\config.yaml
    echo   4^) llama-server 掉了     -^> 看 8085 那个独立窗口的报错（显存不足最常见）
    pause
)

endlocal
