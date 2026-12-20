// FATEHEX Beta Anonymous Telemetry — Cloudflare Worker (Free Tier: 100k req/day)
// Bind a KV namespace named TELEMETRY_KV and set secret STATS_TOKEN in Wrangler/Dashboard.
// Deploy: npx wrangler deploy

export default {
  async fetch(request, env) {
    const url = new URL(request.url);

    if (request.method === "POST" && url.pathname === "/event") {
      try {
        const body = await request.json();
        const ev = String(body.event || "unknown").slice(0, 40);
        const lang = String(body.lang || "en").slice(0, 8);
        const day = new Date().toISOString().slice(0, 10);

        // Increment daily event counter & total counter in KV
        const totalKey = `total:${ev}`;
        const dayKey = `day:${day}:${ev}`;
        const langKey = `lang:${lang}`;

        const inc = async (k) => {
          const cur = parseInt((await env.TELEMETRY_KV.get(k)) || "0", 10);
          await env.TELEMETRY_KV.put(k, String(cur + 1));
        };

        await Promise.all([inc(totalKey), inc(dayKey), ev === "app_open" ? inc(langKey) : Promise.resolve()]);
        return new Response("ok", { status: 200 });
      } catch {
        return new Response("bad_request", { status: 400 });
      }
    }

    if (request.method === "GET" && url.pathname === "/stats") {
      const token = url.searchParams.get("token");
      if (!env.STATS_TOKEN || token !== env.STATS_TOKEN) {
        return new Response("unauthorized", { status: 401 });
      }
      const list = await env.TELEMETRY_KV.list({ limit: 500 });
      const stats = {};
      for (const k of list.keys) {
        stats[k.name] = parseInt((await env.TELEMETRY_KV.get(k.name)) || "0", 10);
      }
      return new Response(JSON.stringify(stats, null, 2), {
        headers: { "Content-Type": "application/json" }
      });
    }

    return new Response("FATEHEX Telemetry", { status: 200 });
  }
};
