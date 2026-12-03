"""Export the actual beveled enamel insert UV and signed dihedral guides."""

import json
from pathlib import Path
import sys

import bpy

sys.path.insert(0,str(Path(__file__).resolve().parent))
from paintable import IDS, guide_data, panel

material = bpy.data.materials.new('Guide')
example = panel(IDS[0],material,bpy.context.collection)
output = Path(sys.argv[sys.argv.index('--')+1])
output.write_text(json.dumps({'order':IDS,'mesh':guide_data(example.data)}))
