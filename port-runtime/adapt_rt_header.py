#!/usr/bin/env python3
"""Produce an iOS-specific runtime header out of the verified upstream source, leaving upstream intact."""
from pathlib import Path
import sys
src=Path(sys.argv[1]);dst=Path(sys.argv[2]);s=src.read_text()
a='#if defined(__vita__) || defined(USM_VPC) || defined(__SWITCH__) || defined(__ANDROID__)'
assert s.count(a)==1
s=s.replace(a,a+' || defined(USM_IOS)')
b='#ifdef __ANDROID__'
assert s.count(b)==2
s=s.replace(b,'#if defined(__ANDROID__) || defined(USM_IOS)')
dst.write_text(s)
