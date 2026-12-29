sign_app() {
    local pkg="$1"
    for lib in "$pkg"/Contents/MacOS/*.dylib; do
        codesign --force --sign - --timestamp=none "$lib"
    done
    codesign --force --sign - --timestamp=none "$pkg"
    codesign --verify --deep --strict --verbose=2 "$pkg"
}
