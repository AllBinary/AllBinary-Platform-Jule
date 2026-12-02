#!/usr/bin/env bash

# Checks (and when a C++ compiler is given builds and runs) the Jule files the Jule converter generated. The Jule files
# are the Goose converter's output translated to Jule, so a project is one program like Goose and V: the hand written
# runtime, the Jule sources of the dependencies (META-INF/jule/src of their jars) and this project are copied to one tree
# and JuleProgramGenerator writes prog/main.jule (the main package, one file: class ids, the runtime, every file, method
# dispatchers, field accessors, and a main that runs the static initializer of every class; classes of dependencies
# Maven does not add are reported). julec build -t (transpile only: parse, type check and C++ IR, no C++ compiler) checks
# it: an undefined name, a type or argument count error fails the project. When the flags name a back-end C++ compiler
# (--compiler gcc --compiler-path .../g++.exe) julec then builds it and the program runs (an exception a static
# initializer leaves is reported and reset, as GNU Awk; a crash, panic or timeout fails the project).
# This project's sources are written to <output>/src.
# Arguments: source_dir output_dir object_dir dependency_dir runtime_dir compiler "flags" artifactId fail_on_error
# JULE_EXE in the environment overrides the compiler (julec.exe can move); JULE_NATIVE=0 skips the native build and run.

set -uo pipefail

export PATH="/usr/local/bin:/usr/bin:/bin:$PATH"
export LC_ALL=C

source_dir="$(cygpath -u "$1")"
output_dir="$(cygpath -u "$2")"
object_dir="$(cygpath -u "$3")"
dependency_dir="$(cygpath -u "$4")"
runtime_dir="$(cygpath -u "$5")"
compiler="$(cygpath -u "${JULE_EXE:-$6}")"
read -r -a native_flags <<< "$7"
artifact="$8"
fail_on_error="${9:-true}"
generator="G:/mnt/bc/mydev/work/allbinary_src/JavaAsXmlToLanguageLibraryM/src/main/java/org/allbinary/converter/jule/JuleProgramGenerator.java"

if [ ! -d "$source_dir" ]; then
    echo "No Jule sources: $source_dir"
    exit 0
fi

rm -rf "$output_dir" "$object_dir"
tree="$object_dir/tree"
mkdir -p "$output_dir/src" "$output_dir/modules/$artifact" "$tree"
cp -R "$source_dir/." "$output_dir/src/"
# The sources again under modules/<artifactId>: all dependency jars are unpacked into one folder, so a class two modules
# have (a platform variant and its No*/Null*/None* stub) is only told apart there
cp -R "$source_dir/." "$output_dir/modules/$artifact/"
cp -R "$runtime_dir/." "$tree/"
if [ -d "$dependency_dir/src" ]; then
    cp -R "$dependency_dir/src/." "$tree/"
