// Runs axe-core in Chrome over the given pages at WCAG 2.2 level AA (the tags wcag2a, wcag2aa,
// wcag21a, wcag21aa and wcag22aa) plus the best-practice rule heading-order, which Lighthouse scores and the WCAG tags do
// not include, and fails when a page has a violation.
//   node a11y-check.mjs [--insecure] PAGE_URL...        (CHROME_BIN names the Chrome to launch)
// Exit: 0 no violations, 1 violations, 2 a run error (no Chrome, no page given, a page that did not load).
import { readFileSync } from "node:fs";
import { createRequire } from "node:module";
import puppeteer from "puppeteer-core";

const require = createRequire(import.meta.url);
const axeSource = readFileSync(require.resolve("axe-core/axe.min.js"), "utf8");
const WCAG_22_AA = ["wcag2a", "wcag2aa", "wcag21a", "wcag21aa", "wcag22aa"];
const EXTRA_RULES = ["heading-order"];
const EXIT_VIOLATIONS = 1;
const EXIT_ERROR = 2;

// violationsOf(page): the axe violations of the loaded page, one line each.
export async function violationsOf(page) {
  await page.evaluate(axeSource);
  const results = await page.evaluate(
    (tags) => globalThis.axe.run(document, { runOnly: { type: "tag", values: tags } }),
    WCAG_22_AA,
  );
  const extra = await page.evaluate(
    (rules) => globalThis.axe.run(document, { runOnly: { type: "rule", values: rules } }),
    EXTRA_RULES,
  );
  return [...results.violations, ...extra.violations].map(
    (v) => `${v.id} (${v.impact}): ${v.help}, ${v.nodes.length} element(s), e.g. ${v.nodes[0].html.slice(0, 100)}`,
  );
}

async function main(argv) {
  const insecure = argv.includes("--insecure");
  const pages = argv.filter((a) => a !== "" && !a.startsWith("--"));
  const executablePath = process.env.CHROME_BIN;
  if (pages.length === 0 || !executablePath) {
    console.error("usage: CHROME_BIN=/path/to/chrome node a11y-check.mjs [--insecure] PAGE_URL...");
    return EXIT_ERROR;
  }
  const browser = await puppeteer.launch({
    executablePath,
    headless: true,
    acceptInsecureCerts: insecure,
    args: ["--no-sandbox", "--disable-gpu"],
  });
  let failed = 0;
  try {
    for (const url of pages) {
      const page = await browser.newPage();
      const response = await page.goto(url, { waitUntil: "networkidle0", timeout: 60000 });
      if (!response || !response.ok()) {
        console.error(`a11y-check: ${new URL(url).pathname} answered ${response ? response.status() : "nothing"}`);
        return EXIT_ERROR;
      }
      const violations = await violationsOf(page);
      violations.forEach((v) => console.error(`a11y-check: ${new URL(url).pathname}: ${v}`));
      failed += violations.length > 0 ? 1 : 0;
      await page.close();
    }
  } finally {
    await browser.close();
  }
  console.log(`a11y-check: ${pages.length} page(s), ${failed} with violations (WCAG 2.2 AA)`);
  return failed > 0 ? EXIT_VIOLATIONS : 0;
}

main(process.argv.slice(2)).then(
  (code) => process.exit(code),
  (err) => {
    console.error(`a11y-check: ${err.message}`);
    process.exit(EXIT_ERROR);
  },
);
