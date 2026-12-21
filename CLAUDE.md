# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

A Homebrew tap (`dkogan/calibration`) for Dima Kogan's camera-calibration
tools. Targets: macOS on Apple Silicon and Homebrew on Linux (x86_64, arm64).
Homebrew has no Intel-macOS OpenCV bottles, so Intel Macs are out of scope.
README.md is the user-facing doc. homebrew-core declined these formulae in
December 2026, so this tap is their home.

## Formulae

Seven formulae, in dependency order:

1. **mrbuild**: the build system, needed at build time by all the others.
2. **libdogleg**: needs `suite-sparse`.
3. **vnlog**: Perl tools, the C library `libvnlog`, and Perl and Python modules.
4. **mrgingham**: needs OpenCV.
5. **pyfltk**: Python bindings for FLTK, from PyPI.
6. **gl-image-display**: GL_image_display, the OpenGL image widget, with its
   FLTK library and Python module; needs pyfltk.
7. **mrcal**: the C library, the Python package and the `mrcal-*` tools;
   `mrcal-stereo --viz stereo` needs gl-image-display and pyfltk.

All seven build from upstream releases. Only pyfltk carries patches (see
findings). A formula is done when:

- `brew install --build-from-source` succeeds;
- `brew test` and `brew audit --strict --online` pass;
- `brew linkage --test --strict` is clean;
- `brew test-bot` passes in CI on macOS 15 and 26 and on x86_64 and arm64 Linux.

Keep the `test do` blocks quick. Upstream's full test suites belong in the
build, if anywhere: mrcal's `test-nosampling` is far too slow for `test do`.

The versions in December 2026:

| Source | Version | In the tap |
|---|---|---|
| mrbuild | v1.22 | build dependency of all but pyfltk |
| libdogleg | v0.18 | dependency of mrcal |
| vnlog | v1.45 | dependency of mrgingham and mrcal |
| mrgingham | v1.29 | dependency of mrcal |
| pyfltk | 1.4.5.0 | dependency of gl-image-display and mrcal |
| GL_image_display | v0.27 | dependency of mrcal |
| mrcal | v2.5.3 | |

A new mrbuild release is one formula bump; its dependents only see it when
they're next built. A libdogleg release that changes its ABI (`libdogleg.so.2`)
needs a mrcal `revision` too.

Upstream notes:

- mrcal 2.5.3 is a packaging release from the `release-2.5` branch. Base
  mrcal fixes for the tap on `release-2.5`; master will become 3.0.
- libdogleg's licence-version fix is merged but untagged; a new tag is
  optional.
- pyfltk needs a release with the fixes the tap patches in (see findings).
- Upstream's macOS wheel build is a working recipe for the macOS
  dependencies: `mrcal/packaging/build-deps-{common,macos}.sh`.

## Findings that shape the formulae

- **mrbuild** is build-only Makefile fragments plus `make-pod-from-help`. Its
  formula installs them as Debian does, in `include/mrbuild` and `bin`, and
  rewrites the script's `#!/usr/bin/perl` with `detected_perl_shebang`. Each
  dependent symlinks them into `./mrbuild`, which every project's
  `choose_mrbuild.mk` checks first (newer ones also look in
  `$(HOMEBREW_PREFIX)/include/mrbuild`).
- **Install paths.** Pass mrbuild's `INSTALL_ROOT_*` and `DESTDIR` explicitly.
  The Linux defaults guess Debian or Fedora layouts (`USRLIB`).
  - Set `INSTALL_ROOT_PY3_MODULES`. mrbuild up to v1.21 took
    `PY3_MODULE_PATH` from `distutils`, which Python 3.12+ lacks; v1.22
    falls back to `sysconfig`.
  - mrcal does `#include <dogleg.h>`, which superenv finds in the libdogleg
    formula's `include`.
  - Pass `VERSION=#{version}`: mrbuild reads the version from git or
    `debian/changelog`, and a release tarball has neither.
  - Pass `USE_DEBIAN_PATHS=` (empty). It stops mrbuild calling
    `dpkg-architecture` on Ubuntu, and it moves manpages into `manN/`.
- **Python extensions.** Pass the extensions' Python version as
  `PYTHON_VERSION_FOR_EXTENSIONS`. mrbuild up to v1.21 also needed
  `DEB_HOST_MULTIARCH=`, `DEB_HOST_GNU_TYPE=` and
  `_INCLUDENUMPY_FROM_PYTHON=1` on hosts with `dpkg-architecture`, which it
  took for a Debian cross-build. v1.22 needs none.
