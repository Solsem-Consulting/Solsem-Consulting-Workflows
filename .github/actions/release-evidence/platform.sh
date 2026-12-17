# Sourced by create-evidence.sh and verify-evidence.sh so they run the same on Linux,
# Windows (Git Bash), and macOS (bash 3.2).

# macOS has shasum instead of sha256sum. Git Bash prints "<hash> *<file>" (binary mode);
# normalize_sums turns that into the "<hash>  <file>" form that SHA256SUMS uses.
if command -v sha256sum > /dev/null 2>&1; then
  sha256_cmd=(sha256sum)
else
  sha256_cmd=(shasum -a 256)
fi
normalize_sums() {
  sed 's/^\([0-9a-f]\{64\}\) \*/\1  /'
}
sha256() {
  "${sha256_cmd[@]}" "$@" | normalize_sums
}

# Paths inside the scripts are POSIX paths; native Windows tools (syft.exe, cosign.exe)
# get Windows paths. Without cygpath (Linux, macOS) both return the path unchanged.
posix_path() {
  if command -v cygpath > /dev/null 2>&1; then
    cygpath -u "$1"
  else
    printf '%s\n' "$1"
  fi
}
native_path() {
  if command -v cygpath > /dev/null 2>&1; then
    cygpath -w "$1"
  else
    printf '%s\n' "$1"
  fi
}

# Unpacks a whole zip archive into a directory. Git Bash on windows-latest has no unzip,
# so Windows falls back to its own bsdtar (System32\tar.exe; Git's GNU tar cannot read zip),
# then to PowerShell's Expand-Archive.
extract_zip() { # archive, target directory
  mkdir -p "$2"
  if command -v unzip > /dev/null 2>&1; then
    unzip -q -o "$1" -d "$2"
    return
  fi
  if command -v cygpath > /dev/null 2>&1; then
    local windows_tar
    windows_tar="$(cygpath -u "$(cygpath -W)")/System32/tar.exe"
    if [ -x "$windows_tar" ]; then
      "$windows_tar" -xf "$(native_path "$1")" -C "$(native_path "$2")"
      return
    fi
  fi
  if command -v pwsh > /dev/null 2>&1; then
    ZIP_ARCHIVE="$(native_path "$1")" ZIP_TARGET="$(native_path "$2")" pwsh -NoProfile -NonInteractive -Command \
      '$ErrorActionPreference = "Stop"; Expand-Archive -LiteralPath $env:ZIP_ARCHIVE -DestinationPath $env:ZIP_TARGET -Force'
    return
  fi
  echo "::error::Cannot unpack $(basename "$1"): no unzip, Windows tar.exe, or pwsh found." >&2
  return 1
}
