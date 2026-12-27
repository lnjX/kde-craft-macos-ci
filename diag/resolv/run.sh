#!/bin/bash
cd "$(dirname "$0")"
for arch in arm64 x86_64; do
    clang -arch $arch -O2 resolv-threads.c -lresolv -o rt-$arch || exit 1
    for variant in "1 160000" "8 20000" "8 20000 init"; do
        ok=0 fail=0
        for i in 1 2 3 4 5; do
            if ./rt-$arch $variant > /dev/null 2> err.txt; then ok=$((ok+1)); else fail=$((fail+1)); last=$(head -c 300 err.txt | tr '\n' ' '); fi
        done
        echo "$arch threads/iterations/init=[$variant]: $ok ok, $fail crashed ${fail:+$last}"
    done
done
