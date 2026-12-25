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
# A file more dependency modules have (a platform variant and its No*/Null*/None* stub, the J2MEForJ2ME/J2SEForJ2ME/TempBase
# copies of J2MEUtil ...): the copy of the module that comes first in the Java class path, like Java, where the first class
# path entry that has the class wins (Jule integration s9; the old rule - not a stub, else more functions, else alphabet -
# gave wrong values, e.g. J2MEUtil.isJ2ME true where Java has TempBase's false). The Jule poms are not mirrors of the Java
# poms (they add the dependencies a whole program needs, LogJ2MEJavaLibraryJule lacks J2MEExceptionLibrary ...), so the rank
# is the JAVA module's class path: java-classpath-order.txt next to the pom (Java artifactIds in Java class path order,
# written by LLMTools jule.JuleJavaClasspathOrderWriter from mvn dependency:build-classpath on the Java module); a Java
# artifact names the dependency module <artifactId>Jule or <artifactId>-for-polyglotJule (case-insensitive). A module the Java class path
# lacks ranks after those (a candidate with a Java rank always wins); when NO candidate is on the Java class path (a
# language-only duplicate: Java gives no answer) the superset copy is taken (the old rule: not a No/Null/None stub, else
# more functions; logged "language-only: superset rule"; decision B 12-23). The Jule pom's Maven order (dependency:build-classpath, target/jule-classpath.txt, VB/Zsh precedent;
# an entry's module is the dependency module whose artifactId names the jar, or for a reactor classes folder the folder under
# its META-INF/jule/modules). Duplicate report (in the build log): one line per duplicate file with every candidate's rank
# (java#N / jule#N) and the old rule's choice, then a count line. No fallback: a duplicate with no Java order file, or with a
# module in neither class path, fails the project.
# Jule s11 (coordinator 12-24): a module with no Java pom has the marked order file "# no Java counterpart" (every duplicate
# language-only, logged "language-only: no Java module"); a NoSuchMethodError stub is never made for a method or static field
# (C__m_ / C__s_ / C__sget_ / C__sset_) that the chosen copy inherits from a superclass of the assembled tree (logged "Jule
# duplicate stub skipped (inherited)"; constructors keep their stubs); a "Jule duplicate stubs:" coverage line per module.
classpath_file="$(dirname "$object_dir")/jule-classpath.txt"
# The pom folder: the object folder is <basedir>/target/jule-objects (some poms take their sources from a sibling
# ...Jule/src/main/java folder, so the source folder does not name it); a probe's object folder sits in the module folder
object_parent="$(dirname "$object_dir")"
if [ "$(basename "$object_parent")" = "target" ]; then
    module_dir="$(dirname "$object_parent")"
else
    module_dir="$object_parent"
fi
java_order_file="$module_dir/java-classpath-order.txt"
classpath_entries="$object_dir/classpath_entries.txt"
: > "$classpath_entries"
if [ -f "$classpath_file" ]; then
    tr ';' '\n' < "$classpath_file" | tr -d '\r' | grep -v -E '^[[:space:]]*$' > "$object_dir/classpath_windows.txt"
    if [ -s "$object_dir/classpath_windows.txt" ]; then
        cygpath -u -f "$object_dir/classpath_windows.txt" > "$classpath_entries" || failed "cygpath of the class path file $classpath_file"
    fi
else
    echo "Jule class path file: none ($classpath_file)"
