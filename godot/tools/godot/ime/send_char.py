"""다른 프로세스에서 창에 글자를 보낸다. 입력기가 확정한 글자가 오는 길(WM_CHAR)과 같다.
python -I send_char.py <hwnd> <글자들>"""
import ctypes, sys, time
from ctypes import wintypes
post = ctypes.windll.user32.PostMessageW
post.argtypes = [wintypes.HWND, wintypes.UINT, wintypes.WPARAM, wintypes.LPARAM]
raw = sys.argv[2].encode("utf-16-le")
for ch in [raw[i:i + 2] for i in range(0, len(raw), 2)]:
    ok = post(int(sys.argv[1]), 0x0102, int.from_bytes(ch, "little"), 1)
    if not ok:
        print("보내지 못함", ctypes.GetLastError())
    time.sleep(0.05)
