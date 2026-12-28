// MEETORA - Cloudflare Turnstile verification
// The secret is read only from Supabase Edge Function environment variables.
// Never place TURNSTILE_SECRET_KEY in browser code or commit it to GitHub.

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Content-Type": "application/json",
};

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  if (req.method !== "POST") {
    return new Response(JSON.stringify({ ok: false, error: "Method not allowed" }), {
      status: 405,
      headers: corsHeaders,
    });
  }

  try {
    const secret = Deno.env.get("TURNSTILE_SECRET_KEY");
    if (!secret) {
      console.error("TURNSTILE_SECRET_KEY is not configured");
      return new Response(JSON.stringify({ ok: false, error: "Verification unavailable" }), {
        status: 500,
        headers: corsHeaders,
      });
    }

    const body = await req.json().catch(() => null);
    const token = body && typeof body.token === "string" ? body.token.trim() : "";

    if (!token || token.length > 2048) {
      return new Response(JSON.stringify({ ok: false, error: "A valid token is required" }), {
        status: 400,
        headers: corsHeaders,
      });
    }

    const form = new FormData();
    form.append("secret", secret);
    form.append("response", token);

    const verifyResponse = await fetch(
      "https://challenges.cloudflare.com/turnstile/v0/siteverify",
      { method: "POST", body: form },
    );

    if (!verifyResponse.ok) {
      console.error("Cloudflare Turnstile verification request failed:", verifyResponse.status);
      return new Response(JSON.stringify({ ok: false, error: "Verification failed" }), {
        status: 502,
        headers: corsHeaders,
      });
    }

    const result = await verifyResponse.json();
    return new Response(JSON.stringify({ ok: result.success === true }), {
      status: 200,
      headers: corsHeaders,
    });
  } catch {
    return new Response(JSON.stringify({ ok: false, error: "Verification failed" }), {
      status: 400,
      headers: corsHeaders,
    });
  }
});
