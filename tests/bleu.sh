#!/bin/bash
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d "${TMPDIR:-/tmp}/bleu-test.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/tool dir" "$tmp/corpus"
cp "$root/bleu.sh" "$tmp/tool dir/bleu.sh"

# Use a stand-in for the separately distributed scorer. Verify that input
# paths were resolved relative to the caller and the XML roles are intact.
cat > "$tmp/tool dir/mteval-v14.pl" <<'SCORER'
#!/bin/bash
set -eu
[[ $1 == -r && $3 == -s && $5 == -t ]] || exit 1
grep -q '<refset ' "$2"
grep -q '>reference</seg>' "$2"
grep -q '<srcset ' "$4"
grep -q '>source</seg>' "$4"
grep -q '<tstset ' "$6"
grep -q '>translation</seg>' "$6"
echo 'NIST score = 1.00 BLEU score = 0.75'
SCORER
chmod +x "$tmp/tool dir/mteval-v14.pl"

cd "$tmp/corpus"
printf 'source\n' > src
printf 'reference\n' > ref
printf 'translation\n' > test
score=$(bash "../tool dir/bleu.sh" src ref test)
[[ $score == 0.75 ]] || { echo "Unexpected BLEU score: $score" >&2; exit 1; }
mv src "source file"
score=$(bash "../tool dir/bleu.sh" "source file" ref test)
[[ $score == 0.75 ]] || { echo "Unexpected BLEU score: $score" >&2; exit 1; }
[[ -z $(find . -name '*.xml' -print) ]] || exit 1

mkdir "$tmp/bin"
mv "$tmp/tool dir/mteval-v14.pl" "$tmp/bin/"
score=$(PATH="$tmp/bin:$PATH" bash "../tool dir/bleu.sh" "source file" ref test)
[[ $score == 0.75 ]] || exit 1
mv "$tmp/bin/mteval-v14.pl" "$tmp/tool dir/"

# A scorer failure must not be masked by output filtering or cleanup.
printf '#!/bin/bash\nexit 1\n' > "$tmp/tool dir/mteval-v14.pl"
if bash "../tool dir/bleu.sh" "source file" ref test; then
  echo 'Expected scorer failure' >&2
  exit 1
fi
echo 'BLEU wrapper checks passed'
