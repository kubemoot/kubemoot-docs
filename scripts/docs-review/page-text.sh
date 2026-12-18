#!/usr/bin/env bash
# Prints the prose of a served docs page: the text of its <main> element (the whole file when it has
# none) with code blocks, scripts, styles, navigation and the page footer removed, tags stripped, the
# common entities decoded and blank runs collapsed. Code is not read by the review.
#   scripts/docs-review/page-text.sh FILE.html
# Exit: 0, 2 usage or an unreadable file.
set -euo pipefail

file="${1:-}"
[[ -f "$file" ]] || { echo "usage: page-text.sh FILE.html" >&2; exit 2; }

# No regular expression here can backtrack on page text: tags, blocks and comments are found with index.
perl -0777 -ne '
  my $h = $_;
  # The <main> element: from the end of its opening tag to its closing tag (or the end of the file).
  my $l = lc $h;
  my $m = index($l, "<main");
  if ($m >= 0) {
    my $gt = index($h, ">", $m);
    if ($gt >= 0) {
      my $end = rindex($l, "</main");
      $h = substr($h, $gt + 1, ($end > $gt ? $end - $gt - 1 : length($h) - $gt - 1));
    }
  }
  # Elements whose content is not prose: dropped from the opening tag to the closing tag, or to the end when unclosed.
  for my $tag (qw(script style nav footer pre svg template)) {
    my $from = 0;
    while (1) {
      $l = lc $h;
      my $i = index($l, "<$tag", $from);
      last if $i < 0;
      my $next = substr($l, $i + length($tag) + 1, 1);
      if ($next =~ /[a-z0-9-]/) { $from = $i + 1; next; }
      my $c = index($l, "</$tag", $i);
      my $stop = length($h);
      if ($c >= 0) { my $gt = index($h, ">", $c); $stop = $gt >= 0 ? $gt + 1 : length($h); }
      substr($h, $i, $stop - $i) = " ";
      $from = $i;
    }
  }
  # Comments.
  while ((my $i = index($h, "<!--")) >= 0) {
    my $e = index($h, "-->", $i + 4);
    substr($h, $i, ($e >= 0 ? $e + 3 : length($h)) - $i) = " ";
  }
  # Tags: a closing block tag or a break becomes a line break, any other tag is dropped; an unclosed tag ends the text.
  my %block = map { $_ => 1 } qw(p div li ul ol h1 h2 h3 h4 h5 h6 tr table section article blockquote dd dt dl);
  my $out = "";
  my $pos = 0;
  while ((my $i = index($h, "<", $pos)) >= 0) {
    $out .= substr($h, $pos, $i - $pos);
    my $gt = index($h, ">", $i);
    if ($gt < 0) { $pos = length($h); last; }
    my $tagtext = lc substr($h, $i + 1, $gt - $i - 1);
    my ($closing, $name) = (substr($tagtext, 0, 1) eq "/", $tagtext);
    $name =~ s/^\/?\s*//;
    $name = (split /[\s\/]/, $name, 2)[0] // "";
    if ($closing && $block{$name}) { $out .= "\n\n"; }
    elsif (!$closing && $name eq "br") { $out .= "\n"; }
    $pos = $gt + 1;
  }
  $out .= substr($h, $pos) if $pos < length($h);
  $h = $out;
  $h =~ s/&nbsp;/ /g; $h =~ s/&lt;/</g; $h =~ s/&gt;/>/g; $h =~ s/&quot;/"/g; $h =~ s/&#39;|&apos;/\x27/g; $h =~ s/&amp;/&/g;
  $h =~ s/[ \t]+/ /g; $h =~ s/ *\n */\n/g; $h =~ s/\n{3,}/\n\n/g; $h =~ s/^\s+|\s+$//g;
  print "$h\n" if length $h;
' "$file"