fi
if [ -d "$dependency_dir/modules" ]; then
    perl -e '
        use strict;
        my ($modules, $target, $entries, $javaorder) = @ARGV;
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
        # The old rule, only for the report
        sub oldrule {
            my ($relative, @list) = @_;
            my $best = $list[0];
            for my $module (@list[1..$#list]) {
                my ($a, $b) = (stub($best), stub($module));
                if ($a != $b) {
                    $best = $module if $a;
                } elsif (members("$modules/$module/$relative") > members("$modules/$best/$relative")) {
                    $best = $module;
                }
            }
            return $best;
        }
        # Class path rank of each dependency module (first entry that names it)
        my %rank;
        my @order;
        if (open(my $in, "<", $entries)) {
            while (my $entry = <$in>) {
                $entry =~ s/[\r\n]+$//;
                next if $entry eq "";
                my @found;
                if (-d "$entry/META-INF/jule/modules") {
                    opendir(my $sub, "$entry/META-INF/jule/modules") or next;
                    @found = sort grep { !/^\./ && -d "$entry/META-INF/jule/modules/$_" } readdir($sub);
                    closedir($sub);
                } else {
                    my $base = $entry;
                    $base =~ s{.*/}{};
                    my $best = "";
                    for my $name (@names) {
                        $best = $name if index($base, "$name-") == 0 && length($name) > length($best);
                    }
                    @found = ($best) if $best ne "";
                }
                for my $name (@found) {
                    next if exists $rank{$name};
                    $rank{$name} = scalar(@order);
                    push @order, $name;
                }
            }
            close($in);
        }
        # Java class path rank of each dependency module (first Java artifact that names it)
        my %javarank;
        my @javaorder;
        my $havejava = 0;
        # s9 coverage audit: names are matched case-insensitively (Java BasePreLoaderJavaLibrary = Jule
        # BasePreloaderJavaLibraryJule); the Java artifacts that name no dependency module are counted in the report
        my %known = map { lc($_) => $_ } @names;
        my ($javalines, $javamapped) = (0, 0);
        # Jule s11 (coordinator decision a, 12-24): a module with no Java counterpart (no Java pom: PolyglotOnlyJavaLibrary)
        # has an order file "# no Java counterpart" written by JuleJavaClasspathOrderWriter: Java gives no answer for any of
        # its duplicates, so every one is language-only (superset rule), logged "language-only: no Java module". A missing
        # file in any other case still fails. Other lines starting with # are comments.
        my $nojavamodule = 0;
        if (open(my $in, "<", $javaorder)) {
            $havejava = 1;
            while (my $line = <$in>) {
                $line =~ s/[\r\n]+$//;
                if ($line =~ /^#/) {
                    $nojavamodule = 1 if $line =~ /^# no Java counterpart\s*$/;
                    next;
                }
                $line =~ s/\s.*//;
                next if $line eq "";
                $javalines++;
                my $hit = 0;
                for my $key (lc($line . "Jule"), lc($line . "-for-polyglotJule")) {
                    next if !exists $known{$key};
                    $hit = 1;
                    my $name = $known{$key};
                    next if exists $javarank{$name};
                    $javarank{$name} = scalar(@javaorder);
                    push @javaorder, $name;
                }
                $javamapped++ if $hit;
            }
            close($in);
            if ($nojavamodule && $javalines > 0) {
                print "Jule java class path order: marked no Java counterpart but lists $javalines artifacts\n";
                exit 6;
            }
            print "Jule java class path order: " . ($nojavamodule ? "no Java counterpart (marked order file), " : "") . "$javalines artifacts, $javamapped name a dependency module, " . ($javalines - $javamapped) . " name none (no Jule module of that artifact in this program)\n";
        }
        my ($duplicates, $changed, $missing, $byjava, $bysuperset, $stubs) = (0, 0, 0, 0, 0, 0);
        # s11: duplicates of a module with no Java counterpart; stub candidates are decided after every choice is copied
        # (a superclass file may itself be a duplicate), skipped ones counted
        my ($bynojava, $inherited, $stubcandidates) = (0, 0, 0);
        my @pending;
        for my $relative (sort keys %candidates) {
            my @list = @{$candidates{$relative}};
            next if @list < 2;
            $duplicates++;
            if ($duplicates == 1) {
                print "Jule java class path modules (java order): @javaorder\n";
                print "Jule class path modules (maven order): @order\n";
            }
            my $old = oldrule($relative, @list);
            if (!$havejava) {
                $missing++;
                print "Jule duplicate file $relative: NO JAVA CLASS PATH ORDER FILE (of @list; old rule: $old)\n";
                next;
            }
            my %key;
            my @label;
            my @off;
            for my $module (@list) {
                if (exists $javarank{$module}) {
                    $key{$module} = $javarank{$module};
                    push @label, "$module=java#$javarank{$module}";
                } elsif (exists $rank{$module}) {
                    $key{$module} = 1000000 + $rank{$module};
                    push @label, "$module=jule#$rank{$module}";
                } else {
                    push @off, $module;
                }
            }
            if (@off) {
                $missing++;
                print "Jule duplicate file $relative: NOT ON THE CLASS PATH: @off (of @list; old rule: $old)\n";
                next;
            }
            my @sorted = sort { $key{$a} <=> $key{$b} } @list;
            my $best = $sorted[0];
            my $how = "";
            if ($nojavamodule) {
                # s11 decision a: no Java module, every duplicate is language-only (the superset copy)
                $best = $old;
                $how = "language-only: no Java module; ";
                $bynojava++;
            } elsif (exists $javarank{$best}) {
                $byjava++;
            } else {
                # Language-only (coordinator decision B, s9): the Java class path has none of the modules, so Java gives no
                # answer; the code that needs the class (FullTouchButton) depends on the full copy in Java: take the superset
                # copy (the old rule: not a No/Null/None stub, else more functions)
                $best = $old;
                $how = "language-only: superset rule; ";
                $bysuperset++;
            }
            my $mark = "";
            if ($best ne $old) {
                $changed++;
                $mark = ", CHANGED";
            }
            my %labels = map { (split /=/)[0] => $_ } @label;
            print "Jule duplicate file $relative: using $best (${how}order: " . join(" ", map { $labels{$_} } @sorted) . "; old rule: $old$mark)\n";
            system("cp", "$modules/$best/$relative", "$target/$relative") == 0 or exit 4;
            # A function another copy has and the chosen one lacks (a module only the Jule pom adds may call it): a stub that
            # throws java.lang.NoSuchMethodError when called, as Java links lazily and fails only at the call
            my %have;
            my $class = "";
            open(my $chosen, "<", "$target/$relative") or exit 4;
            while (my $line = <$chosen>) {
                $line =~ s/\r?\n$//;
                $have{$1} = 1 if $line =~ /^fn\s+([A-Za-z0-9_]+)\s*\(/;
                $class = $1 if $class eq "" && $line =~ m{^// j(?:class|interface) ([A-Za-z0-9_]+)};
            }
            close($chosen);
            for my $module (grep { $_ ne $best } @sorted) {
                open(my $other, "<", "$modules/$module/$relative") or exit 4;
                while (my $line = <$other>) {
                    $line =~ s/\r?\n$//;
                    next unless $line =~ /^fn\s+([A-Za-z0-9_]+)\s*\((.*)\)\s*(?::\s*(.+?))?\s*\{\s*$/;
                    my ($name, $params, $type) = ($1, $2, defined($3) ? $3 : "");
                    next if $have{$name}++;
                    $stubcandidates++;
                    push @pending, [$relative, $name, $params, $type, $module, $class];
                }
                close($other);
            }
        }
        # Jule s11 (coordinator decision b, 12-24): no stub for a method or static field the chosen copy INHERITS. Java calls
        # the superclass member there (the s9 stub threw NoSuchMethodError instead: ABStringComponent.setForegroundBasicColor,
        # NullCanvas.getWidth/getHeight, ABCustomItem); the program generator forwards C__m_x / C__s_x / C__sget_x /
        # C__sset_x to the superclass when C does not define it. The superclass chain is read from the "// jclass C extends S"
        # markers of the assembled tree (runtime + every dependency module with the chosen copies + the own sources of the module),
        # and a superclass defines the member when one of its files has "fn S__<same member>(" (same name, arity and type
        # hint: a different overload is a different Java method). Constructors (init_/new_) and other members are not
        # inherited: their stubs stay.
        my (%supers, %files);
        if (@pending) {
            my $own = $ARGV[4];
            my %byrelative;
            for my $root ($target, $own) {
                next if !defined($root) || $root eq "" || !-d $root;
                my @stack = ("");
                while (@stack) {
                    my $relative = shift @stack;
                    my $path = $relative eq "" ? $root : "$root/$relative";
                    if (-d $path) {
                        opendir(my $sub, $path) or next;
                        push @stack, map { $relative eq "" ? $_ : "$relative/$_" } grep { !/^\./ } readdir($sub);
                        closedir($sub);
                    } elsif ($relative =~ /\.jule$/) {
                        # the module own sources are copied over the tree later: they win for the same relative path
                        $byrelative{$relative} = $path;
                    }
                }
            }
            for my $path (values %byrelative) {
                open(my $in, "<", $path) or next;
                while (my $line = <$in>) {
                    if ($line =~ m{^// jclass ([A-Za-z0-9_]+) extends ([A-Za-z0-9_]+)}) {
                        $supers{$1} = $2 if !exists $supers{$1};
                        push @{$files{$1}}, $path;
                    } elsif ($line =~ m{^// j(?:class|interface) ([A-Za-z0-9_]+)}) {
                        push @{$files{$1}}, $path;
                    }
                }
                close($in);
            }
        }
        my %definecache;
        sub defines {
            my ($path, $fn) = @_;
            my $key = "$path\t$fn";
            return $definecache{$key} if exists $definecache{$key};
            my $hit = 0;
            if (open(my $in, "<", $path)) {
                while (my $line = <$in>) {
                    if ($line =~ /^fn\s+\Q$fn\E\s*\(/) { $hit = 1; last; }
                }
                close($in);
            }
            return $definecache{$key} = $hit;
        }
        my %stubtext;
        for my $entry (@pending) {
            my ($relative, $name, $params, $type, $module, $class) = @$entry;
            my $from = "";
            if ($name =~ /^([A-Za-z0-9_]+?)__((?:m|s|sget|sset)_[A-Za-z0-9_]+)$/) {
                my ($owner, $member) = ($1, $2);
                my %seen;
                my $next = exists $supers{$owner} ? $supers{$owner} : "";
                while ($next ne "" && !$seen{$next}++) {
                    for my $path (@{$files{$next} || []}) {
                        if (defines($path, "${next}__$member")) {
                            $from = "${next}__$member in $path";
                            last;
                        }
                    }
                    last if $from ne "";
                    last if $next eq "Object";
                    $next = exists $supers{$next} ? $supers{$next} : "";
                }
            }
            if ($from ne "") {
                $inherited++;
                print "Jule duplicate stub skipped (inherited): $relative $name (only in $module; the chosen copy inherits $from)\n";
                next;
            }
            my $return;
            if ($type eq "") { $return = ""; }
            elsif ($type =~ /^(i64|i32|i16|i8|u64|u32|u16|u8|int|uint|f64|f32)$/) { $return = "\treturn 0\n"; }
            elsif ($type eq "bool") { $return = "\treturn false\n"; }
            elsif ($type eq "str" || $type eq "string") { $return = "\treturn \"\"\n"; }
            else { print "Jule duplicate stub: unknown return type $type of $name in $relative\n"; exit 5; }
            $stubtext{$relative} .= "// Jule duplicate stub (s9): $name is only in the copy of $module\nfn $name($params)" . ($type eq "" ? "" : ": $type") . " {\n\tjr_throwNew(jcid_NoSuchMethodError, \"$class.$name\")\n$return}\n";
            $stubs++;
            print "Jule duplicate stub: $relative $name (only in $module; throws NoSuchMethodError)\n";
        }
        for my $relative (sort keys %stubtext) {
            open(my $out, ">>", "$target/$relative") or exit 4;
            print $out "\n" . $stubtext{$relative};
            close($out);
        }
        print "Jule duplicate stubs: $stubcandidates members only in a dropped copy: $stubs stubs made, $inherited skipped as inherited, classes indexed " . scalar(keys %files) . "\n";
        print "Jule duplicate files: $duplicates (by java order: $byjava, language-only by superset rule: $bysuperset, language-only no Java module: $bynojava, changed from the old rule: $changed, failed: $missing, NoSuchMethodError stubs: $stubs, stubs skipped as inherited: $inherited)\n";
        exit($missing > 0 ? 3 : 0);
    ' "$dependency_dir/modules" "$tree" "$classpath_entries" "$java_order_file" "$source_dir"
    duplicate_status=$?
    [ "$duplicate_status" = "3" ] && failed "a duplicate file with no Java class path order ($java_order_file) or a module on neither class path ($classpath_file)"
    [ "$duplicate_status" = "5" ] && failed "a NoSuchMethodError stub with an unknown return type"
    [ "$duplicate_status" = "6" ] && failed "a java class path order file marked no Java counterpart that lists artifacts ($java_order_file)"
    [ "$duplicate_status" = "0" ] || failed "duplicate file choice exit $duplicate_status"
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
