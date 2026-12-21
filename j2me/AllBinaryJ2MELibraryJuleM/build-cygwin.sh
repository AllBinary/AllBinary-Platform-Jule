#!/usr/bin/env bash

# Own converter and runtime (2026-12): the Jule files come from the Jule converter's own XSL (converter/jule) and the
# runtime class files in workjule J2SEForJuleLibraryJuleM are Jule source.
# A project is one program like Goose and V: the hand written runtime, the Jule sources of the dependencies
# (META-INF/jule/src of their jars) and this project are copied to one tree and JuleProgramGenerator writes jprog/main.jule
# (the main package, one file: class ids, the runtime, every file, method dispatchers, field accessors, and a main that runs
# the static initializer of every class). A class no file defines or a member the program does not have fails the project.
# Run check (Jule integration s1, 2026-12-20, the Umka/Zsh/C3/Teal standard): julec builds the program with the back-end C++
# compiler (any error line, a non-zero julec exit or no executable fails), then the program ALWAYS runs (no flag turns the
# run off, nothing is cached) with a random key of this build: main runs every static initializer, prints a reset line
# "Jule static initializer X__clinit left exception E" for each Java throwable one leaves, then
# "Jule static initializers key: <key>" and "Jule static initializers run: N (K left an exception)". The run must exit 0
# within JULE_RUN_TIMEOUT seconds (default 600) and its last two non-empty stdout lines (CR stripped) must be exactly the key
# line and the count line, with N the generator's count and K the number of reset lines; anything else (crash, panic,
# nonzero exit, exit inside an initializer, timeout, missing or fake lines) fails the project.
# Back end (Jule integration s3): clang (zig c++, MinGW target), the default back end of Jule. Java evaluates operands and
# arguments left to right; Jule leaves the order to the C++ compiler: g++ goes right to left (SWT Path
# moveTo(points[j++], points[j++]) got y, x), clang left to right (probes: llmtools.jule.JuleOrderProbe and
# llmtools.systemverilog.SemanticsProbe). julec -t writes dist/ir.cpp with its type check, then zig c++ builds it with the
# options julec names in the file ("Recommended Compile Command"). A --compiler gcc flag fails the project.
# Limits (Jule integration s2): julec -t and the clang build each have JULE_BUILD_TIMEOUT seconds (default 2700); a memory guard
# (PowerShell, every 2 s) watches every process whose command line names this build's executable (julec, zig with
# its clang and lld children: the C++ file has the name of the executable, and the run) and stops them all when one passes JULE_MEM_LIMIT_MB (default 3700) of working set or private
# memory. A build timeout, a guard stop, a guard that does not start or ends early fails the project; on exit the guard
# stops whatever such process is left (a timed out build). A program over the generator's line limit (the
# swt program: one C++ translation unit passes 4 GB with g++) is type checked whole by julec -t and built and run pruned (below).
# This project's sources are written to <output>/src.
# Arguments: source_dir output_dir object_dir dependency_dir runtime_dir compiler "flags" artifactId fail_on_error
# JULE_EXE in the environment overrides the compiler (julec.exe can move). The flags name the back end
# (--compiler clang --compiler-path .../zig.exe); without them the zig.exe below is used. MinGW gives libsynchronization.a.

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

failed() {
    echo "Jule build failures: $1"
    echo "Jule build failed: $artifact" >&2
    if [ "$fail_on_error" = "true" ]; then
        exit 1
    fi
    exit 0
}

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
# short temporary copy of the tree. The program is the only file of jprog (a Jule package is a folder).
short_tree="$(mktemp -d /tmp/juleXXXXXX)"
guard_pid=
guard_dir="$object_dir/guard"
# Stops the memory guard; it first stops any process of this build that is still running
stop_guard() {
    if [ -n "$guard_pid" ]; then
        echo "sweep" > "$guard_dir/stop"
        for wait_index in $(seq 1 60); do
            kill -0 "$guard_pid" 2>/dev/null || break
            sleep 0.5
        done
        kill "$guard_pid" 2>/dev/null
        guard_pid=
    fi
}
trap 'stop_guard; rm -rf "$short_tree"' EXIT
cp -R "$tree/." "$short_tree/"
cd "$short_tree" || exit 1
mkdir -p jprog
generated="$(java "$generator" . jprog/main.jule -clinits)" || { echo "$generated"; failed "JuleProgramGenerator failed"; }
generated="${generated//$'\r'/}"
echo "$generated" | grep -v 'same name interface'
# The classes the program has, so an optional dependency adder adds only classes no file defines
grep -h -o -E "^// j(class|interface) [A-Za-z0-9_]+" -r --include='*.jule' . | while read -r a b c; do echo "$c"; done | sort -u > "$object_dir/defined.txt"
cp jprog/main.jule "$object_dir/"
expected="$(echo "$generated" | grep -E '^Jule static initializers: [0-9]+$' | tail -1)"
expected="${expected##* }"
[ -n "$expected" ] || failed "no 'Jule static initializers: N' line from the generator"
# A class no file of the program defines (an optional dependency of a dependency or a Java library class the runtime does
# not have) or a member the program does not have was stubbed: the project fails, so the dependency is added or the
# converter/runtime is fixed
stubbed="$(echo "$generated" | grep -c -E '^Jule (missing class|unresolved):')"
[ "$stubbed" = "0" ] || failed "$stubbed missing classes or unresolved members"

