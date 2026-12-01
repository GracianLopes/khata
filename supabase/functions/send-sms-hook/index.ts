// Supabase Auth "Send SMS" hook -> MSG91.
//
// Configure in Supabase Dashboard > Authentication > Hooks > Send SMS:
//   URI:    https://<project-ref>.supabase.co/functions/v1/send-sms-hook
//   Secret: the value of SEND_SMS_HOOK_SECRET (format: v1,whsec_<base64>)
//
// Secrets required (supabase secrets set ...):
//   SEND_SMS_HOOK_SECRET   webhook signing secret from the hook config
//   MSG91_AUTHKEY          MSG91 auth key
//   MSG91_TEMPLATE_ID      DLT-approved OTP template id
//
// The OTP is delivered by MSG91 using the DLT template, so the SMS body must
// not be composed here. MSG91's v5 OTP API accepts the otp value directly.

import { Webhook } from "https://esm.sh/standardwebhooks@1.0.0";

const MSG91_OTP_URL = "https://control.msg91.com/api/v5/otp";

Deno.serve(async (req) => {
  if (req.method !== "POST") {
    return new Response("Method not allowed", { status: 405 });
  }

  const payload = await req.text();
  const headers = Object.fromEntries(req.headers);

  const secret = Deno.env.get("SEND_SMS_HOOK_SECRET");
  const authKey = Deno.env.get("MSG91_AUTHKEY");
  const templateId = Deno.env.get("MSG91_TEMPLATE_ID");
  if (!secret || !authKey || !templateId) {
    console.error("send-sms-hook: missing required secrets");
    return new Response("Server misconfigured", { status: 500 });
  }

  let event: {
    user?: { phone?: string };
    sms?: { otp?: string };
  };
  try {
    event = new Webhook(secret).verify(payload, headers) as typeof event;
  } catch (error) {
    console.error("send-sms-hook: signature verification failed", error);
    return new Response("Invalid signature", { status: 401 });
  }

  const otp = event.sms?.otp;
  const phone = event.user?.phone;
  if (!otp || !phone) {
    return new Response("Missing phone or otp", { status: 400 });
  }

  // MSG91 expects a bare country-code-prefixed number (e.g. 919876543210).
  const mobile = phone.replace(/^\+/, "");

  const response = await fetch(MSG91_OTP_URL, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      authkey: authKey,
    },
    body: JSON.stringify({
      template_id: templateId,
      mobile,
      otp,
    }),
  });

  const body = await response.text();
  if (!response.ok) {
    console.error("send-sms-hook: MSG91 error", response.status, body);
    return new Response("Failed to send OTP", { status: 502 });
  }

  return new Response(JSON.stringify({ ok: true }), {
    status: 200,
    headers: { "Content-Type": "application/json" },
  });
});
