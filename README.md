# homebrew-calibration

Homebrew formulae for the camera-calibration toolchain by Dima Kogan, for
macOS (Apple Silicon) and Homebrew on Linux:

- [vnlog](https://github.com/dkogan/vnlog): the text-table tools and libraries
- [mrgingham](https://github.com/dkogan/mrgingham): the chessboard corner finder
- [mrcal](https://github.com/dkogan/mrcal): the calibration solver and tools
- [libdogleg](https://github.com/dkogan/libdogleg): the optimizer mrcal uses
- [GL_image_display](https://github.com/dkogan/GL_image_display) and
  [pyfltk](https://pyfltk.sourceforge.io/): the image viewer that
  `mrcal-stereo --viz stereo` uses
- [mrbuild](https://github.com/dkogan/mrbuild): the build system, needed only
  to build the others from source

Bottles are published for Apple Silicon Macs (macOS 15 and 26) and for
x86_64 and arm64 Linux; elsewhere the formulae build from source. Report bugs
in the tools upstream, and problems with the formulae here.

## Install

```sh
brew tap dkogan/calibration
brew trust dkogan/calibration
brew install mrgingham mrcal vnlog
```

Homebrew only loads formulae from taps you trust. It trusts the formulae you
name on the command line, but not their dependencies from the same tap, so
without `brew trust` installing `mrcal` fails on `vnlog`.

Or in a `Brewfile`, after running `brew trust` once:

```ruby
tap "dkogan/calibration"
brew "mrgingham"
```

## Developing

```sh
brew tap dkogan/calibration ~/path/to/homebrew-calibration   # use a checkout
brew install --build-from-source dkogan/calibration/NAME
brew test dkogan/calibration/NAME
brew audit --strict dkogan/calibration/NAME
```

Pull requests are built and tested by `brew test-bot` on macOS and Linux
(`.github/workflows/tests.yml`). To publish a pull request's bottles, run the
`brew pr-pull` workflow (`publish.yml`) with its number.