# The back end: zig.exe (--compiler-path of the flags, else the installed one)
cxx="C:/ProgramData/chocolatey/lib/zig/tools/zig-x86_64-windows-0.17.0/zig.exe"
for index in "${!native_flags[@]}"; do
    if [ "${native_flags[$index]}" = "--compiler-path" ]; then
        cxx="${native_flags[$((index + 1))]}"
    fi
    [ "${native_flags[$index]}" = "gcc" ] && failed "--compiler gcc: g++ evaluates arguments right to left (Java: left to right), use clang"
done
cxx="$(cygpath -u "$cxx")"
[ -f "$cxx" ] || failed "no zig.exe at $cxx"
sync_library="C:/AIOGnuCOBOL/mingw64/x86_64-w64-mingw32/lib/libsynchronization.a"
[ -f "$(cygpath -u "$sync_library")" ] || failed "no $sync_library"
exe="allbinary_jule_${artifact}_clinits"

# The memory guard (see the top): started before julec, alive until the end of the run
mem_limit_mb="${JULE_MEM_LIMIT_MB:-3700}"
build_timeout="${JULE_BUILD_TIMEOUT:-2700}"
mkdir -p "$guard_dir"
printf '%s\n' \
    'param([string]$Name, [int64]$LimitMB, [string]$Dir)' \
    '$limit = $LimitMB * 1MB' \
    '$stop = Join-Path $Dir "stop"' \
    '$over = Join-Path $Dir "over.txt"' \
    '$me = $PID' \
    '$parent = (Get-CimInstance Win32_Process -Filter "ProcessId=$me").ParentProcessId' \
    'function Get-BuildProcess { @(Get-CimInstance Win32_Process | Where-Object { $_.CommandLine -and $_.CommandLine.Contains($Name) -and $_.ProcessId -ne $me -and $_.ProcessId -ne $parent -and $_.Name -ne "powershell.exe" -and $_.Name -ne "bash.exe" }) }' \
    'Set-Content (Join-Path $Dir "started") $me' \
    'while (-not (Test-Path $stop)) {' \
    '    $procs = Get-BuildProcess' \
    '    $big = @($procs | Where-Object { $_.WorkingSetSize -gt $limit -or [int64]$_.PrivatePageCount -gt $limit })' \
    '    if ($big.Count -gt 0) {' \
    '        foreach ($p in $big) { Add-Content $over ("memory guard: " + $p.Name + " pid " + $p.ProcessId + " working set " + [math]::Floor($p.WorkingSetSize / 1MB) + " MB, private " + [math]::Floor([int64]$p.PrivatePageCount / 1MB) + " MB, limit " + $LimitMB + " MB") }' \
    '        foreach ($p in $procs) { Stop-Process -Id $p.ProcessId -Force -ErrorAction SilentlyContinue }' \
    '    }' \
    '    Start-Sleep -Seconds 2' \
    '}' \
    'foreach ($p in (Get-BuildProcess)) { Add-Content (Join-Path $Dir "swept.txt") ($p.Name + " " + $p.ProcessId); Stop-Process -Id $p.ProcessId -Force -ErrorAction SilentlyContinue }' \
    > "$guard_dir/guard.ps1"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$(cygpath -w "$guard_dir/guard.ps1")" -Name "$exe" -LimitMB "$mem_limit_mb" -Dir "$(cygpath -w "$guard_dir")" > "$guard_dir/guard.out" 2>&1 < /dev/null &
guard_pid=$!
for wait_index in $(seq 1 120); do
    [ -f "$guard_dir/started" ] && break
    sleep 0.5
done
[ -f "$guard_dir/started" ] || { cat "$guard_dir/guard.out"; failed "the memory guard did not start"; }
# Fails the project when the guard stopped a process or is not running any more
check_guard() {
    if [ -f "$guard_dir/over.txt" ]; then
        cat "$guard_dir/over.txt"
        failed "memory guard stopped the $1 (over $mem_limit_mb MB)"
    fi
    kill -0 "$guard_pid" 2>/dev/null || { cat "$guard_dir/guard.out"; failed "the memory guard ended during the $1"; }
}

