import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";

type NotificationRecord = {
  id: string;
  user_id: string;
  organization_id: string | null;
  category: string;
  title: string;
  body: string;
  payload: Record<string, unknown>;
};

type WebhookPayload = {
  type: "INSERT";
  table: "user_notifications";
  schema: "public";
  record: NotificationRecord;
};

const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const supabase = createClient(supabaseUrl, serviceRoleKey, {
  auth: { persistSession: false, autoRefreshToken: false },
});

function base64Url(value: Uint8Array | string): string {
  const bytes = typeof value === "string" ? new TextEncoder().encode(value) : value;
  let binary = "";
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary).replace(/=/g, "").replace(/\+/g, "-").replace(/\//g, "_");
}

function pemToBytes(pem: string): Uint8Array {
  const normalized = pem.replace(/\\n/g, "\n");
  const body = normalized
    .replace("-----BEGIN PRIVATE KEY-----", "")
    .replace("-----END PRIVATE KEY-----", "")
    .replace(/\s/g, "");
  const binary = atob(body);
  return Uint8Array.from(binary, (char) => char.charCodeAt(0));
}

async function getGoogleAccessToken(): Promise<string> {
  const email = Deno.env.get("FIREBASE_CLIENT_EMAIL");
  const privateKey = Deno.env.get("FIREBASE_PRIVATE_KEY");
  if (!email || !privateKey) throw new Error("Firebase service-account secrets are missing.");

  const now = Math.floor(Date.now() / 1000);
  const header = base64Url(JSON.stringify({ alg: "RS256", typ: "JWT" }));
  const claims = base64Url(JSON.stringify({
    iss: email,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: "https://oauth2.googleapis.com/token",
    iat: now,
    exp: now + 3600,
  }));
  const unsigned = `${header}.${claims}`;
  const key = await crypto.subtle.importKey(
    "pkcs8",
    pemToBytes(privateKey),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = new Uint8Array(await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    key,
    new TextEncoder().encode(unsigned),
  ));
  const assertion = `${unsigned}.${base64Url(signature)}`;

  const response = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion,
    }),
  });
  const result = await response.json();
  if (!response.ok || typeof result.access_token !== "string") {
    throw new Error(`Google OAuth failed: ${JSON.stringify(result)}`);
  }
  return result.access_token;
}

function fcmData(record: NotificationRecord): Record<string, string> {
  const data: Record<string, string> = {
    notification_id: record.id,
    category: record.category,
  };
  if (record.organization_id) data.organization_id = record.organization_id;
  for (const [key, value] of Object.entries(record.payload ?? {})) {
    if (value !== null && ["string", "number", "boolean"].includes(typeof value)) {
      data[key] = String(value);
    }
  }
  return data;
}

Deno.serve(async (request: Request) => {
  if (request.method !== "POST") {
    return new Response("Method not allowed", { status: 405 });
  }

  const expectedSecret = Deno.env.get("RENOVA_PUSH_WEBHOOK_SECRET");
  if (!expectedSecret || request.headers.get("x-renova-push-secret") !== expectedSecret) {
    return new Response("Unauthorized", { status: 401 });
  }

  try {
    const payload = await request.json() as WebhookPayload;
    if (
      payload.type !== "INSERT" ||
      payload.schema !== "public" ||
      payload.table !== "user_notifications" ||
      !payload.record?.user_id ||
      !payload.record?.title ||
      !payload.record?.body
    ) {
      return Response.json({ error: "Invalid notification webhook payload." }, { status: 400 });
    }

    const projectId = Deno.env.get("FIREBASE_PROJECT_ID");
    if (!projectId) throw new Error("FIREBASE_PROJECT_ID is missing.");

    const { data: devices, error } = await supabase
      .from("user_push_tokens")
      .select("token")
      .eq("user_id", payload.record.user_id);
    if (error) throw error;
    if (!devices?.length) return Response.json({ sent: 0, reason: "no_registered_devices" });

    const accessToken = await getGoogleAccessToken();
    const messageData = fcmData(payload.record);
    const invalidTokens: string[] = [];
    let sent = 0;
    const failures: string[] = [];

    await Promise.all(devices.map(async ({ token }) => {
      const response = await fetch(
        `https://fcm.googleapis.com/v1/projects/${projectId}/messages:send`,
        {
          method: "POST",
          headers: {
            "Content-Type": "application/json",
            Authorization: `Bearer ${accessToken}`,
          },
          body: JSON.stringify({
            message: {
              token,
              notification: {
                title: payload.record.title,
                body: payload.record.body,
              },
              data: messageData,
              android: {
                priority: "HIGH",
                notification: { channel_id: "renova_activity" },
              },
            },
          }),
        },
      );
      if (response.ok) {
        sent += 1;
        return;
      }
      const detail = await response.text();
      failures.push(detail);
      if (detail.includes("UNREGISTERED")) invalidTokens.push(token);
    }));

    if (invalidTokens.length) {
      await supabase.from("user_push_tokens").delete().in("token", invalidTokens);
    }

    return Response.json({
      sent,
      failed: failures.length,
      removed_invalid_tokens: invalidTokens.length,
      failures: failures.slice(0, 3),
    });
  } catch (error) {
    console.error("RENOVA push dispatch failed:", error);
    return Response.json({ error: "Push dispatch failed." }, { status: 500 });
  }
});
