# 이 폴더의 명령은 모두 이 파일을 먼저 읽고 실행한다:  . .\env.ps1
# 캐시와 파이썬까지 폴더 안에 두어, 폴더를 지우면 흔적이 남지 않는다.
$here = $PSScriptRoot
$env:UV_CACHE_DIR = "$here\.cache\uv"
$env:UV_PYTHON_INSTALL_DIR = "$here\.python"
$env:HF_HOME = "$here\.cache\hf"
$env:TRITON_CACHE_DIR = "$here\.cache\triton"
$env:UNSLOTH_CPU_PROBE_CACHE_DIR = "$here\.cache\unsloth"
$env:HF_HUB_DISABLE_TELEMETRY = '1'
$env:UNSLOTH_DISABLE_STATISTICS = '1'
$env:DO_NOT_TRACK = '1'
$env:PYTHONUTF8 = '1'
$env:TOKENIZERS_PARALLELISM = 'false'
# Unsloth가 사용자 폴더에 llama.cpp를 새로 받지 않고, 서버와 짝이 맞는 이 변환기를 쓰게 한다
$env:UNSLOTH_LLAMA_CPP_PATH = "$here\tools\llama.cpp-b11873"
$env:UNSLOTH_AUTO_INSTALL = '0'
# 학습 자료를 다 받은 뒤에는 인터넷 없이 돌린다. 모델을 받을 때만 '0'으로 바꾼다
if (-not $env:HF_HUB_OFFLINE) { $env:HF_HUB_OFFLINE = '1' }
