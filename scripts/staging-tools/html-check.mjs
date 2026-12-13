// Validates the HTML of every page under a directory with html-validate (the recommended rules,
// .htmlvalidate.json). valid-id runs in its relaxed mode: HTML5 allows an id to start with a digit, and a
// heading such as "1. Filter" gets such an id, which outside links to the page rely on. Exit: 0 valid, 1 a page has errors, 2 a run error.
//   node html-check.mjs PAGES_DIR
import { existsSync, readdirSync, readFileSync, statSync } from "node:fs";
import { join } from "node:path";
import { HtmlValidate } from "html-validate";

const EXIT_INVALID = 1;
const EXIT_ERROR = 2;

// htmlFiles(dir): every .html file below dir.
function htmlFiles(dir) {
  return readdirSync(dir).flatMap((name) => {
    const path = join(dir, name);
    if (statSync(path).isDirectory()) return htmlFiles(path);
    return name.endsWith(".html") ? [path] : [];
  });
}

async function main(dir) {
  if (!dir) {
    console.error("usage: node html-check.mjs PAGES_DIR");
    return EXIT_ERROR;
  }
  if (!existsSync(dir) || !statSync(dir).isDirectory()) {
    console.error(`html-check: ${dir} is not a directory of pages (was the preview downloaded?)`);
    return EXIT_ERROR;
  }
  const files = htmlFiles(dir);
  if (files.length === 0) {
    console.error(`html-check: no HTML pages under ${dir}`);
    return EXIT_ERROR;
  }
  const config = JSON.parse(readFileSync(new URL(".htmlvalidate.json", import.meta.url), "utf8"));
  const validator = new HtmlValidate(config);
  let invalid = 0;
  for (const file of files) {
    const report = await validator.validateString(readFileSync(file, "utf8"), file);
    for (const result of report.results) {
      for (const m of result.messages) {
        console.error(`html-check: ${file}:${m.line}:${m.column} ${m.ruleId}: ${m.message}`);
      }
      invalid += result.messages.length > 0 ? 1 : 0;
    }
  }
  console.log(`html-check: ${files.length} page(s), ${invalid} with problems`);
  return invalid > 0 ? EXIT_INVALID : 0;
}

main(process.argv[2]).then(
  (code) => process.exit(code),
  (err) => {
    console.error(`html-check: ${err.message}`);
    process.exit(EXIT_ERROR);
  },
);
