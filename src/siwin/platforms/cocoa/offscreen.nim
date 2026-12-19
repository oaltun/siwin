import std/dynlib
import pkg/darwin/opengl/cgltypes
import pkg/darwin/app_kit
import ../../[siwindefs]
import ../any/window
import ./window as cocoaWindow

{.passL: "-framework OpenGL".}

let openGlFramework = loadLib("/System/Library/Frameworks/OpenGL.framework/OpenGL")
siwin_loadDynlibIfExists openGlFramework:
  proc CGLGetCurrentContext(): CGLContextObj {.raises: [].}
  proc CGLSetCurrentContext(context: CGLContextObj): cint {.raises: [].}
  proc CGLRetainContext(context: CGLContextObj): CGLContextObj {.raises: [].}
  proc CGLReleaseContext(context: CGLContextObj) {.raises: [].}

type
  InvisibleOpenglWindowCocoa* = ref InvisibleOpenglWindowCocoaObj
  InvisibleOpenglWindowCocoaObj = object of Window
    handle: NSWindow
    openglView: NSOpenGLView
    ctx: CGLContextObj
    globals: SiwinGlobalsCocoa

proc `=destroy`(window: InvisibleOpenglWindowCocoaObj) {.siwin_destructor.} =
  if window.handle != nil:
    close window.handle
  if window.ctx != nil:
    CGLReleaseContext(window.ctx)

proc newOpenglContextCocoa*(globals: SiwinGlobalsCocoa): InvisibleOpenglWindowCocoa =
  new result
  result.globals = globals

  # Create an invisible window (1x1, positioned off-screen)
  let frame = NSMakeRect(-1000, -1000, 1, 1)
  result.handle = cast[NSWindow](cocoaWindow.windowClass.alloc()).initWithContentRect(
    frame,
    NSWindowStyleMaskBorderless,
    NsBackingStoreBuffered,
    false
  )
  result.handle.setReleasedWhenClosed(false)

  # Create OpenGL pixel format attributes
  let pixelFormatAttribs = [
    NSOpenGLPFADoubleBuffer,
    NSOpenGLPFAAccelerated,
    NSOpenGLPFAColorSize, 32,
    NSOpenGLPFAAlphaSize, 8,
    NSOpenGLPFADepthSize, 24,
    NSOpenGLPFAStencilSize, 8,
    NSOpenGLPFAOpenGLProfile, NSOpenGLProfileVersion4_1Core,
    0
  ]
  let pixelFormat = NSOpenGLPixelFormat.alloc().initWithAttributes(
    pixelFormatAttribs[0].unsafeAddr
  )

  # Create NSOpenGLView
  result.openglView = cast[NSOpenGLView](cocoaWindow.openglViewClass.alloc()).initWithFrame(
    result.handle.contentView.frame,
    pixelFormat
  )

  result.handle.setContentView(cast[NSView](result.openglView))

  # Get the CGL context
  result.openglView.openGLContext.makeCurrentContext()
  result.ctx = CGLGetCurrentContext()
  if result.ctx == nil:
    raise OSError.newException("Failed to create CGL context")

method makeCurrent*(window: InvisibleOpenglWindowCocoa) =
  if window.ctx != nil:
    discard CGLSetCurrentContext(window.ctx)