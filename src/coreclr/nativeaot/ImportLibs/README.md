Import libraries for the Windows DLLs that bflat links against. They are built from the .def files
in this directory and shipped in the bflat-libs-windows-* archives, so bflat doesn't need the
Windows SDK.

The .def files were dumped from the 10.0.26100.0 Windows Kit with:

```
./generate.ps1 -SdkLibPath "C:\Program Files (x86)\Windows Kits\10\Lib\10.0.26100.0\um"
```

Run it from a Visual Studio developer prompt (it needs dumpbin.exe). To add a library, add it to
both `$libs` in generate.ps1 and `IMPORT_LIBS` in CMakeLists.txt.

On x86, imports use a decorated symbol (`_WaitOnAddress@16`, `@Foo@8`, C++ names) but usually an
undecorated DLL name (`WaitOnAddress`). A .def file alone can't express that, but lib.exe produces
it when it is also given an object file defining the decorated symbols (see "Building an Import
Library and Export File" in the MSVC docs). So the x86 directory also has a stub .asm per library;
only the symbol names matter, and the stub code isn't included in the import library.