fi
# A file more dependency modules have: the one of a module that is not a No*/Null*/None* stub, else the one with more
# functions (a superset satisfies code written against the smaller one), as for Goose and V
if [ -d "$dependency_dir/modules" ]; then
    perl -e '
        use strict;
        my ($modules, $target) = @ARGV;
        my %candidates;
        opendir(my $dir, $modules) or exit 0;
        my @names = sort grep { !/^\./ && -d "$modules/$_" } readdir($dir);
        closedir($dir);
        for my $module (@names) {
            my @stack = ("");
            while (@stack) {
                my $relative = shift @stack;
                my $path = $relative eq "" ? "$modules/$module" : "$modules/$module/$relative";
                if (-d $path) {
                    opendir(my $sub, $path) or next;
                    push @stack, map { $relative eq "" ? $_ : "$relative/$_" } grep { !/^\./ } readdir($sub);
                    closedir($sub);
                } elsif ($relative =~ /\.jule$/) {
                    push @{$candidates{$relative}}, $module;
                }
            }
        }
        sub stub { return $_[0] =~ /^(No|Null|None)[A-Z]/ ? 1 : 0; }
        sub members {
            my ($file) = @_;
            open(my $in, "<", $file) or return 0;
            my $count = 0;
            while (my $line = <$in>) { $count++ if $line =~ /^fn /; }
            close($in);
            return $count;
        }
        for my $relative (sort keys %candidates) {
            my @list = @{$candidates{$relative}};
            next if @list < 2;
            my $best = $list[0];
            for my $module (@list[1..$#list]) {
                my ($a, $b) = (stub($best), stub($module));
                if ($a != $b) {
                    $best = $module if $a;
                } elsif (members("$modules/$module/$relative") > members("$modules/$best/$relative")) {
                    $best = $module;
                }
            }
            print "Jule duplicate file $relative: using $best (of @list)\n";
            system("cp", "$modules/$best/$relative", "$target/$relative");
        }
    ' "$dependency_dir/modules" "$tree"
fi
cp -R "$source_dir/." "$tree/"
echo "Jule files: $(find "$source_dir" -type f -name '*.jule' | wc -l)"

# A deep project folder plus a deep package can pass the Windows 260 character path limit, so the program is made in a
# short temporary copy of the tree. The program is the only file of prog (a Jule package is a folder).
short_tree="$(mktemp -d /tmp/juleXXXXXX)"
trap 'rm -rf "$short_tree"' EXIT
cp -R "$tree/." "$short_tree/"
cd "$short_tree" || exit 1
mkdir -p jprog
generated="$(java "$generator" . jprog/main.jule -clinits)" || { echo "$generated"; exit 1; }
echo "$generated" | grep -v 'same name interface'
# The classes the program has, so an optional dependency adder adds only classes no file defines
grep -h -o -E "^// j(class|interface) [A-Za-z0-9_]+" -r --include='*.jule' . | sed 's/^.* //' | sort -u > "$object_dir/defined.txt"
cp jprog/main.jule "$object_dir/"

# julec build -t: parse and type check of the whole program (C++ IR only). Any error fails the project.
output="$("$compiler" build -t jprog 2>&1 | sed 's/\x1b\[[0-9;]*m//g')"
status=$?
problems="$(echo "$output" | grep -E '^error: ')"
echo "$output" | grep -A3 -E '^error: ' | head -200
errors="$(echo "$problems" | grep -c -E '^error: ')"
summary="$(echo "$output" | grep -E '^=== [0-9]+ errors? generated ===')"
if [ -n "$summary" ] && [ "$errors" = "0" ]; then
    errors=1
fi
if [ ! -f dist/ir.cpp ] && [ "$errors" = "0" ]; then
    echo "$output" | tail -20
    echo "Jule check wrote no dist/ir.cpp"
    errors=1
fi
# A class no file of the program defines (an optional dependency of a dependency or a Java library class the runtime
# does not have) or a member the program does not have was stubbed: the project fails, so the dependency is added or the
# converter is fixed
stubbed="$(echo "$generated" | grep -c -E '^Jule (missing class|unresolved):')"
errors=$((errors + stubbed))
run_status=0
# JULE_NATIVE_CACHE (a folder) in the environment: a program whose native build and clinit run already passed (same
# main.jule, compiler and flags, by SHA-256) is not built and run again; julec build -t above always runs. A failed build
# or run is never recorded.
native_key=""
native_cached=""
if [ -n "${JULE_NATIVE_CACHE:-}" ] && [ "$errors" = "0" ] && [ "${#native_flags[@]}" -gt 0 ] && [ "${JULE_NATIVE:-1}" != "0" ]; then
    native_key="$( { sha256sum jprog/main.jule | cut -d' ' -f1; echo "$compiler $7"; } | sha256sum | cut -d' ' -f1)"
    if [ -f "$(cygpath -u "$JULE_NATIVE_CACHE")/$native_key.ok" ]; then
        native_cached=1
        echo "Jule native build and run cached: $native_key"
    fi
fi
if [ "$errors" = "0" ] && [ "${#native_flags[@]}" -gt 0 ] && [ "${JULE_NATIVE:-1}" != "0" ] && [ -z "$native_cached" ]; then
    # The program built by the back-end C++ compiler of the flags (its folder on the PATH for as and ld) with a
    # distinctive executable name in the temporary tree, then run: it sets up the runtime and runs the static initializer
    # of every class
    cxx_dir=""
    for index in "${!native_flags[@]}"; do
        if [ "${native_flags[$index]}" = "--compiler-path" ]; then
            cxx_dir="$(dirname "$(cygpath -u "${native_flags[$((index + 1))]}")")"
        fi
    done
    exe="allbinary_jule_${artifact}_clinits"
    build="$(PATH="$cxx_dir:$PATH" "$compiler" build "${native_flags[@]}" -o "$exe" jprog 2>&1 | sed 's/\x1b\[[0-9;]*m//g')"
    if [ -f "$exe.exe" ] || [ -f "$exe" ]; then
        [ -f "$exe.exe" ] && exe="$exe.exe"
        run="$(timeout 120 "./$exe" 2>&1)"
        run_status=$?
        echo "$run" | tail -5
        [ "$run_status" != "0" ] && echo "Jule run failed: exit $run_status"
    else
        echo "$build" | grep -v -E '^\s*$' | tail -20
        echo "Jule build failed: no executable"
        run_status=1
    fi
    if [ -n "$native_key" ] && [ "$run_status" = "0" ]; then
        mkdir -p "$(cygpath -u "$JULE_NATIVE_CACHE")"
        echo "$artifact" > "$(cygpath -u "$JULE_NATIVE_CACHE")/$native_key.ok"
    fi
fi
if [ "$errors" = "0" ] && [ "$run_status" = "0" ]; then
    echo "Jule compiled: $artifact"
    exit 0
fi
echo "Jule errors: $errors (julec -t exit $status, build and run exit $run_status)"
echo "Jule build failed: $artifact" >&2
if [ "$fail_on_error" = "true" ]; then
    exit 1
fi
exit 0
