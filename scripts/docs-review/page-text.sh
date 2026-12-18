#!/usr/bin/env bash
# Prints the prose of a served docs page: the text of its <main> element (the whole file when it has
# none) with code blocks, scripts, styles, navigation and the page footer removed, tags stripped, the
# common entities decoded and blank runs collapsed. Code is not read by the review.
#   scripts/docs-review/page-text.sh FILE.html
# Exit: 0, 2 usage or an unreadable file.
set -euo pipefail

file="${1:-}"
[[ -f "$file" ]] || { echo "usage: page-text.sh FILE.html" >&2; exit 2; }

perl -0777 -ne '
  my $h = $_;
  $h = $1 if $h =~ m{<main\b[^>]*>(.*)</main>}si;
  $h =~ s{<(script|style|nav|footer|pre|svg|template)\b.*?</\1>}{ }gsi;
  $h =~ s{<!--.*?-->}{ }gs;
  $h =~ s{</(p|div|li|ul|ol|h[1-6]|tr|table|section|article|blockquote|dd|dt|dl)\s*>}{\n\n}gi;
  $h =~ s{<br\s*/?>}{\n}gi;
  $h =~ s{<[^>]*>}{}gs;
  $h =~ s/&nbsp;/ /g; $h =~ s/&lt;/</g; $h =~ s/&gt;/>/g; $h =~ s/&quot;/"/g; $h =~ s/&#39;|&apos;/\x27/g; $h =~ s/&amp;/&/g;
  $h =~ s/[ \t]+/ /g; $h =~ s/ *\n */\n/g; $h =~ s/\n{3,}/\n\n/g; $h =~ s/^\s+|\s+$//g;
  print "$h\n" if length $h;
' "$file"
