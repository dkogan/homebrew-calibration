class Pyfltk < Formula
  desc "Python bindings for the FLTK GUI toolkit"
  homepage "https://pyfltk.sourceforge.io/"
  url "https://files.pythonhosted.org/packages/2d/52/367375ffbf92c7a01b78c6b047515971c9db0a087806ee0cd5c43db97f0e/pyfltk-1.4.5.0.tar.gz"
  sha256 "40359bb281fd8170bc77b660ecfffd98b0787a72dce61a51f90f3bdd106e5abf"
  license "LGPL-2.0-or-later"

  bottle do
    root_url "https://github.com/dkogan/homebrew-calibration/releases/download/pyfltk-1.4.5.0"
    sha256 cellar: :any, arm64_tahoe:   "7e04ef403815061bbbc4b861c3cc6db3e5651350ac49e878b63d564c64354eb1"
    sha256 cellar: :any, arm64_sequoia: "c29cc867f8f2b4513f442e5f3ab9999520135ec7ef39a15df7d0115177b83594"
    sha256 cellar: :any, arm64_linux:   "c514209ad716005cc33c7e548b015128126b7a56da366becae39d28f25a8758a"
    sha256 cellar: :any, x86_64_linux:  "12ca35c8783ed3f9946ad8faab52c42a1d6a09dfd425f960f2dab09b00e5ceb6"
  end

  depends_on "python-setuptools" => :build
  depends_on "swig" => :build
  depends_on "fltk"
  depends_on "python@3.15"

  on_linux do
    depends_on "mesa"
  end

  # Patches, until a pyfltk release has them:
  # - Build with SWIG 4.5, which dropped the Python 2 macros (PyInt_Check,
  #   ...) that the interface files used: pyfltk master 98a8f0c.
  # - Don't link the AGL framework, which the macOS 26 SDK no longer has.
  # - Don't route as_group(), as_window() and as_gl_window() through SWIG
  #   directors. On macOS, FLTK's as_window() call on a Python subclass of a
  #   non-window widget aborts with DirectorTypeMismatchException: SWIG bug
  #   swig/swig#3279. Drop this once Homebrew's swig has a fix.
  patch :DATA

  def install
    # fltk-config --ldflags lists every library FLTK uses; link only the ones in use
    ENV.append "LDFLAGS", OS.mac? ? "-Wl,-dead_strip_dylibs" : "-Wl,--as-needed"
    system python3, "-m", "pip", "install", *std_pip_args(build_isolation: false), "."
  end

  test do
    # FLTK dispatches events to a Python subclass of a non-window widget,
    # calling as_window() on it. Through a SWIG director that aborts on macOS
    # with a DirectorTypeMismatchException
    (testpath/"as_window.py").write <<~PY
      import fltk
      from fltk import Fl_Window, Fl_Multiline_Output, Fl_Button, FL_ENTER

      class Output(Fl_Multiline_Output):
          def handle(self, event):
              return super().handle(event)

      class Button(Fl_Button):
          def handle(self, event):
              return super().handle(event)

      window = Fl_Window(0, 0, 200, 100)
      output = Output(0, 0, 200, 50, "")
      button = Button(0, 50, 200, 50, "button")
      window.end()
      assert output.as_window() is None
      window.handle(FL_ENTER)
      print(fltk.FL_MAJOR_VERSION, fltk.FL_MINOR_VERSION)
    PY
    assert_equal "1 4", shell_output("#{python3} as_window.py").strip
  end
end

__END__
diff --git a/swig/Fl_Bitmap.i b/swig/Fl_Bitmap.i
index 908066f..7cf2d93 100644
--- a/swig/Fl_Bitmap.i
+++ b/swig/Fl_Bitmap.i
@@ -33,8 +33,8 @@ The Fl_Bitmap class supports caching and drawing of mono-color
          $1 = (uchar *) malloc((size+1)*sizeof(char));
          for (i = 0; i < size; i++) {
 		PyObject *o = 	PyList_GetItem($input,i);
-           if (PyInt_Check(o))
-             $1[i] = (char)PyInt_AsLong(o);
+           if (PyLong_Check(o))
+             $1[i] = (char)PyLong_AsLong(o);
            else {
              PyErr_SetString(PyExc_TypeError,"list must contain ints");
              free($1);
diff --git a/swig/Fl_Browser.i b/swig/Fl_Browser.i
index a58630b..d06870e 100644
--- a/swig/Fl_Browser.i
+++ b/swig/Fl_Browser.i
@@ -168,14 +168,14 @@ void column_widths( PyObject *widths )
                 return;
              }
 
-             if (!PyInt_Check(obj))
+             if (!PyLong_Check(obj))
              {
                 delete[] cw;
                 PyErr_SetString(PyExc_TypeError, "Integer needed");
                 return;
              }
 
-             cw[k] = PyInt_AsLong(obj);
+             cw[k] = PyLong_AsLong(obj);
           }
 
           self->column_widths(cw);
