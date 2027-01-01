#!/bin/bash

SRC=$1
REF=$2
TEST=$3

if [[ $# -ne 3 ]]
then
  echo "Error: Wrong number of parameters"
  echo "USAGE: bleu.sh source reference test"
  exit 1
fi

set -eo pipefail

# Resolve the external scorer without changing how caller-relative inputs work.
scorer="$(dirname -- "${BASH_SOURCE[0]}")/mteval-v14.pl"
if [[ ! -x "$scorer" ]]; then
  scorer=$(command -v mteval-v14.pl) || {
    echo "Error: put mteval-v14.pl next to bleu.sh or on PATH" >&2
    exit 1
  }
fi

function gen_xml_file {
  # $1=infile
  # $2=tstset|srcset|refset
  # $3=outfile
  # $4=sysid

  echo "<?xml version=\"1.0\" encoding=\"UTF-8\"?>" > "$3"
  echo "<!DOCTYPE mteval SYSTEM \"ftp://jaguar.ncsl.nist.gov/mt/resources/mteval-xml-v1.3.dtd\">" >> "$3"
  echo "<mteval>" >> "$3"

  echo "<"$2" setid=\"mteval-01\" srclang=\"Source\" trglang=\"Target\" refid=\""$4"\" sysid=\""$4"\">" >> "$3"

  echo "<doc docid=\"01\" genre=\"genre\">" >> "$3"
  sed 's/\&//g' < "$1" | awk 'BEGIN{id=1}{print "<p><seg id=\""id"\">"$0"</seg></p>"; id++}' >> "$3"
  echo "</doc>" >> "$3"
  echo "</"$2">" >> "$3"

  echo "</mteval>" >> "$3"
}

tmp=$(mktemp -d "${TMPDIR:-/tmp}/bleu.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT

gen_xml_file "$SRC" "srcset" "$tmp/src.xml" "SYS"
gen_xml_file "$TEST" "tstset" "$tmp/test.xml" "SYS"
gen_xml_file "$REF" "refset" "$tmp/ref.xml" "SYS"

"$scorer" -r "$tmp/ref.xml" -s "$tmp/src.xml" -t "$tmp/test.xml" | grep "BLEU score" | awk '{print $8}'