# One julec step (julec parses and type checks every function of the package, called or not, writes C++; not
# compiled here: -t): any error line, a reported error count, a nonzero exit, a timeout or a guard stop fails the project
julec_step() {
    local label="$1"
    shift
    timeout -k 10 "$build_timeout" "$compiler" build "$@" > build.out 2>&1
    build_status=$?
    perl -pe 's/\x1b\[[0-9;]*m//g; s/\r//g' build.out > build.txt
    check_guard "$label"
    if [ "$build_status" = "124" ] || [ "$build_status" = "137" ]; then
        grep -v -E '^[[:space:]]*$' build.txt | tail -20
        failed "julec $label timeout (${build_timeout} s, exit $build_status)"
    fi
    if grep -q -E '^error: ' build.txt; then
        grep -A3 -E '^error: ' build.txt | head -200
        failed "julec error in the $label ($(grep -c -E '^error: ' build.txt) error lines, exit $build_status)"
    fi
    if grep -q -E '^=== [0-9]+ errors? generated ===' build.txt; then
        tail -20 build.txt
        failed "julec reported errors in the $label (exit $build_status)"
    fi
    if [ "$build_status" != "0" ]; then
        grep -v -E '^[[:space:]]*$' build.txt | tail -20
        failed "julec $label exit $build_status"
    fi
}
# A program over the generator's line limit also comes pruned (jprune: only the functions the static initializer run can
# reach, BQN s2 precedent): julec then type checks the FULL program first (-t: C++ written, not compiled) and the native
# build and run use the pruned one. The findings above are always those of the full program.
build_package=jprog
if echo "$generated" | grep -q -E '^Jule pruned program: '; then
    [ -f jprune/main.jule ] || failed "the generator reported a pruned program but wrote no jprune/main.jule"
    julec_step "type check of the full program" -t --compiler clang -o "$exe" jprog
    echo "Jule full program type checked: $artifact"
    build_package=jprune
fi
julec_step "build" -t --compiler clang -o "$exe" "$build_package"
[ -s dist/ir.cpp ] || failed "julec -t wrote no dist/ir.cpp"
mv dist/ir.cpp "$exe.cpp"
# The C++ build; the caches of zig stay in the temporary folder of this machine (its own libc++ and MinGW runtime objects)
zig_cache="$(cygpath -m "${JULE_ZIG_CACHE:-/tmp/allbinary_jule_zig}")"
ZIG_GLOBAL_CACHE_DIR="$zig_cache" ZIG_LOCAL_CACHE_DIR="$zig_cache" timeout -k 10 "$build_timeout" "$cxx" c++ -target x86_64-windows-gnu -Wno-everything --std=c++20 -fwrapv -fno-fast-math -O0 -fno-strict-aliasing -fno-sanitize=undefined -Wa,-mbig-obj -o "$exe.exe" "$exe.cpp" "$sync_library" -lws2_32 -lshell32 -liphlpapi > cxx.out 2>&1
build_status=$?
check_guard "C++ build"
if [ "$build_status" != "0" ]; then
    tr -d "\r" < cxx.out | tail -20
    failed "C++ build exit $build_status (124 = timeout)"
fi
[ -f "$exe.exe" ] && exe="$exe.exe"
if [ ! -f "$exe" ]; then
    grep -v -E '^[[:space:]]*$' build.txt | tail -20
    failed "the C++ build wrote no executable"
fi

# The run: every static initializer with this build's key
key="$(od -An -tx1 -N12 /dev/urandom | tr -d ' \n')"
[ "${#key}" = "24" ] || failed "no random key"
timeout -k 10 "${JULE_RUN_TIMEOUT:-600}" "./$exe" "$key" > run.out 2> run.err
run_status=$?
tr -d '\r' < run.out > run.txt
lines="$(grep -c -E '^Jule static initializer [A-Za-z0-9_]+ left exception ' run.txt)"
# Every reset line (K of the count line = the reset lines in the build log), then the program's last lines (the key and
# count lines are the last two)
grep -E '^Jule static initializer [A-Za-z0-9_]+ left exception ' run.txt
grep -v -E '^Jule static initializer [A-Za-z0-9_]+ left exception ' run.txt | tail -6
head -c 2000 run.err
check_guard "run"
[ "$run_status" = "0" ] || failed "run exit $run_status (124 = timeout)"
last="$(grep -v -E '^[[:space:]]*$' run.txt | tail -2)"
keyline="$(echo "$last" | head -1)"
countline="$(echo "$last" | tail -1)"
[ "$keyline" = "Jule static initializers key: $key" ] || failed "the line before the count line is not this build's key line"
[ "$countline" = "Jule static initializers run: $expected ($lines left an exception)" ] || failed "count line '$countline' is not 'Jule static initializers run: $expected ($lines left an exception)'"
echo "Jule run checked: $artifact key line ok, $lines left an exception"
echo "Jule compiled: $artifact"
exit 0
