#!/bin/bash
# minimal reproducer: same image (both TUs linked into one executable) and exe + dylib
cd "$(dirname "$0")"
LD=${LD:-}
for opt in -O0 -O2; do
    for vis in "" -fvisibility=hidden; do
        clang++ -std=c++20 $opt $vis -c lib.cpp -o lib.o && clang++ -std=c++20 $opt $vis -c main.cpp -o main.o || exit 1
        clang++ $LD lib.o main.o -o same && echo "same image $opt $vis: $(./same)"
        clang++ $LD -dynamiclib lib.o -o libe.dylib -install_name @rpath/libe.dylib && clang++ $LD main.o -L. -le -Wl,-rpath,. -o split && echo "exe+dylib  $opt $vis: $(./split)"
    done
done
echo "--- typeinfo symbols / initializer (lib.o, main.o) with -O2 -fvisibility=hidden"
for f in lib.o main.o; do nm -m $f | grep "__ZTI1E$"; done
clang++ -std=c++20 -O2 -fvisibility=hidden -S main.cpp -o - | grep -A4 "^__ZTI1E:"
clang++ -std=c++20 -O2 -fvisibility=hidden -S lib.cpp -o - | grep -A4 "^__ZTI1E:"