- **Linux rpaths.** mrbuild up to v1.21 ran `chrpath -d` at install when
  `chrpath` exists, which deleted Homebrew's RPATH too, and the libraries
  then loaded the host's `/lib64/libcholmod.so` (`brew linkage --test`:
  "Unwanted system libraries"). v1.22 strips only its own `$ORIGIN` entries.
  CI's images have no `chrpath`, so only a local build on a host with it
  shows this.
- **macOS library names.** mrbuild up to v1.21 named macOS libraries
  Linux-style (`libxxx.dylib.ABI`), which `brew audit` rejects as
  non-libraries. v1.22 builds `libxxx.ABI.TAIL.dylib` with install name
  `libxxx.ABI.dylib`; mrcal needs 2.5.3 (`$(call
  MRBUILD_LIBSO_ABI,libmrcal)`) to build with it.
- **GNU make on macOS** is 3.81. vnlog's `define VAR =` needs 3.82, as did
  mrbuild's `private` until v1.22. To test make 3.81 on Linux, build it from
  the GNU tarball with `CFLAGS="-O2 -std=gnu89 -D__alloca=alloca
  -Dbsd_signal=signal -D__stat=stat -Wno-error
  -Wno-implicit-function-declaration -Wno-incompatible-pointer-types
  -Wno-int-conversion"`.
- **GNU getopt.** `mrgingham-rotate-corners` and `mrcal-rotate-corners` parse
  options with GNU `getopt -l`. macOS's BSD getopt has no long options, so
  mrgingham depends on `gnu-getopt` on macOS and points the script at it;
  without it, its manpage generation fails. mrcal 2.5.x has no
  `mrcal-rotate-corners`, so mrcal doesn't need this (master does).
- **macOS rpaths.** mrbuild names macOS libraries `@rpath/libfoo.N.dylib`,
  links with `@loader_path` rpaths, and deletes every `@loader_path` rpath at
  install (`Makefile.common.footer`), so installed binaries and extensions
  can't find their libraries. The mrgingham formula adds rpaths to
  `bin/mrgingham` and the extension with `MachO::Tools.add_rpath`, then
  re-signs them, and likewise mrcal's extensions.
  - mrbuild keeps rpaths that don't start with `@loader_path`, so passing
    `-Wl,-rpath,#{lib}` in `LDFLAGS` might replace the `MachO` code
    (untested). mrcal links its extensions with `$(LDFLAGS)`, but
    mrgingham's Makefile (v1.29, line 118) doesn't, so its extension would
    need an upstream one-liner.
- **OpenCV.** Homebrew's `opencv` is 5.x (`opencv5.pc`, headers under
  `include/opencv5`). mrgingham v1.29 tries `opencv4` first, then `opencv5`,
  and includes `opencv2/features/features.hpp` on 5. In a formula build
  Homebrew's pkg-config can't see a host's OpenCV 4, so it finds 5.
  - opencv 5.1.0 renamed its libraries' sonames from `.500` to `.501`, and
    bottles linked against `.500` failed `brew test` ("cannot open shared
    object file"). The next soname change needs a mrgingham bottle rebuild
    too. A bottle rebuild doesn't make `brew upgrade` reinstall (only a
    version or revision change does), so older installs need
    `brew reinstall`.
  - `opencv5.pc` lists every module. Link with `-Wl,--as-needed` (Linux) or
    `-Wl,-dead_strip_dylibs` (macOS) to keep the five that mrgingham uses.
- **stb** isn't in Homebrew. It's header-only, so use a pinned `resource`.
  mrcal's `USE_LOCAL_STB_IMPLEMENTATION` defaults on for macOS; set it on Linux
  too. mrcal only needs `stb_image.h`, found as `<stb/stb_image.h>`.
