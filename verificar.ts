// Edge Function "verificar": antivírus (VirusTotal). Precisa do segredo VT_KEY.
import { createClient } from "npm:@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};
const responder = (dados: unknown, status = 200) => Response.json(dados, { status, headers: cors });

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  const sb = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
  const token = req.headers.get("Authorization")?.replace("Bearer ", "") ?? "";
  const { data: { user } } = await sb.auth.getUser(token);
  if (!user) return responder({ error: "Entre na sua conta" }, 401);

  const { id } = await req.json();
  const { data: perfil } = await sb.from("profiles").select("name").eq("id", user.id).single();
  const { data: mod } = await sb.from("mods").select("*").eq("id", id).single();
  if (!mod || (mod.author_id !== user.id && perfil?.name !== "_hunt1_")) return responder({ error: "Sem permissão" }, 403);
  if (mod.scan !== "pendente") return responder({ scan: mod.scan });

  const { data: arquivo, error } = await sb.storage.from("mods").download(mod.path);
  if (error) return responder({ error: "Arquivo não encontrado" }, 404);
  const hash = [...new Uint8Array(await crypto.subtle.digest("SHA-256", await arquivo.arrayBuffer()))]
    .map((b) => b.toString(16).padStart(2, "0")).join("");

  const headers = { "x-apikey": Deno.env.get("VT_KEY")! };
  const r = await fetch(`https://www.virustotal.com/api/v3/files/${hash}`, { headers });
  if (r.status === 404) { // arquivo novo: envia para análise
    const form = new FormData();
    form.append("file", arquivo, "arquivo");
    const up = await fetch("https://www.virustotal.com/api/v3/files", { method: "POST", headers, body: form });
    return responder({ scan: "pendente" }, up.ok ? 200 : 502);
  }
  if (!r.ok) return responder({ error: "VirusTotal indisponível" }, 502);
  const s = (await r.json()).data.attributes.last_analysis_stats;
  if (!s || s.harmless + s.undetected + s.malicious + s.suspicious === 0) return responder({ scan: "pendente" });
  const scan = s.malicious + s.suspicious > 0 ? "bloqueado" : "limpo";
  await sb.from("mods").update({ scan }).eq("id", id);
  return responder({ scan });
});
