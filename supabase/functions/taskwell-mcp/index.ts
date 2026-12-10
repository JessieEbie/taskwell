// The Taskwell connector: lets an AI assistant read and change the signed-in
// person's own tasks over MCP. All of the behavior lives in server.ts, which
// has no Deno or network dependencies of its own so it can be tested anywhere.
//
// Deploy with JWT verification OFF (see supabase/config.toml). The gateway
// would otherwise reject the unauthenticated discovery request that starts the
// sign-in. server.ts checks the token itself on every request.
import { createHandler } from "./server.ts";

Deno.serve(createHandler({
  supabaseUrl: Deno.env.get("SUPABASE_URL")!,
  anonKey: Deno.env.get("SUPABASE_ANON_KEY")!,
}));
