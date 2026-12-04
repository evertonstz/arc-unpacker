# arc-unpack on Linux

arc-unpack is a Windows program, and the codecs a repack brings (`unarc.dll`, the `cls-*.dll`
codecs, xtool, srep, lolz, …) are Windows programs too. On Linux all of them run under
[Wine](https://www.winehq.org/), and the command line works there as it does on Windows,
without a display: an install runs the repack's own steps and checks every file, as on Windows.

Tested with Wine 11.17 (staging, WoW64) on Fedora 44 (Bazzite) with Dead Cells: 2582 files,
all CRC-verified, the repack's `builder.exe` step included, every file matching the repack's MD5
list. The window (`arc-unpack-gui.exe`) hasn't been tried.

## Install a repack

1. Install Wine with 32-bit support (WoW64): the repack's `unarc.dll` and some of its codecs
   are 32-bit. Check it with
   `wine 'C:\windows\syswow64\cmd.exe' /c echo ok`, which prints `ok`.
2. Download **`arc-unpack.exe`** from the [latest release](https://github.com/JoeyKhd/arc-unpacker/releases/latest).
3. Install:

   ```sh
   wine arc-unpack.exe install ~/Downloads/"Some Game [FitGirl Repack]" ~/Games/SomeGame
   ```

   Linux paths work as they are. Wine prints diagnostics of its own (`fixme:`, `MESA-EGL:`); set
   `WINEDEBUG=-all` to hide them.

- `wine arc-unpack.exe script "<repack>"` lists the parts and the steps an install takes, without
  installing. `install … --components text,bonus` installs only the parts named (the names in
  the first column of that list); without it, what a default install selects, plus the optional
  parts whose archives were downloaded.
- Nothing asks for administrator rights. On Windows, codecs that create `Global\` shared memory
  need them; Wine doesn't check that right, so arc-unpack runs them straight away.
- Leave out `--runtimes`: Wine brings its own DirectX and Visual C++ runtimes, and installing
  Microsoft's needs an administrator terminal.
- To run the game, point Wine, Proton, Lutris, Heroic or Steam ("Add a Non-Steam Game") at its
  `.exe` in the game folder.

## When 32-bit programs don't start

If Wine fails on every 32-bit program with

```
err:virtual:map_image_into_view failed to set 60000020 protection on L"\\??\\C:\\windows\\syswow64\\ntdll.dll" section .text, noexec filesystem?
```

look for an SELinux denial (`sudo ausearch -m avc -ts recent`). On Fedora's atomic desktops
(Silverblue, Kinoite, Bazzite, …), whose `/usr` is a composefs (overlayfs) mount, a Wine
installed in `/usr` is denied like this:

```
avc:  denied  { execmod } … scontext=system_u:system_r:kernel_t:s0 tcontext=system_u:object_r:lib_t:s0 tclass=file
```

Since the kernel's overlayfs checks for SELinux (commit 82544d36b172, "selinux: fix overlayfs
mmap() and mprotect() access checks"), mapping a file from an overlayfs also checks the mounter
(the kernel, which mounted `/usr` at boot) for `execmod`, which Wine's 32-bit DLLs need for their
relocations. Either run a Wine that isn't in `/usr` (Proton, or a Wine build in your home folder),
or allow that one check with a local policy module:

```sh
echo '(allow kernel_t lib_t (file (execmod)))' > /tmp/wine-composefs.cil
sudo semodule -i /tmp/wine-composefs.cil      # remove it with: sudo semodule -r wine-composefs
```

## Build on Linux

`build-linux.sh` builds the Windows binaries into `dist/`, as `build.ps1` does on Windows, with
[cargo-xwin](https://github.com/rust-cross/cargo-xwin) (it downloads the MSVC CRT and Windows SDK
on first use, under Microsoft's licence):

```sh
# clang, lld and llvm (clang-cl, lld-link, llvm-lib, llvm-rc), e.g. on Fedora:
sudo dnf install clang lld llvm
cargo install --locked cargo-xwin
./build-linux.sh
```

The x64 LZMA decoder takes the LZMA SDK's C loop in this build: cargo-xwin's `llvm-ml` doesn't
take the SDK's MASM decode loop, which the Windows build uses.
