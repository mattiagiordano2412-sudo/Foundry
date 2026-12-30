#!/usr/bin/env python3
from pathlib import Path
MAX=64*1024
def encode_module(path):
 p=Path(path)
 if p.suffix.lower()!='.lua':raise ValueError('only text .lua source is supported')
 with p.open('rb') as f:raw=f.read(MAX+1)
 if not 0<len(raw)<=MAX:raise ValueError('invalid module length')
 text=raw.decode('utf-8','strict')
 if text.startswith('\ufeff') or any(ord(c)<32 and c not in '\t\r\n' or 127<=ord(c)<=159 for c in text):raise ValueError('illegal non-text control characters')
 return raw
