# Como publicar o ModCraft

1. Crie um projeto grátis em supabase.com.
2. SQL Editor: cole todo o `supabase.sql` e clique em Run.
3. Authentication > Sign In / Providers > Email: deixe ATIVADO e DESLIGUE "Confirm email". (Google não é mais usado.)
4. Edge Functions > Deploy a new function > via editor:
   - `verificar` (cole `verificar.ts`), Secret `VT_KEY` = chave do virustotal.com
   - `analisar` (cole `analisar.ts`), Secret `GEMINI_KEY` = chave do aistudio.google.com
5. No `index.html`, preencha `SUPABASE_URL` e `SUPABASE_ANON_KEY` (Project Settings > API).
6. Envie o `index.html` para o GitHub (GitHub Pages).
7. **Crie a conta `_hunt1_` imediatamente**: quem registrar esse nome primeiro vira o dono.

Sem o passo 5 o site roda em MODO LOCAL: salva só no seu aparelho, sem IA e sem antivírus.
Nunca coloque a chave `service_role` no index.html. Senha esquecida não tem recuperação automática (apague o usuário no painel).
