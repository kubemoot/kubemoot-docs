// Run: node --test worker/index.test.js
import test from "node:test";
import assert from "node:assert/strict";
import worker, { redirectTarget, GET_KMOOT_TARGET } from "./index.js";

test("www redirects to the apex and keeps path and query", () => {
  assert.deepEqual(
    redirectTarget("https://www.kubemoot.org/docs/introduction/quickstart/?a=1"),
    { url: "https://kubemoot.org/docs/introduction/quickstart/?a=1", status: 301 },
  );
  assert.deepEqual(redirectTarget("https://www.kubemoot.org/"), {
    url: "https://kubemoot.org/",
    status: 301,
  });
});

test("the apex and other hosts are not redirected", () => {
  assert.equal(redirectTarget("https://kubemoot.org/docs/"), null);
  assert.equal(redirectTarget("https://kubemoot.org/get-kmctl"), null);
  assert.equal(redirectTarget("https://notwww.kubemoot.org/"), null);
  assert.equal(redirectTarget("https://www.kubemoot.org.example.com/"), null);
});

test("fetch answers www with a 301 to the apex", async () => {
  const res = await worker.fetch(new Request("https://www.kubemoot.org/docs/x/"), {
    ASSETS: { fetch: () => assert.fail("assets must not be read for www") },
  });
  assert.equal(res.status, 301);
  assert.equal(res.headers.get("location"), "https://kubemoot.org/docs/x/");
});

test("fetch hands the apex to the static assets unchanged", async () => {
  const req = new Request("https://kubemoot.org/nope/");
  const asset = new Response("missing", { status: 404 });
  const res = await worker.fetch(req, { ASSETS: { fetch: (r) => (r === req ? asset : null) } });
  assert.equal(res.status, 404);
});

test("/get-kmoot redirects to the released download script", async () => {
  assert.equal(
    GET_KMOOT_TARGET,
    "https://github.com/kubemoot/kmoot/releases/latest/download/download-kmoot.sh",
  );
  const want = { url: GET_KMOOT_TARGET, status: 302 };
  assert.deepEqual(redirectTarget("https://kubemoot.org/get-kmoot"), want);
  assert.deepEqual(redirectTarget("https://kubemoot.org/get-kmoot/"), want);
  assert.deepEqual(redirectTarget("https://kubemoot.org/get-kmoot?a=1&b=2"), want);
  assert.deepEqual(redirectTarget("http://kubemoot.org/get-kmoot"), want);
  const res = await worker.fetch(new Request("https://kubemoot.org/get-kmoot"), {
    ASSETS: { fetch: () => assert.fail("assets must not be read for /get-kmoot") },
  });
  assert.equal(res.status, 302);
  assert.equal(res.headers.get("location"), GET_KMOOT_TARGET);
});

test("www/get-kmoot goes to the apex first", () => {
  assert.deepEqual(redirectTarget("https://www.kubemoot.org/get-kmoot"), {
    url: "https://kubemoot.org/get-kmoot",
    status: 301,
  });
});

test("paths that only resemble get-kmoot are not redirected", () => {
  assert.equal(redirectTarget("https://kubemoot.org/get-kmoot-x"), null);
  assert.equal(redirectTarget("https://kubemoot.org/docs/get-kmoot"), null);
  assert.equal(redirectTarget("https://kubemoot.org/get-kmoot/../x"), null);
  assert.equal(redirectTarget("https://kubemoot.org/get-kmoot/%2e%2e/x"), null);
  assert.equal(redirectTarget("https://kubemoot.org/get-kmoot/%2E%2E/get-kmoot-x"), null);
  assert.equal(redirectTarget("http://kubemoot.org/docs/"), null);
});
