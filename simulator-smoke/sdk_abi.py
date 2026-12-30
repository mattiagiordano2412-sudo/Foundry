#!/usr/bin/env python3
"""Extract exact arm64-ios *public SDK ABI metadata* from real TAPI v4 stubs.
No Apple headers or binaries copied. Selected symbol declarations, target,
install names, versions, flags, and reexport dependencies only.
A generated subset stub is link metadata, not certification or a real device test.
"""
from __future__ import annotations
import argparse,hashlib,json,re,sys
from pathlib import Path
import yaml

TARGET='arm64-ios'
BASE_NAMES=['/usr/lib/libSystem.B.dylib','/usr/lib/libobjc.A.dylib','/usr/lib/libz.1.dylib']
FRAMEWORKS=['UIKit','Foundation','CoreFoundation','CoreGraphics','QuartzCore','OpenGLES','AudioToolbox','AVFoundation','AVFAudio','CoreAudio','CoreMedia','CoreVideo','Metal','GameController','Security','UniformTypeIdentifiers','Accelerate','ImageIO']
ROOT_KEYS={'tbd-version','targets','install-name','current-version','compatibility-version','swift-abi-version','flags','parent-umbrella','allowable-clients','reexported-libraries','exports','reexports','undefineds','objc-constraint'}
SYMBOL_FIELDS={'symbols','weak-symbols','thread-local-symbols','objc-classes','objc-ivars','objc-eh-types'}
class Loader(yaml.SafeLoader):pass
Loader.add_constructor('!tapi-tbd',lambda loader,node:loader.construct_mapping(node,deep=True))
class Dumper(yaml.SafeDumper):pass
class Tbd(dict):pass
Dumper.add_representer(Tbd,lambda dumper,data:dumper.represent_mapping('!tapi-tbd',data))
# Keep ABI versions as exact strings where YAML would otherwise parse e.g. 1.10 as 1.1.
Loader.yaml_implicit_resolvers={k:[(tag,rx) for tag,rx in v if tag!='tag:yaml.org,2002:float'] for k,v in Loader.yaml_implicit_resolvers.items()}
def need(x,msg):
    if not x:raise ValueError(msg)
def sym_names(field,value):
    if field=='objc-classes':return {'_OBJC_CLASS_$_'+value,'_OBJC_METACLASS_$_'+value}
    if field=='objc-ivars':return {'_OBJC_IVAR_$_'+value}
    if field=='objc-eh-types':return {'_OBJC_EHTYPE_$_'+value}
    return {value}
def read_tbd(path):
    raw=path.read_bytes()
    # Do not silently misread an unfamiliar SDK ABI format.
    docs=list(yaml.load_all(raw,Loader=Loader))
    for doc in docs:
        need(isinstance(doc,dict) and doc.get('tbd-version')==4,'unsupported non-v4 TAPI stub: '+path.name)
        need(not (set(doc)-ROOT_KEYS),'unrecognized TAPI v4 field(s): '+str(set(doc)-ROOT_KEYS))
        need(isinstance(doc.get('install-name'),str) and doc['install-name'].startswith('/'),'missing install name')
        need(isinstance(doc.get('targets'),list),'missing or invalid target metadata')
        yield doc,hashlib.sha256(raw).hexdigest()
def arch_group(groups):
    need(isinstance(groups,list),'invalid TAPI group')
    for g in groups:
        need(isinstance(g,dict) and isinstance(g.get('targets'),list),'invalid group targets')
        if TARGET in g['targets']:
            yield {**g,'targets':[TARGET]}
def subset(doc,required,full=False):
    d={k:v for k,v in doc.items() if k not in ('targets','exports','reexports','undefineds','reexported-libraries','allowable-clients','parent-umbrella')}
    d['targets']=[TARGET]
    exported=set();deps=[]
    for field in ('exports','reexports','undefineds'):
        final=[]
        for g in arch_group(doc.get(field,[])):
            need(not(set(g)-SYMBOL_FIELDS-{'targets'}),'unsupported symbol group')
            clean={'targets':[TARGET]}
            for key,vals in g.items():
                if key=='targets':continue
                need(isinstance(vals,list) and all(isinstance(v,str) for v in vals),'nonstring ABI symbol')
                keep=[v for v in vals if full or sym_names(key,v)&required]
                if keep:
                    clean[key]=keep
                    if field!='undefineds':
                        for v in keep:exported|=sym_names(key,v)
            if len(clean)>1:final.append(clean)
        if final:d[field]=final
    for field,key in (('reexported-libraries','libraries'),('allowable-clients','clients'),('parent-umbrella','umbrella')):
        if field not in doc:continue
        groups=[]
        for g in arch_group(doc[field]):
            need(set(g)=={'targets',key},'unexpected dependency metadata')
            groups.append(g)
            if field=='reexported-libraries':
                need(isinstance(g[key],list) and all(isinstance(v,str) and v.startswith('/') for v in g[key]),'invalid reexport install name')
                deps.extend(g[key])
        if groups:d[field]=groups
    return d,exported,deps
