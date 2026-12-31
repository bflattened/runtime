project(importlibs)

# Import libraries for the Windows DLLs that bflat links against. See README.md.
if (CLR_CMAKE_HOST_ARCH_AMD64)
  set(LIB_MACHINE_FLAG x64)
elseif (CLR_CMAKE_HOST_ARCH_ARM64)
  set(LIB_MACHINE_FLAG arm64)
elseif (CLR_CMAKE_HOST_ARCH_I386)
  set(LIB_MACHINE_FLAG x86)
else()
  return()
endif()

# Keep in sync with $libs in generate.ps1.
set(IMPORT_LIBS
  advapi32
  bcrypt
  crypt32
  d3d11
  dxgi
  gdi32
  iphlpapi
  kernel32
  mswsock
  ncrypt
  normaliz
  ntdll
  ole32
  oleaut32
  secur32
  shell32
  synchronization
  user32
  version
  ws2_32
)

foreach(IMPORT_LIB ${IMPORT_LIBS})
  set(DEF_FILE ${CMAKE_CURRENT_SOURCE_DIR}/${LIB_MACHINE_FLAG}/${IMPORT_LIB}.def)
  set(LIB_INPUTS)
  if (LIB_MACHINE_FLAG STREQUAL x86)
    # x86 imports use decorated symbols (_WaitOnAddress@16) with undecorated DLL names (WaitOnAddress).
    # lib.exe only produces those when an object file defines the decorated symbol for each .def entry.
    set(STUB_ASM ${CMAKE_CURRENT_SOURCE_DIR}/x86/${IMPORT_LIB}.asm)
    set(STUB_OBJ ${CMAKE_CURRENT_BINARY_DIR}/${IMPORT_LIB}_stubs.obj)
    add_custom_command(
      OUTPUT ${STUB_OBJ}
      COMMAND ${CMAKE_ASM_MASM_COMPILER} /nologo /c /Cp /Fo${STUB_OBJ} ${STUB_ASM}
      DEPENDS ${STUB_ASM}
      VERBATIM)
    set(LIB_INPUTS ${STUB_OBJ})
  endif()
  add_custom_command(
    OUTPUT ${IMPORT_LIB}.lib
    COMMAND lib.exe /nologo /machine:${LIB_MACHINE_FLAG} /def:${DEF_FILE} /out:${IMPORT_LIB}.lib ${LIB_INPUTS}
    DEPENDS ${DEF_FILE} ${LIB_INPUTS}
    VERBATIM)
  add_custom_target(importlib_${IMPORT_LIB} ALL
    DEPENDS ${IMPORT_LIB}.lib
    VERBATIM)
  add_dependencies(nativeaot importlib_${IMPORT_LIB})
  install(FILES ${CMAKE_CURRENT_BINARY_DIR}/${IMPORT_LIB}.lib DESTINATION aotsdk COMPONENT nativeaot)
endforeach()
