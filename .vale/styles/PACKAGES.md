# Adopted Vale packages

The rules in `Google/` and `Microsoft/` are the maintained Vale packages, copied unchanged
(only the files named below) and pinned by release. Their levels are set in `.vale.ini`.
To update, download the release archive, check its sha256, and replace the files.

| Package | Release | Archive sha256 | Rules used |
| --- | --- | --- | --- |
| [Google](https://github.com/vale-cli/Google) (MIT) | v0.8.0 | `b30d78b6a574c998dacb96a42c67b7820160ec570d8ea19dc2d322b227ca78f1` | Passive, Will, We, Latin, Headings, GenderBias, Gender |
| [Microsoft](https://github.com/vale-cli/Microsoft) (MIT) | v0.16.0 | `ea6d6cea67410996754ac856df365568c0c2f069eef8fb57e25a7d0be7919123` | SentenceLength, Adverbs, BiasFree, Accessibility |

Left out on purpose: second person (the documentation addresses the reader as you), readability
scores, and Vale spelling (cspell runs).
