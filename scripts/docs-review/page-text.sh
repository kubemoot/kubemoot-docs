#!/usr/bin/env bash
# Prints the prose of a served docs page: the text of its <main> element (the whole file when it has
# none) with code blocks, scripts, styles, navigation and the page footer removed, tags stripped, the
# named and numeric entities Hugo writes decoded, the cells of a table row separated by " | " and
# blank runs collapsed. Code is not read by the review.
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
  my $cells = 0;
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
    elsif (!$closing && $name eq "tr") { $cells = 0; }
    if (!$closing && ($name eq "td" || $name eq "th") && $cells++) {
      chop $out while length($out) && substr($out, -1) =~ /\s/;
      $out .= " | ";
    }
    $pos = $gt + 1;
  }
  $out .= substr($h, $pos) if $pos < length($h);
  $h = $out;
  # Entities, decoded in one pass so an escaped entity stays as written. The input is read as bytes,
  # so a code point is written as UTF-8. A name not listed here and an impossible number are kept.
  my %named = (
    nbsp => 32, lt => 60, gt => 62, quot => 34, apos => 39, amp => 38, lsquo => 0x2018, rsquo => 0x2019,
    ldquo => 0x201C, rdquo => 0x201D, laquo => 0xAB, raquo => 0xBB, hellip => 0x2026, ndash => 0x2013,
    mdash => 0x2014,
  );
  my $decode = sub {
    my ($ref) = @_;
    my $cp = substr($ref, 0, 1) ne "#" ? $named{$ref}
      : lc(substr($ref, 1, 1)) eq "x" ? hex(substr($ref, 2)) : substr($ref, 1) + 0;
    return "&$ref;" if !$cp || $cp > 0x10FFFF || ($cp >= 0xD800 && $cp <= 0xDFFF);
    my $char = chr($cp == 160 ? 32 : $cp);
    utf8::encode($char);
    return $char;
  };
  $h =~ s/&(#[0-9]{1,7}|#[xX][0-9a-fA-F]{1,6}|[a-zA-Z]{2,8});/$decode->($1)/ge;
  $h =~ s/[ \t]+/ /g; $h =~ s/ *\n */\n/g; $h =~ s/\n{3,}/\n\n/g; $h =~ s/^\s+|\s+$//g;
  print "$h\n" if length $h;
' "$file"