- **Python packages** not in Homebrew are bundled as `resource`s, per
  Homebrew's Python rules.
  - Not in Homebrew: numpysane and gnuplotlib (mrgingham and mrcal), shapely
    (mrcal). mrgingham puts them in a `libexec` virtualenv with system site
    packages, which its Python script's shebang points at.
  - `pypi_packages package_name: "", extra_packages: ...` lets
    `brew update-python-resources` resolve them; neither project is on PyPI.
    mrgingham doesn't depend on `gnuplot` (it pulls in Qt, only for
    `--show`); a caveat says so.
  - In Homebrew: `numpy`, `scipy`, `gnuplot`, `python-packaging` (numpysane
    needs `packaging` on Python 3.12+, which lacks distutils) and `cv2` (from
    `opencv`). Building numpysane, gnuplotlib and pyyaml needs
    `python-setuptools`.
  - Always pass `build_isolation: false` to `pip_install`. With isolation, pip
    fetches build dependencies from PyPI and builds them from source; for
    shapely that means compiling numpy.
  - The formulae use python@3.15, the Python Homebrew's own Python formulae
    use: `opencv` ships `cv2` for 3.15 only, and `cython`, `meson`,
    `python-packaging` and `python-setuptools` are on it too. Under 3.14,
    mrcal's build-time tests fail with "No module named 'cv2'". When
    Homebrew moves again, move vnlog, mrgingham and mrcal together.
  - Every non-PyPI resource needs a `livecheck` (stb: `skip`), or
    `brew update-python-resources` refuses the formula; and the resources
    without one must be contiguous, with no comment between them, or it
    can't rewrite them. It then puts them in alphabetical order.
    `--print-only` returns before that check.
  - shapely 2.2 builds with meson-python, which Homebrew lacks. meson-python
    and pyproject-metadata are pure Python, so mrcal stages their sources as
    build-only resources on the `PYTHONPATH`, alongside Homebrew's Cython
    (in `cython`'s libexec), and builds with Homebrew's `meson`. It also
    needs `ninja`, `pkgconf` and `geos`.
  - meson must run under the same Python as the build: on macOS, Cython's
    link test looks for the Python running meson, and fails ("Cython requires
    python3 dependency") otherwise.
  - mrcal's own package goes in python@3.15's site-packages, and its bundled
    packages in a `libexec` venv. A `.pth` file each way lets
    `python3.15 -c "import mrcal"` and the tools both work.
  - Python extension modules go into python@3.15's site-packages, so
    `python3.15 -c "import mrgingham"` works.
  - The `mrcal-show-*` tools plot with Homebrew's `gnuplot` (qt, pngcairo,
    pdfcairo, svg): checked on Linux, not yet on macOS.
- **mrcal-stereo's viewer** (`--viz stereo`) is GL_image_display's
  `Fl_Gl_Image_Widget` from Python, through pyfltk.
  - pyfltk is its own formula, not a resource: GL_image_display's Python
    module imports `fltk` too. Homebrew packages Python bindings to C
    libraries the same way (`py3cairo`, `pygobject3`, `pyqt`).
  - pyfltk carries three fixes as one inline patch until a release has
    them; Dima asked the pyfltk maintainers for one in December 2026:
    - SWIG 4.5 dropped the Python 2 macros the interface files used. Dima's
      fix is pyfltk master 98a8f0c.
    - `setup.py` links `-framework AGL`, which the macOS 26 SDK doesn't
      have.
    - `%feature("nodirector")` for `as_group`, `as_window` and
      `as_gl_window`; see the crash below. Not upstream yet. pyfltk's code is in git on
    SourceForge (`git.code.sf.net/p/pyfltk/git-code`); PyPI's SVN link is
    dead.
  - `fltk-config --ldflags` lists every library FLTK uses; pyfltk links with
    `--as-needed`/`-dead_strip_dylibs`, leaving FLTK and libGL.
  - On macOS, pyfltk aborts when FLTK sends an event to a Python subclass
    of a non-window widget. Two causes, both found on the Apple Silicon Mac
    in December 2026:
    - The director for `as_window()` gets `None` from Python and rejects it
      (`DirectorTypeMismatchException`): SWIG bug swig/swig#3279. The
      generated director leaves `swig_owntype own` uninitialized on the
      `None` path, and Apple's clang at `-O2` and up compiles the inlined
      `SWIG_Python_ConvertPtrAndOwn()` without its `Py_None` test.
      Initializing `own` fixes it. The wheels (SWIG 4.3.1 and 4.4.1) and a
      build with SWIG 4.5.1 (CI, macOS 15) all abort. On Linux, GCC and
      clang with libstdc++ don't trigger it, but clang 23 with libc++ does,
      so it's clang plus libc++, not macOS. SWIG master (November 2026 on)
      has a longer conversion function that clang doesn't inline, which
      hides it; the defect is still there.
    - The exception aborts instead of becoming a Python exception because
      Homebrew's libfltk has no unwind information on macOS (FLTK's
      autotools build adds `-fno-exceptions`), so it can't unwind through
      FLTK's frames to SWIG's catch. Any C++ exception thrown through
      libfltk aborts there.
    - pyfltk's `test do` checks it, with no display needed. The
      `nodirector` patch can go once Homebrew's `swig` has a fix for #3279.
  - On macOS, GL_image_display before v0.26 got a legacy OpenGL 2.1
    context, which can't compile its `#version 330` shaders, and drew with
    client-side index arrays, which core profile forbids. v0.26 has Harry's
    fixes (GL_image_display #1-#5): `FL_OPENGL3` on macOS, `glDrawArrays()`,
    `USE_LOCAL_STB_IMPLEMENTATION` (Homebrew has no stb), `-lX11` only on
    Linux, and the FLTK library name from mrbuild 1.22's
    `MRBUILD_LIBSO_FULL`.
  - v0.26 doesn't build on macOS 26: `Fl_Gl_Image_Widget.cc` calls
    `malloc()` without `<stdlib.h>`. v0.27 has the include (#7).
  - `GL_image_display.c` includes `<GL/freeglut.h>` everywhere, but macOS
    links Apple's GLUT framework: freeglut is a build dependency there, and
    Mesa and X11 stay out of the bottle's dependencies.
  - Its `test do` only imports the module. A test that opens a window aborts
    under `brew test`'s macOS sandbox, which denies the `launchservicesd`
    lookup that FLTK's `NSApplication` init needs. To check drawing, run
    `mrcal-stereo --viz stereo` by hand.
  - GL_image_display's build needs `SWIG_FLAGS` (FLTK's headers) in the
    environment: mrbuild refuses it as a make argument.
- **Python.** Use Homebrew's built-in `Formula#python3`, not a formula's own
  `def python3`. It's a `Pathname` to the one `python@3.x` dependency, so the
  extensions' version comes from `Language::Python.major_minor_version(python3)`.
  `dep("python")` finds that dependency without naming its version. Inside
  an interpolation `dep(...)` fails `brew style`
  (Homebrew/SimpleInterpolation), so put it in a variable.
- **vnlog** needs `mawk`, and `moreutils` for `vnl-ts`.
  - Its CPAN runtime modules become `resource`s in `libexec`, with `PERL5LIB`
    wrappers: Text::Table (which needs Text::Aligner). Its tests also need
    IPC::Run and Text::Diff (which needs Algorithm::Diff), installed in the
    build tree only.
  - The tools must stay together in `libexec/bin`: `vnl-join` runs
    `perl $RealBin/vnl-sort`, which fails on a shell wrapper.
  - `vnl-gen-header` emits `#include <vnlog/vnlog.h>`, so the headers go in
    `include/vnlog/`.
  - Its GNUmakefile uses `define VAR =`, which needs GNU make 3.82+. Build
    with `gmake` on macOS.
  - `vnl-sort`, `vnl-join` and `vnl-tail` wrap the system `sort`, `join` and
    `tail`, which are BSD versions on macOS. The test suite, which runs in the
    build, detects non-GNU `join` and `uniq` and then runs fewer tests.
- **mrgingham's test suite** wants `zsh`. The formula runs only
  `test/test--mrgingham-find-board`, with the venv's Python.
- **livecheck.** With no `livecheck` block, livecheck matches every git tag.
  mrcal's `2023-07-26--triangulated-features-merged` tag then sorts as newer
  than 2.5.2, so autobump would open bogus PRs. mrbuild, libdogleg, mrgingham
  and mrcal restrict livecheck to `vX.Y[.Z]` tags. All five formulae use tag
  URLs, so autobump can bump them.
- **Autobump PRs** need the repository setting "Allow GitHub Actions to
  create and approve pull requests"; without it the bump branch is pushed
  but the PR fails ("GitHub Actions is not permitted to create or approve
  pull requests"). GitHub starts no workflows for a PR opened with the
  built-in token, so test-bot won't run on an autobump PR: close and reopen
  it, or give the bump workflow a personal access token.
- **"Credentials do not have sufficient scope"** in a workflow log is a red
  herring: Homebrew prints it after any failed GitHub API call when the
  token lacks the `repo` scope (`utils/github/api.rb`), and the built-in
  token has no OAuth scopes. Read the error after it.
- **Formula names.** Dependencies within the tap are qualified
  (`dkogan/calibration/vnlog`), so they can't resolve to a formula of the
  same name in homebrew-core or another tap.
- **mrcal's tests.** `make test-nosampling` takes about a minute, so the
  build runs it. It needs zsh (a build dependency on Linux).
  `test-optimizer-callback.py` fails on master after its regularization
  rework; 2.5.x doesn't have the rework, and the test passes there.
- **mrcal's near-singularity test** compares against the closer of two
  equivalent forms since 2.5.3: at a rotation of exactly pi, r and -r are the
  same rotation, and the numpy reference used to take the sign from roundoff,
  which failed a few checks on Apple Silicon.
- **mrcal runs `mrgingham` and `vnl-filter`** as commands (corner finding in
  `calibration.py`, `mrcal-is-within-valid-intrinsics-region`), so it depends
  on both formulae.
- **pip:** mrcal's wheels (Linux x86_64, macOS 14+ arm64) cover Apple Silicon
  Macs, with vnlog and gnuplot, but have no mrgingham. The tap is what gives
  Mac users mrgingham.
- **Homebrew API details:**
  - `Resource#stage` ignores its target when given a block, so a staged tree
    is gone after the block.
  - `Pathname#install` moves symlinks with the system `mv`, which can fail
    across filesystems on SELinux hosts as an empty `RuntimeError`. Use
    `cp_r ..., dereference_root: false`.
  - `rewrite_shebang detected_perl_shebang` needs Perl as a runtime
    dependency ("formula does not depend on Perl" with only
    `uses_from_macos "perl" => :build`).
  - autoremove skips formulae it can't load, so deleting a formula from the
    tap orphans its keg.

## Development

`brew tap NAME PATH` clones the checkout, so uncommitted edits are invisible
to `brew`. To build from a working checkout, make the tap directory a
symlink to it: `$(brew --repository)/Library/Taps/dkogan/homebrew-calibration`.

`brew update` updates the tap's checkout like any tap: it stashes uncommitted
changes and switches to `main`. `HOMEBREW_NO_AUTO_UPDATE=1` stops
`brew install` from triggering it.

Homebrew 7 refuses to load formulae from untrusted taps. Naming a formula on
the command line trusts it, but its dependencies from this tap stay untrusted,
so run `brew trust dkogan/calibration`. Trust is keyed by the tap's git
remote, or by the tap name when the tap is a symlink with no remote.

```sh
brew install --build-from-source dkogan/calibration/NAME
brew test dkogan/calibration/NAME
brew audit --strict --online dkogan/calibration/NAME
brew linkage --test --strict dkogan/calibration/NAME
```

- `brew audit`, `brew style`, `brew livecheck` and `brew tap-new` switch on
  Homebrew's global developer mode; `brew developer off` reverts it.
- Don't run the first `brew style` or `brew audit` (which installs
  Homebrew's style gems) while a `brew install` is running: it can crash the
  install's "fix install linkage" step.
- To build a branch: Homebrew 7 won't install from a file path, and a second
  tap symlinked to a worktree fails on duplicate formula names, so detach the
  tap's checkout at the branch (`git switch --detach BRANCH`), build, and
  switch back. Use `brew reinstall --build-from-source`: on an installed
  formula, `brew install` says "already installed and up-to-date" and exits
  0 without building. Set `HOMEBREW_NO_AUTOREMOVE=1` when uninstalling, or
  autoremove takes the dependencies with it.
- macOS can't be tested on Linux. Open a PR: `.github/workflows/tests.yml`
  runs `brew test-bot` on GitHub's macOS and Linux runners (about 25 minutes
  for vnlog, mrgingham and mrcal). test-bot only builds formulae that a PR
  changes. On a platform where a formula has no bottle yet, test-bot ignores
  its failed build and the job still shows green ("1 failed step ignored!"),
  so check the job's annotations, not just the check mark.

## Publishing bottles

Run `gh workflow run publish.yml -f pull_request=N` on a green PR. It uploads
the bottles to the releases, commits the bottle blocks on top of the PR's
commits, and pushes `main`, which closes the PR. The `main` ruleset blocks
force-pushes and deletion and requires linear history, but doesn't require
PRs: GitHub Actions can't bypass a PR requirement on a personal-account
repository, so with one the publish fails at its push. A PR without bottles,
such as a Dependabot workflow update, merges with GitHub's rebase or squash
button; merge commits are refused.

- If "Pull bottles" fails with `ReleaseAsset already_exists`, a release
  already has a file of that name. test-bot numbers the bottles of a formula
  a PR adds `rebuild 0`, ignoring any bottle block, so re-adding a removed
  formula collides with its old bottles. Delete the superseded assets with
  `gh release delete-asset`, and rerun.
- To finish a publish by hand: `HOMEBREW_GITHUB_API_TOKEN=$(gh auth token)
  brew pr-pull --no-upload --tap=dkogan/calibration N` applies the PR's
  commits. It can stop there without the bottle commits; then
  `gh run download <tests.yml run id>` and, per formula, `brew bottle --merge
  --write <its four .bottle.json>`. Check with `brew fetch --force-bottle
  --os=all --arch=all`, and push.

## Conventions

- Commit messages carry no attribution lines.
- Fixes go upstream. A formula carries one as a patch only until upstream
  releases it.
