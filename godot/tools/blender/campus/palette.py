"""세미나실에서 쓰는 칠. 같은 재료는 같은 칠을 써서 한 방의 물건처럼 보이게 한다."""
from kit import Look

ASH = Look('#e4d7c3', rough=0.46, kind='wood', color2='#cbb799', scale=1.0, paint=0.05, grad=0.0, edge=0.05)  # 책상 윗면. 밝은 물푸레 무늬
ASH_DEEP = Look('#c9a67c', rough=0.5, kind='wood', color2='#a98258', scale=1.0, paint=0.06, grad=0.05, edge=0.12)
BAND = Look('#6d727c', rough=0.55, paint=0.03, grad=0.0, edge=0.10)  # 책상 가장자리를 두른 띠
SILVER = Look('#c3c8d0', rough=0.36, metal=0.55, paint=0.03, grad=0.10, edge=0.16)
CHROME = Look('#d3d8df', rough=0.24, metal=0.75, paint=0.02, grad=0.12, edge=0.16)
STEEL = Look('#dfe2e2', rough=0.48, paint=0.03, grad=0.08, edge=0.12)  # 흰 칠을 한 철판
STEEL_GRAY = Look('#aeb4bd', rough=0.48, paint=0.04, grad=0.08, edge=0.12)
PERF = Look('#dfe2e5', rough=0.5, kind='perf', color2='#7d848f', scale=1.0, paint=0.03, grad=0.05, edge=0.10, bump=0.7)
SHELL = Look('#eceae6', rough=0.5, paint=0.03, grad=0.06, edge=0.12)  # 의자의 플라스틱
TEAL = Look('#5f8d92', rough=0.92, kind='fabric', color2='#46727a', scale=1.0, paint=0.07, grad=0.05, edge=0.08, bump=0.5)
NAVY = Look('#3f527a', rough=0.92, kind='fabric', color2='#2c3b5c', scale=1.0, paint=0.07, grad=0.06, edge=0.10, bump=0.5)
CAMEL = Look('#c89b6a', rough=0.95, kind='fabric', color2='#ae8052', scale=0.7, paint=0.09, grad=0.08, edge=0.10, bump=0.6)
CANVAS = Look('#efe4cf', rough=0.95, kind='fabric', color2='#dccbad', scale=0.6, paint=0.07, grad=0.07, edge=0.08, bump=0.6)
LEATHER = Look('#8f5f42', rough=0.55, paint=0.07, grad=0.05, edge=0.16)
RUBBER = Look('#4a4e58', rough=0.75, paint=0.04, grad=0.03, edge=0.12)
INK = Look('#363c4c', rough=0.5, paint=0.04, grad=0.03, edge=0.14)
BLACK = Look('#262a33', rough=0.35, paint=0.03, grad=0.0, edge=0.16)
WHITE = Look('#f5f4f1', rough=0.5, paint=0.025, grad=0.04, edge=0.06)
CORAL = Look('#dd7a63', rough=0.6, paint=0.05, grad=0.05, edge=0.12)
MUSTARD = Look('#e0b252', rough=0.6, paint=0.05, grad=0.05, edge=0.12)
CREAM = Look('#f6ecd9', rough=0.6, paint=0.04, grad=0.05, edge=0.08)
