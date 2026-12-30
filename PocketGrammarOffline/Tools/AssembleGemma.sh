#!/bin/sh
# Package a complete offline model in the built app. Never write to the checkout.
set -eu
export LC_ALL=C
src="${SRCROOT:?Missing Xcode project root}/Models"
out="${SCRIPT_OUTPUT_FILE_0:?Missing Xcode resource directory}"
case "$out" in
    /*/Gemma) ;;
    *) echo "error: Expected an absolute Gemma output directory." >&2; exit 1 ;;
esac
if [ "$out" = "$src/Gemma" ]; then
    echo "error: Output directory must be outside the model sources." >&2
    exit 1
fi
/bin/mkdir -p "$out"
for file in config.json added_tokens.json special_tokens_map.json tokenizer_config.json model.safetensors.index.json Notice License.md Terms.md Prohibited-Use.md ThirdPartyNotices.txt Checksums.sha256; do
    /bin/cp -f "$src/Gemma/$file" "$out/$file"
done

assemble() {
    name="$1"
    count="$2"
    target="$3"
    set --
    index=0
    while [ "$index" -lt "$count" ]; do
        part=$(printf '%s/Weights/%s.%03d' "$src" "$name" "$index")
        if [ ! -s "$part" ]; then
            echo "error: Missing Gemma part $part. Extract the complete repository ZIP." >&2
            exit 1
        fi
        set -- "$@" "$part"
        index=$((index + 1))
    done
    /bin/cat "$@" > "$out/$target"
}

assemble tokenizer 6 tokenizer.json
assemble model 123 model.safetensors
cd "$out"
if ! /usr/bin/shasum -a 256 -c Checksums.sha256; then
    echo "error: Gemma integrity check failed. Extract a complete, unmodified checkout." >&2
    exit 1
fi
