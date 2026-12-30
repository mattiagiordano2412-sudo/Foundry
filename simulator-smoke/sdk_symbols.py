#!/usr/bin/env python3
"""Catalog exported API *symbol names* and install names, not Apple SDK files or binaries."""
import sys,json,re, pathlib
sdk=pathlib.Path(sys.argv[1]);out=pathlib.Path(sys.argv[2])
def exports(p):
 s=p.read_text(errors='replace');names=set()
 # TAPI v4 YAML, public symbols and ObjC metadata. No copying SDK content.
 for field,items in re.findall(r'(?m)^\s*(symbols|weak-symbols|thread-local-symbols|objc-classes|objc-ivars|objc-eh-types):\s*\[([^\]]*)\]',s):
  for token in items.split(','):
   token=token.strip().strip("'\"")
   if not token:continue
   if field=='objc-classes': names.update(('_OBJC_CLASS_$_'+token,'_OBJC_METACLASS_$_'+token))
   elif field=='objc-ivars':names.add('_OBJC_IVAR_$_'+token)
   elif field=='objc-eh-types':names.add('_OBJC_EHTYPE_$_'+token)
   elif token.startswith('_') or token=='dyld_stub_binder':names.add(token)
 # On SDK formats without YAML fields, fail explicitly instead of inventing symbols.
 return names
groups={}
system=sdk/'usr/lib/libSystem.tbd';assert system.exists()
systemfiles=[system]+list((sdk/'usr/lib/system').glob('*.tbd'))
groups['/usr/lib/libSystem.B.dylib']=set().union(*(exports(p) for p in systemfiles))
for n in ('libobjc','libz','libc++','libc++abi'):
 p=sdk/'usr/lib'/f'{n}.tbd'
 if p.exists():
  match=re.search(r"install-name:\s*['\"]?([^'\"\n]+)",p.read_text())
  if match:groups[match.group(1).strip()]=exports(p)
for n in ('UIKit','Foundation','CoreFoundation','CoreGraphics','QuartzCore','OpenGLES','AudioToolbox','AVFoundation','AVFAudio','CoreAudio','CoreMedia','CoreVideo','Metal','GameController','Security','UniformTypeIdentifiers','Accelerate','ImageIO'):
 p=sdk/'System/Library/Frameworks'/f'{n}.framework'/f'{n}.tbd'
 if p.exists():groups[f'/System/Library/Frameworks/{n}.framework/{n}']=exports(p)
assert '_malloc' in groups['/usr/lib/libSystem.B.dylib'] and '_pthread_create' in groups['/usr/lib/libSystem.B.dylib'],'SDK symbol extraction incomplete'
assert '_OBJC_CLASS_$_UIApplication' in groups.get('/System/Library/Frameworks/UIKit.framework/UIKit',set()),'UIKit symbol extraction incomplete'
assert any('_OBJC_CLASS_$_AVAudioSession' in syms for syms in groups.values()),'AVAudioSession symbol extraction incomplete'
assert any('dyld_stub_binder' in syms for syms in groups.values()),'Dynamic linker binder export missing'
out.write_text(json.dumps({k:sorted(v) for k,v in groups.items() if v},indent=1))
print('Catalogued Apple public symbol names:',sum(map(len,groups.values())),'libraries:',len(groups))
