const ALLOWED_PATHS = new Map([
  ["/v1/models", ["GET"]],
  ["/v1/chat/completions", ["POST"]],
  ["/v1/usage", ["GET"]],
  ["/v1/usage/history", ["GET"]],
]);
function allowedOrigin(origin) {
  if (!origin) return null;
  if (origin === "https://kyoto-designs.github.io") return origin;
  if (/^http:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/.test(origin)) return origin;
  return null;
}
function corsHeaders(origin) {
  return {
    "Access-Control-Allow-Origin": origin,
    "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
    "Access-Control-Allow-Headers": "Authorization, Content-Type, X-Api-Key, Accept",
    "Access-Control-Max-Age": "86400",
    "Vary": "Origin",
  };
}
export default {
  async fetch(request) {
    const url = new URL(request.url);
    const origin = allowedOrigin(request.headers.get("Origin"));
    if (url.pathname === "/" || url.pathname === "/health") {
      return new Response(JSON.stringify({ ok: true, service: "aiki-xkiro-proxy" }), {
        headers: { "Content-Type": "application/json", ...(origin ? corsHeaders(origin) : {}) },
      });
    }
    if (!origin) return new Response(JSON.stringify({ error: { message: "Origin not allowed" } }), { status: 403, headers: { "Content-Type": "application/json" } });
    if (request.method === "OPTIONS") return new Response(null, { status: 204, headers: corsHeaders(origin) });
    const methods = ALLOWED_PATHS.get(url.pathname);
    if (!methods) return new Response(JSON.stringify({ error: { message: "Path not allowed" } }), { status: 404, headers: { "Content-Type": "application/json", ...corsHeaders(origin) } });
    if (!methods.includes(request.method)) return new Response(JSON.stringify({ error: { message: "Method not allowed" } }), { status: 405, headers: { "Content-Type": "application/json", ...corsHeaders(origin) } });
    const headers = new Headers();
    for (const name of ["authorization", "x-api-key", "content-type", "accept"]) {
      const value = request.headers.get(name);
      if (value) headers.set(name, value);
    }
    const upstream = await fetch("https://api.xkiro.com" + url.pathname + url.search, {
      method: request.method,
      headers,
      body: request.method === "GET" ? undefined : request.body,
    });
    const responseHeaders = new Headers(corsHeaders(origin));
    const contentType = upstream.headers.get("content-type");
    if (contentType) responseHeaders.set("Content-Type", contentType);
    responseHeaders.set("Cache-Control", url.pathname === "/v1/models" ? "public, max-age=60" : "no-store");
    responseHeaders.set("X-Content-Type-Options", "nosniff");
    return new Response(upstream.body, { status: upstream.status, headers: responseHeaders });
  },
};