diff --git a/swig/Fl_Button.i b/swig/Fl_Button.i
index c7bf362..b5d2036 100644
--- a/swig/Fl_Button.i
+++ b/swig/Fl_Button.i
@@ -22,7 +22,7 @@ so that the input field does not eat the event first as an FL_KEYBOARD event.
 
 // typemap to map output of Fl_Button.value from char to int
 %typemap(out) char {
-    $result = PyInt_FromLong( (long)$1);
+    $result = PyLong_FromLong( (long)$1);
 }
 
 CHANGE_OWNERSHIP(Fl_Button)
diff --git a/swig/Fl_File_Browser.i b/swig/Fl_File_Browser.i
index 92e71d4..254e515 100755
--- a/swig/Fl_File_Browser.i
+++ b/swig/Fl_File_Browser.i
@@ -45,7 +45,7 @@ CHANGE_OWNERSHIP(Fl_File_Browser)
   int load_new(PyObject* dObj, PyObject* sObj) {
     //char *directory=SWIG_Python_str_AsChar(dObj);
     const char *directory=PyUnicode_AsUTF8(dObj);
-    int sort=PyInt_AsLong(sObj);
+    int sort=PyLong_AsLong(sObj);
     int result = -1;
 
     switch (sort) {
diff --git a/swig/Fl_Gl_Window.i b/swig/Fl_Gl_Window.i
index e2cf4b9..e92095e 100644
--- a/swig/Fl_Gl_Window.i
+++ b/swig/Fl_Gl_Window.i
@@ -36,7 +36,7 @@ CHANGE_OWNERSHIP(Fl_Gl_Window)
 
 // typemap to map output of Fl_Gl_Window.valid from char to int
 %typemap(out) char {
-    $result = PyInt_FromLong( (long)$1);
+    $result = PyLong_FromLong( (long)$1);
 } 
 
 // ignore original declaration
diff --git a/swig/Fl_Grid.i b/swig/Fl_Grid.i
index 2e739a8..e3bcf0e 100644
--- a/swig/Fl_Grid.i
+++ b/swig/Fl_Grid.i
@@ -27,12 +27,12 @@ CHANGE_OWNERSHIP(Fl_Grid)
   $1 = (int *) malloc(($2)*sizeof(int));
   for (i = 0; i < $2; i++) {
     PyObject *s = PyList_GetItem($input,i);
-    if (!PyInt_Check(s)) {
+    if (!PyLong_Check(s)) {
         free($1);
         PyErr_SetString(PyExc_ValueError, "List items must be integers");
         return NULL;
     }
-    $1[i] = PyInt_AsLong(s);
+    $1[i] = PyLong_AsLong(s);
   }
  }
 
diff --git a/swig/Fl_Help_View.i b/swig/Fl_Help_View.i
index 8c8142a..5d61b0e 100755
--- a/swig/Fl_Help_View.i
+++ b/swig/Fl_Help_View.i
@@ -62,7 +62,7 @@ CHANGE_OWNERSHIP(Fl_Help_View)
       if (result == Py_None)
 	return NULL;
       else
-	return PyString_AsString(result); /*void*/;
+	return PyBytes_AsString(result); /*void*/;
 #else
      return NULL;
 #endif
diff --git a/swig/Fl_Image.i b/swig/Fl_Image.i
index 78da89c..694b91a 100644
--- a/swig/Fl_Image.i
+++ b/swig/Fl_Image.i
@@ -43,8 +43,8 @@ the draw() method results in a box with an X in it being drawn instead.
       $1 = (uchar *) malloc((size+1)*sizeof(char));
       for (i = 0; i < size; i++) {
 	PyObject *o = 	PyList_GetItem($input,i);
-	if (PyInt_Check(o))
-	  $1[i] = (uchar)PyInt_AsLong(o);
+	if (PyLong_Check(o))
+	  $1[i] = (uchar)PyLong_AsLong(o);
 	else {
 	  PyErr_SetString(PyExc_TypeError,"list must contain ints");
 	  free($1);
diff --git a/swig/Fl_JPEG_Image.i b/swig/Fl_JPEG_Image.i
index 61348c5..f25b88b 100755
--- a/swig/Fl_JPEG_Image.i
+++ b/swig/Fl_JPEG_Image.i
@@ -37,8 +37,8 @@ The class supports grayscale and color (RGB) JPEG image files.
       $1 = (uchar *) malloc((size+1)*sizeof(char));
       for (i = 0; i < size; i++) {
 	PyObject *o = 	PyList_GetItem($input,i);
-	if (PyInt_Check(o))
-	  $1[i] = (uchar)PyInt_AsLong(o);
+	if (PyLong_Check(o))
+	  $1[i] = (uchar)PyLong_AsLong(o);
 	else {
 	  PyErr_SetString(PyExc_TypeError,"list must contain ints");
 	  free($1);
diff --git a/swig/Fl_Menu_.i b/swig/Fl_Menu_.i
index 2a232ed..138a0a0 100644
--- a/swig/Fl_Menu_.i
+++ b/swig/Fl_Menu_.i
@@ -74,16 +74,14 @@ DEFINE_CALLBACK(Fl_Menu_)
 
 	int add(PyObject *lObj, PyObject *sObj, PyObject *cObj, PyObject* uObj=0, PyObject* fObj=0) {
 
-		//char *pyLabel=PyString_AsString(lObj);
-		//char* pyLabel = SWIG_Python_str_AsChar(lObj);
                 const char* pyLabel = PyUnicode_AsUTF8(lObj);
 
-		int shortcut=PyInt_AsLong(sObj);
+		int shortcut=PyLong_AsLong(sObj);
 		PyObject *callback=cObj;
 		PyObject *userData=uObj;
 		int flags=0;
 		if (fObj)
-		   flags=PyInt_AsLong(fObj);
+		   flags=PyLong_AsLong(fObj);
 		Fl_Callback *callback_=(Fl_Callback*)0;
 		void *user_data_=0;
 		
diff --git a/swig/Fl_PNG_Image.i b/swig/Fl_PNG_Image.i
index 93ba2cd..027dc50 100755
--- a/swig/Fl_PNG_Image.i
+++ b/swig/Fl_PNG_Image.i
@@ -37,8 +37,8 @@ full-color images and handles color- and alpha-based transparency.
       $1 = (uchar *) malloc((size+1)*sizeof(char));
       for (i = 0; i < size; i++) {
 	PyObject *o = 	PyList_GetItem($input,i);
-	if (PyInt_Check(o))
-	  $1[i] = (uchar)PyInt_AsLong(o);
+	if (PyLong_Check(o))
+	  $1[i] = (uchar)PyLong_AsLong(o);
 	else {
 	  PyErr_SetString(PyExc_TypeError,"list must contain ints");
 	  free($1);
diff --git a/swig/Fl_Pixmap.i b/swig/Fl_Pixmap.i
index 521efa5..a94a5e7 100644
--- a/swig/Fl_Pixmap.i
+++ b/swig/Fl_Pixmap.i
@@ -27,11 +27,9 @@ The Fl_Pixmap class supports caching and drawing of colormap (pixmap) images, in
 %#if PY_VERSION_HEX>=0x03000000
       if (PyUnicode_Check(o))
 %#else  
-      if (PyString_Check(o))
+      if (PyBytes_Check(o))
 %#endif
       {
-	 //$1[i] = PyString_AsString(PyList_GetItem($input,i));
-	 //$1[i] = SWIG_Python_str_AsChar(PyList_GetItem($input,i));
          $1[i] = const_cast<char*>(PyUnicode_AsUTF8(PyList_GetItem($input,i)));
       }
       else {
diff --git a/swig/Fl_Preferences.i b/swig/Fl_Preferences.i
index f8c477b..3ee1971 100755
--- a/swig/Fl_Preferences.i
+++ b/swig/Fl_Preferences.i
@@ -41,7 +41,7 @@ stored in seperate files; see the getUserdataPath() method.
 
 // typemap to map output of Fl_Button.value from char to int
 %typemap(out) char {
-    $result = PyInt_FromLong( (long)$1);
+    $result = PyLong_FromLong( (long)$1);
 }
 class FL_EXPORT Fl_Preferences 
 {
diff --git a/swig/Fl_Text_Display.i b/swig/Fl_Text_Display.i
index 5f10327..6ff6f77 100755
--- a/swig/Fl_Text_Display.i
+++ b/swig/Fl_Text_Display.i
@@ -54,11 +54,11 @@ if len(args) > 0 and args[0] != None:
       PyObject *o = PyList_GetItem($input,i);
       if (PyList_Check(o)) {
 	Py_ssize_t item_size = PyList_Size(o);
-	$1[i].color = (Fl_Color)PyInt_AsLong(PyList_GetItem(o,0));
-	$1[i].font = (Fl_Font)PyInt_AsLong(PyList_GetItem(o,1));
-	$1[i].size = PyInt_AsLong(PyList_GetItem(o,2));
+	$1[i].color = (Fl_Color)PyLong_AsLong(PyList_GetItem(o,0));
+	$1[i].font = (Fl_Font)PyLong_AsLong(PyList_GetItem(o,1));
+	$1[i].size = PyLong_AsLong(PyList_GetItem(o,2));
 	if (item_size > 3)
-	  $1[i].attr = PyInt_AsLong(PyList_GetItem(o,3));
+	  $1[i].attr = PyLong_AsLong(PyList_GetItem(o,3));
       }
     }
   }
diff --git a/swig/Fl_Tree_Item.i b/swig/Fl_Tree_Item.i
index 9d154e0..9fcdff5 100644
--- a/swig/Fl_Tree_Item.i
+++ b/swig/Fl_Tree_Item.i
@@ -18,7 +18,7 @@ CHANGE_OWNERSHIP(Fl_Tree_Item)
 
 // typemap to map output of Fl_Button.valueFl_Tree_Item.is_selected from char to int
 %typemap(out) char {
-    $result = PyInt_FromLong( (long)$1);
+    $result = PyLong_FromLong( (long)$1);
 }
 
 
diff --git a/swig/WindowShowTypemap.i b/swig/WindowShowTypemap.i
index 6aacc61..236b2d0 100644
--- a/swig/WindowShowTypemap.i
+++ b/swig/WindowShowTypemap.i
@@ -10,10 +10,8 @@
 %#if PY_VERSION_HEX>=0x03000000
       if (PyUnicode_Check(o))
 %#else  
-      if (PyString_Check(o))
+      if (PyBytes_Check(o))
 %#endif
-	//$1[i] = PyString_AsString(PyList_GetItem($input,i));
-	//$1[i] = SWIG_Python_str_AsChar(PyList_GetItem($input,i));
         $1[i] = const_cast<char*>(PyUnicode_AsUTF8(PyList_GetItem($input,i)));
       else {
 	PyErr_SetString(PyExc_TypeError,"list must contain strings");
@@ -51,11 +49,9 @@ void show(PyObject *count = 0, PyObject *data = 0)
 %#if PY_VERSION_HEX>=0x03000000
         if (PyUnicode_Check(o))
 %#else  
-        if (PyString_Check(o))
+        if (PyBytes_Check(o))
 %#endif
-          //tmp[i] = SWIG_Python_str_AsChar(PyList_GetItem(count,i));
           tmp[i] = const_cast<char*>(PyUnicode_AsUTF8(PyList_GetItem(count,i)));
-	  //tmp[i] = PyString_AsString(PyList_GetItem(count,i));
 	else {
 	  PyErr_SetString(PyExc_TypeError,"list must contain strings");
 	  free(tmp);
@@ -69,7 +65,7 @@ void show(PyObject *count = 0, PyObject *data = 0)
   }
   else {
     if (PyList_Check(data)) {
-      int size = PyInt_AsLong(count);
+      int size = PyLong_AsLong(count);
       int i = 0;
       char** tmp = (char **) malloc((size+1)*sizeof(char *));
       for (i = 0; i < size; i++) {
@@ -77,11 +73,9 @@ void show(PyObject *count = 0, PyObject *data = 0)
 %#if PY_VERSION_HEX>=0x03000000
         if (PyUnicode_Check(o))
 %#else  
-        if (PyString_Check(o))
+        if (PyBytes_Check(o))
 %#endif
-          //tmp[i] = SWIG_Python_str_AsChar(PyList_GetItem(data,i));
           tmp[i] = const_cast<char*>(PyUnicode_AsUTF8(PyList_GetItem(data,i)));
-	  //tmp[i] = PyString_AsString(PyList_GetItem(data,i));
 	else {
 	  PyErr_SetString(PyExc_TypeError,"list must contain strings");
 	  free(tmp);
diff --git a/swig/fl_draw.i b/swig/fl_draw.i
index 0706902..5b40619 100644
--- a/swig/fl_draw.i
+++ b/swig/fl_draw.i
@@ -29,8 +29,8 @@
            $1 = (uchar *) malloc((size+1)*sizeof(char));
            for (i = 0; i < size; i++) {
 		PyObject *o = 	PyList_GetItem($input,i);
-             if (PyInt_Check(o))
-               $1[i] = (char)PyInt_AsLong(o);
+             if (PyLong_Check(o))
+               $1[i] = (char)PyLong_AsLong(o);
              else {
                PyErr_SetString(PyExc_TypeError,"list must contain ints");
                free($1);
diff --git a/swig/gl.i b/swig/gl.i
index 81f5885..080b62b 100644
--- a/swig/gl.i
+++ b/swig/gl.i
@@ -67,8 +67,8 @@ void  glVertex3f( float x, float y, float z );
       $1 = (uchar *) malloc((size+1)*sizeof(char));
       for (i = 0; i < size; i++) {
 	PyObject *o = 	PyList_GetItem($input,i);
-	if (PyInt_Check(o))
-	  $1[i] = (uchar)PyInt_AsLong(o);
+	if (PyLong_Check(o))
+	  $1[i] = (uchar)PyLong_AsLong(o);
 	else {
 	  PyErr_SetString(PyExc_TypeError,"list must contain ints");
 	  free($1);
diff --git a/swig/setMenu.i b/swig/setMenu.i
index 4067783..104be80 100644
--- a/swig/setMenu.i
+++ b/swig/setMenu.i
@@ -113,7 +113,7 @@ PyObject *setMenu(PyObject *self, PyObject *args)
 #if PY_VERSION_HEX>=0x03000000
 	if (!PyUnicode_Check(thisPtrString))
 #else  
-        if (!PyString_Check(thisPtrString))
+        if (!PyBytes_Check(thisPtrString))
 #endif
 	{
 			printf( "no get this str\n");
@@ -121,8 +121,6 @@ PyObject *setMenu(PyObject *self, PyObject *args)
 	}
 
 	Fl_Menu_ *theMenu;
-	//char *thisPtrAsCString = PyString_AsString(thisPtrString);
-	//SWIG_GetPtr( thisPtrAsCString, (void **)&theMenu, "_Fl_Menu_p");
 	SWIG_ConvertPtr(thisPtrString, (void **)&theMenu, SWIGTYPE_p_Fl_Menu_, 0);
 
 	Fl_Menu_Item *theMenuItems = createFl_Menu_Item_Array( NULL, menuList);
diff --git a/setup.py b/setup.py
index 09abc04..755ded1 100755
--- a/setup.py
+++ b/setup.py
@@ -145,7 +145,7 @@ elif sys.platform == 'darwin':
         osx_arch = "ppc"
 
     compile_arg_list=['-arch', osx_arch]
-    link_arg_list=['-stdlib=libc++', '-arch', osx_arch, '-framework','ApplicationServices','-framework','Carbon','-framework', 'Cocoa', '-framework','OpenGL','-framework','AGL','-rpath', fltk_lib_dir]
+    link_arg_list=['-stdlib=libc++', '-arch', osx_arch, '-framework','ApplicationServices','-framework','Carbon','-framework', 'Cocoa', '-framework','OpenGL','-rpath', fltk_lib_dir]
 
 else:
     print("Platform not officially supported!")
diff --git a/swig/fltk.i b/swig/fltk.i
index e9f952b..8ea7f0e 100644
--- a/swig/fltk.i
+++ b/swig/fltk.i
@@ -20,6 +20,14 @@ graphical user interfaces."
 %feature("nodirector") Fl_EPS_File_Surface;
 %feature("nodirector") Fl_Display_Device;
 
+// SWIG bug swig/swig#3279: built with clang at -O2 and above, a director
+// can reject None for a pointer result. FLTK's send() calls as_window() on
+// the widget, so on macOS a Python subclass of a non-window widget aborts.
+// Python code has no reason to override these three
+%feature("nodirector") as_group;
+%feature("nodirector") as_window;
+%feature("nodirector") as_gl_window;
+
 %feature("compactdefaultargs");
 
 %feature("director:except") {
