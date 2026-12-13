class Libdogleg < Formula
  desc "Large-scale nonlinear least-squares optimization library"
  homepage "https://github.com/dkogan/libdogleg"
  url "https://github.com/dkogan/libdogleg/archive/refs/tags/v0.18.tar.gz"
  sha256 "d97ef0c149463f84e9bd40c8852da444605a38bac432b5b2774de3dd15180bab"
  license "LGPL-3.0-or-later"

  livecheck do
    url :stable
    regex(/^v?(\d+(?:\.\d+)+)$/i)
  end

  bottle do
    root_url "https://github.com/dkogan/homebrew-calibration/releases/download/libdogleg-0.18"
    sha256 cellar: :any, arm64_tahoe:   "dc979568fe02893b93aab5a1d138950f95e0c4262f66e0ad60acf1c3a1959ecc"
    sha256 cellar: :any, arm64_sequoia: "c39200f87181e7e3bad160b65984c05dda92da8b18ad26c74abb048a144532ce"
    sha256 cellar: :any, arm64_linux:   "03f554dd981c2e21cd20965c2cec06b3af98bbd4dc2e78f0dadc2ecfbfa1e4f6"
    sha256 cellar: :any, x86_64_linux:  "a7336580dca1c751ae6c784e9c809bd9e639e4f2d282ef659b66a6ff60ca4482"
  end

  depends_on "dkogan/calibration/mrbuild" => :build
  depends_on "openblas"
  depends_on "suite-sparse"

  uses_from_macos "perl" => :build

  def install
    # Each project's choose_mrbuild.mk uses ./mrbuild if it exists
    mrbuild = formula_opt_include("dkogan/calibration/mrbuild")/"mrbuild"
    (buildpath/"mrbuild").install_symlink mrbuild.children
    (buildpath/"mrbuild").install_symlink formula_opt_bin("dkogan/calibration/mrbuild") => "bin"

    # mrbuild takes the version from git or debian/changelog, and the tarball
    # has neither. USE_DEBIAN_PATHS= skips its Debian layout guesses and files
    # the manpage under man3.
    args = %W[
      VERSION=#{version}
      USE_DEBIAN_PATHS=
      DESTDIR=#{prefix}
      INSTALL_ROOT_LIB=/lib
      INSTALL_ROOT_INCLUDE=/include
      INSTALL_ROOT_MAN=/share/man
    ]
    system "make", *args
    %w[sparse dense dense-products-packed-upper dense-products-unpacked].each do |mode|
      system "./sample", "--check", mode
    end
    system "make", "install", *args
  end

  test do
    (testpath/"test.c").write <<~C
      #include <math.h>
      #include <stdio.h>
      #include <dogleg.h>

      /* Fit y = a*exp(b*t) to points generated with a=2, b=-0.5 */
      #define N 10
      static void f(const double* p, double* x, double* J, void* cookie)
      {
        (void)cookie;
        for (int i = 0; i < N; i++) {
          double t = i, e = exp(p[1] * t);
          x[i] = p[0] * e - 2.0 * exp(-0.5 * t);
          J[2 * i + 0] = e;
          J[2 * i + 1] = p[0] * t * e;
        }
      }

      int main(void)
      {
        double p[2] = {1.0, 0.0};
        dogleg_parameters2_t params;
        dogleg_getDefaultParameters(&params);
        dogleg_optimize_dense2(p, 2, N, f, NULL, &params, NULL);
        printf("%.6f %.6f\\n", p[0], p[1]);
        return !(fabs(p[0] - 2.0) < 1e-6 && fabs(p[1] + 0.5) < 1e-6);
      }
    C
    system ENV.cc, "test.c", "-I#{include}", "-I#{formula_opt_include("suite-sparse")}",
           "-L#{lib}", "-ldogleg", "-lm", "-o", "test"
    assert_equal "2.000000 -0.500000", shell_output("./test").strip
  end
end
