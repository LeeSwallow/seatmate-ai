"""인물 하나를 만든다.
blender --background --factory-startup --python build.py -- <인물> [--look 폴더] [--stage hair|cloth|all]"""
import argparse
import importlib
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True
import bpy  # noqa: E402
from lib import view  # noqa: E402

ap = argparse.ArgumentParser()
ap.add_argument('who')
ap.add_argument('--look')
ap.add_argument('--stage', default='all')
a = ap.parse_args(sys.argv[sys.argv.index('--') + 1:])
view.reset()
from lib import make  # noqa: E402
make.run(importlib.import_module('people.' + a.who), a.look, a.stage)
