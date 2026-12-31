#!/bin/bash
set -e
SDK=$(xcrun --sdk iphoneos --show-sdk-path)
clang -arch arm64 -isysroot "$SDK" -miphoneos-version-min=18.0 -dynamiclib -o Engine.dylib -framework Foundation -install_name @rpath/Engine.dylib -x c /dev/null
ls -lh Engine.dylib
