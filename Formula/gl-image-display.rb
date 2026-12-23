class GlImageDisplay < Formula
  desc "OpenGL image viewer with pan and zoom, as an FLTK widget and from Python"
  homepage "https://github.com/dkogan/GL_image_display"
  url "https://github.com/dkogan/GL_image_display/archive/refs/tags/v0.28.tar.gz"
  sha256 "057f17ccdc1446eb916df10be8dcf6f2d8fb2351b896d34310ff3ba8a3ccce35"
  license "Apache-2.0"

  # Only release tags
  livecheck do
    url "https://github.com/dkogan/GL_image_display.git"
    regex(/^v?(\d+(?:\.\d+)+)$/i)
  end

  bottle do
    root_url "https://github.com/dkogan/homebrew-calibration/releases/download/gl-image-display-0.28"
    sha256 cellar: :any, arm64_tahoe:   "27d5a0afc5029da68969fd3dfe30a76d2dc5eacd1994a0e6bed2c8e26607fdcd"
    sha256 cellar: :any, arm64_sequoia: "bc40c1b9a5cf92582ff133790f9c01c3fb913d67385bcd25e48391122acd3fda"
    sha256 cellar: :any, arm64_linux:   "edf8df4887e5207984dd44bd1ee66ebe0f3385d23679a6772425f2cb4fdb568b"
    sha256 cellar: :any, x86_64_linux:  "fc248cfacfc505278531394bf5b5224710dd492b0d5683e96a1ca9db7d32a41e"
  end

  depends_on "dkogan/calibration/mrbuild" => :build
  depends_on "swig" => :build
  depends_on "dkogan/calibration/pyfltk"
  depends_on "fltk"
  depends_on "libepoxy"
  depends_on "numpy"
  depends_on "python@3.15"

  # GL_image_display.c includes <GL/freeglut.h>. macOS links Apple's GLUT
  # framework, so it needs only the header
  on_macos do
    depends_on "freeglut" => :build
  end

  on_linux do
    depends_on "freeglut"
    depends_on "libx11"
    depends_on "mesa"
    depends_on "mesa-glu"
  end

  # Header-only; GL_image_display compiles stb_image in with
  # USE_LOCAL_STB_IMPLEMENTATION
  resource "stb" do
    url "https://github.com/nothings/stb/archive/2c980bb59875b0d32144a71867fbdebb2f77cd20.tar.gz"
    version "2026-08-02"
    sha256 "9a955b1b49a4410088a2e0ee2a9c057c3c907d0c1d75454144cb980aca0ba515"

    livecheck do
      skip "No releases; pinned to a commit"
    end
  end

  def install
    (buildpath/"stb/stb").install resource("stb").files("stb_image.h")
    ENV.append "CFLAGS", "-I#{buildpath}/stb"

    # Each project's choose_mrbuild.mk uses ./mrbuild if it exists
    mrbuild = formula_opt_include("dkogan/calibration/mrbuild")/"mrbuild"
    (buildpath/"mrbuild").install_symlink mrbuild.children
    (buildpath/"mrbuild").install_symlink formula_opt_bin("dkogan/calibration/mrbuild") => "bin"

    # SWIG doesn't see the compiler's include paths. mrbuild only takes this
    # from the environment
    ENV["SWIG_FLAGS"] = "-I#{formula_opt_include("fltk")}"

    site_packages = Language::Python.site_packages(python3)
    args = %W[
      VERSION=#{version}
      USE_DEBIAN_PATHS=
      USE_LOCAL_STB_IMPLEMENTATION=1
      PYTHON_VERSION_FOR_EXTENSIONS=#{Language::Python.major_minor_version(python3)}
      DESTDIR=#{prefix}
      INSTALL_ROOT_LIB=/lib
      INSTALL_ROOT_BIN=/bin
      INSTALL_ROOT_INCLUDE=/include
      INSTALL_ROOT_DOC=/share/doc/gl-image-display
      INSTALL_ROOT_PY3_MODULES=/#{site_packages}
    ]
    system "make", *args
    system "make", "install", *args

    # On macOS, mrbuild deletes the @loader_path rpaths it linked with, so the
    # FLTK library can't find libGL_image_display, nor the Python extension
    # the FLTK library. Point both at lib.
    if OS.mac?
      files = [*Dir[lib/"libGL_image_display_fltk.*.*.dylib"], *Dir[prefix/site_packages/"_Fl_Gl_Image_Widget*.so"]]
      files.map { |f| Pathname(f) }.each do |f|
        MachO::Tools.add_rpath(f.to_s, rpath(source: f.dirname), strict: false)
        MachO.codesign!(f) if Hardware::CPU.arm?
      end
    end
  end

  test do
    system python3, "-c", "import Fl_Gl_Image_Widget"
  end
end