def required_from(paths):
    result=set()
    for path in paths:
        t=path.read_text()
        # nm -u produces one unresolved symbol per line and object headers.
        for line in t.splitlines():
            s=line.strip().split()
            if s and re.fullmatch(r'(?:_[^\s:]+(?::[^\s]*)*|dyld_stub_binder)',s[-1]):
                result.add(s[-1])
    if any(s.startswith('_objc_msgSend$') for s in result):result.add('_objc_msgSend')
    return result
def extract(sdk,root_names,required,full_names):
    sdk=sdk.resolve()
    need(sdk.is_dir(),'SDK directory absent')
    docs={}
    # Resolve exact install-name candidate using SDK's real filesystem aliases;
    # if one .tbd houses multiple documents index each real install name.
    def lookup(name):
        if name in docs:return docs[name]
        relative=name.lstrip('/')
        base=sdk/relative
        candidates=[Path(str(base)+'.tbd'),base.with_suffix('.tbd')]
        if base.suffix=='.dylib':candidates.append(base.with_suffix('').with_suffix('.tbd'))
        for p in candidates:
            if not p.is_file():continue
            resolved=p.resolve()
            need(resolved.is_relative_to(sdk),'SDK alias outside SDK')
            for doc,digest in read_tbd(resolved):
                key=doc['install-name']
                if TARGET not in doc['targets']:continue
                if key in docs:need(docs[key][0]==doc,'conflicting SDK install-name metadata')
                docs[key]=(doc,digest,str(resolved.relative_to(sdk)))
            if name in docs:return docs[name]
        raise ValueError('missing exact SDK install name or target: '+name)
    done={};exports=set();todo=list(dict.fromkeys(root_names))
    while todo:
        name=todo.pop(0)
        if name in done:continue
        doc,digest,source=lookup(name)
        d,s,deps=subset(doc,required,full=name in full_names)
        done[name]={'source':source,'sdk_stub_sha256':digest,'abi':d}
        exports|=s;todo.extend(x for x in deps if x not in done)
    matched=required&exports
    unresolved=sorted(required-exports)
    synth=sorted(s for s in unresolved if s.startswith('_objc_msgSend$') and '_objc_msgSend' in exports)
    return {'scope':'Exact target-specific ABI metadata subset from actual SDK TAPI v4; not Apple headers/binaries or an actual link','target':TARGET,'libraries':done,'selected_export_count':len(exports),'matched_required':sorted(matched),'unmatched_required':sorted(set(unresolved)-set(synth)),'objc_linker_synthesized':synth}
def emit(metadata,out):
    need(metadata['target']==TARGET,'wrong ABI target')
    out.mkdir(parents=True,exist_ok=False)
    for name,row in metadata['libraries'].items():
        doc=row['abi']
        need(doc['install-name']==name and doc['targets']==[TARGET],'metadata mismatch')
        rel=Path(name.lstrip('/'));need(name.startswith('/') and '..' not in rel.parts,'unsafe install path')
        dest=out/(str(rel)[:-6]+'.tbd' if str(rel).endswith('.dylib') else str(rel)+'.tbd')
        dest.parent.mkdir(parents=True,exist_ok=True)
        dest.write_text(yaml.dump(Tbd(doc),Dumper=Dumper,explicit_start=True,explicit_end=True,sort_keys=False,default_flow_style=None,width=120))
    # ld64 requests -lSystem, -lobjc, -lz by unversioned aliases. Alias only
    # conventional public roots whose exact install-name metadata was retained.
    for name,alias in zip(BASE_NAMES,['libSystem.tbd','libobjc.tbd','libz.tbd']):
        if name in metadata['libraries']:
            actual=out/(name.lstrip('/')[:-6]+'.tbd');a=out/'usr/lib'/alias
            if not a.exists():a.symlink_to(actual.name)
def main():
    p=argparse.ArgumentParser(description=__doc__);sub=p.add_subparsers(dest='cmd',required=True)
    e=sub.add_parser('extract');e.add_argument('--sdk',type=Path,required=True);e.add_argument('--nm',type=Path,action='append',default=[]);e.add_argument('--library',action='append',default=[]);e.add_argument('--full-library',action='append',default=[]);e.add_argument('--out',type=Path,required=True)
    f=sub.add_parser('emit');f.add_argument('--metadata',type=Path,required=True);f.add_argument('--out',type=Path,required=True)
    a=p.parse_args()
    try:
        if a.cmd=='extract':
            roots=a.library or BASE_NAMES+[f'/System/Library/Frameworks/{x}.framework/{x}' for x in FRAMEWORKS]
            req=required_from(a.nm);need(req or a.full_library,'provide public undefined symbol log or full explicit library')
            meta=extract(a.sdk,roots,req,set(a.full_library));a.out.write_text(json.dumps(meta,indent=2)+'\n')
            print('SDK ABI metadata:',len(meta['libraries']),'libraries,',meta['selected_export_count'],'selected exact exports,',len(meta['unmatched_required']),'unmatched (may be project/AOT symbols)')
        else:emit(json.loads(a.metadata.read_text()),a.out)
    except (ValueError,OSError,yaml.YAMLError) as exc:raise SystemExit('FAIL CLOSED: '+str(exc))
if __name__=='__main__':main()
