#!/bin/sh
# SPDX-License-Identifier: BSD-2-Clause
#   sh run.sh build OUT    on a Mac (clang): dyldtest, liba.dylib, plugin.dylib, insert.dylib and the signed variants in OUT
#   sh run.sh run OUT      every case; the output is what is compared (Apple's dyld on a Mac and on pearOS, ours on pearOS)
#   DYLD=/usr/lib/dyl2 sh run.sh patch OUT   makes OUT use another dyld (the path in LC_LOAD_DYLINKER, same length), for pearOS
H="$(cd "$(dirname "$0")" && pwd)"; O="$2"
case "$1" in
build)
	mkdir -p "$O"
	cc -w -dynamiclib "$H/a.c" -o "$O/liba.dylib" -install_name @rpath/liba.dylib
	cc -w -dynamiclib "$H/b.c" -o "$O/plugin.dylib" -install_name @rpath/plugin.dylib "$O/liba.dylib"
	cc -w -dynamiclib "$H/i.c" -o "$O/insert.dylib" "$O/liba.dylib"
	cc -w "$H/main.c" -o "$O/dyldtest" "$O/liba.dylib" -rpath @executable_path
	cp "$O/dyldtest" "$O/hardened"; codesign -f -s - -o runtime "$O/hardened"
	cp "$O/dyldtest" "$O/libval"; codesign -f -s - -o library "$O/libval"
	cc -w "$H/main.c" -o "$O/restricted" "$O/liba.dylib" -rpath @executable_path -Wl,-sectcreate,__RESTRICT,__restrict,/dev/null
	cp "$H/run.sh" "$O/"
	;;
patch)
	for b in dyldtest hardened libval restricted; do perl -pi -e "s|/usr/lib/dyld\\x00|$DYLD\\x00|g" "$O/$b"; done
	;;
run)
	cd "$O" || exit 1
	echo "== plain"; ./dyldtest one two; echo "exit $?"
	echo "== DYLD_INSERT_LIBRARIES"; DYLD_INSERT_LIBRARIES=$PWD/insert.dylib ./dyldtest 2>&1 | head -8
	echo "== DYLD_LIBRARY_PATH"; mkdir -p alt; cp liba.dylib alt/; DYLD_LIBRARY_PATH=$PWD/alt DYLD_PRINT_LIBRARIES=1 ./dyldtest 2>&1 | grep -c '/alt/liba.dylib'
	echo "== __RESTRICT"; DYLD_INSERT_LIBRARIES=$PWD/insert.dylib ./restricted 2>&1 | head -8
	echo "== hardened runtime"; DYLD_INSERT_LIBRARIES=$PWD/insert.dylib ./hardened 2>&1 | head -8
	echo "== set-uid"; cp dyldtest suid; chmod 4755 suid; DYLD_INSERT_LIBRARIES=$PWD/insert.dylib ./suid 2>&1 | head -8; rm -f suid
	echo "== missing library at launch"; mv liba.dylib liba.gone; ./dyldtest 2>&1 | grep -oE 'Library not loaded: @rpath/liba.dylib' | head -1; mv liba.gone liba.dylib
	;;
esac
