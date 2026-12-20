class GlImageDisplay < Formula
  desc "OpenGL image viewer with pan and zoom, as an FLTK widget and from Python"
  homepage "https://github.com/dkogan/GL_image_display"
  url "https://github.com/dkogan/GL_image_display/archive/refs/tags/v0.26.tar.gz"
  sha256 "9dc1574e20e97b646cab70bbfc168d5ef9b830ed1e3e1fb9decf67a423e7d85b"
  license "Apache-2.0"

  # Only release tags
  livecheck do
    url "https://github.com/dkogan/GL_image_display.git"
    regex(/^v?(\d+(?:\.\d+)+)$/i)
  end

  depends_on "dkogan/calibration/mrbuild" => :build
  depends_on "swig" => :build
  depends_on "dkogan/calibration/pyfltk"
  depends_on "fltk"
  depends_on "freeglut"
  depends_on "libepoxy"
  depends_on "numpy"
  depends_on "python@3.15"

  on_linux do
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

    # Draw a frame. GitHub's macOS runners have a desktop session; Linux CI
    # has no display. A GL error aborts with an assertion in GL_image_display.c
    if OS.mac?
      (testpath/"draw.py").write <<~PY
        import numpy as np
        from fltk import Fl, Fl_Window
        from Fl_Gl_Image_Widget import Fl_Gl_Image_Widget

        window = Fl_Window(100, 100, 400, 400, "gl-image-display test")
        widget = Fl_Gl_Image_Widget(0, 0, 400, 400)
        window.end()
        window.show()
        widget.update_image(image_data = np.tile(np.arange(256, dtype=np.uint8), (256, 1)))
        widget.set_lines(dict(points    = np.array((((10., 10.), (200., 200.)),), dtype=np.float32),
                              color_rgb = np.array((1, 0, 0), dtype=np.float32)))

        def done(*_):
            print("drew", flush=True)
            window.hide()
        Fl.add_timeout(2.0, done)
        Fl.run()
      PY
      assert_equal "drew", shell_output("#{python3} draw.py").strip
    end
  end
end
