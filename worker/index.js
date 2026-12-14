// Front of the static site. Every request passes through here so that the www host can
// redirect to the apex and /get-kmoot can redirect to the released download script;
// everything else is served from the built site (the ASSETS
// binding), including the 404 page and its 404 status for unknown paths.
const APEX = "kubemoot.org";
const WWW = "www.kubemoot.org";

// The one-line kubectl kmoot installer: curl -fsSL https://kubemoot.org/get-kmoot | sh -
// The script is a kubectl kmoot release asset, signed through the release's checksums.txt.
export const GET_KMOOT_PATH = "/get-kmoot";
export const GET_KMOOT_TARGET =
  "https://github.com/kubemoot/kmctl/releases/latest/download/download-kmoot.sh";

// Where a request goes instead of the static site: {url, status}, or null to serve it.
// The URL parser has already resolved dot segments (including %2e%2e) and
// a query string is ignored, so only the exact path /get-kmoot (with or without a trailing slash) matches.
export function redirectTarget(requestUrl) {
  const url = new URL(requestUrl);
  if (url.hostname === APEX && url.pathname.replace(/\/+$/, "") === GET_KMOOT_PATH) {
    // The script address moves with each release, so it is a temporary redirect.
    return { url: GET_KMOOT_TARGET, status: 302 };
  }
  if (url.hostname !== WWW) {
    return null;
  }
  url.hostname = APEX;
  return { url: url.toString(), status: 301 };
}

export default {
  async fetch(request, env) {
    const target = redirectTarget(request.url);
    if (target) {
      return Response.redirect(target.url, target.status);
    }
    return env.ASSETS.fetch(request);
  },
};
