import { serve } from 'https://deno.land/std@0.168.0/http/server.ts';
import { JWT } from 'npm:google-auth-library@9';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
};

serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }

  try {
    const { itemName, price, storeName } = await req.json();

    const serviceAccountStr = Deno.env.get('FIREBASE_SERVICE_ACCOUNT');
    if (!serviceAccountStr) {
      throw new Error('Missing FIREBASE_SERVICE_ACCOUNT environment variable. Please set it using Supabase Secrets.');
    }

    const serviceAccount = JSON.parse(serviceAccountStr);

    const client = new JWT({
      email: serviceAccount.client_email,
      key: serviceAccount.private_key,
      scopes: ['https://www.googleapis.com/auth/firebase.messaging'],
    });

    const accessTokenData = await client.getAccessToken();

    const formatPrice = (p: number) => {
      return p.toString().replace(/\B(?=(\d{3})+(?!\d))/g, ",") + 'đ';
    };

    const storeTitle = storeName ? `từ ${storeName}` : 'cắn mốc';
    const messagePayload = {
      message: {
        topic: 'flash_sales',
        notification: {
          title: `⚡ Quán ${storeTitle} xả Flash Sale!`,
          body: `Món ${itemName} đang giảm mạnh chỉ còn ${formatPrice(price)}. Mở app FPTeen đặt ngay kẻo lỡ!`,
        },
        android: {
          notification: {
            sound: "default",
          }
        },
        apns: {
          payload: {
            aps: {
              sound: "default",
            }
          }
        }
      },
    };

    const res = await fetch(
      `https://fcm.googleapis.com/v1/projects/${serviceAccount.project_id}/messages:send`,
      {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${accessTokenData.token}`,
        },
        body: JSON.stringify(messagePayload),
      }
    );

    const fcmRes = await res.json();
    console.log("FCM Response:", fcmRes);

    return new Response(JSON.stringify({ success: res.ok, fcmResponse: fcmRes }), {
      headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      status: res.ok ? 200 : 400,
    });
  } catch (error: any) {
    console.error("Function Error:", error);
    return new Response(JSON.stringify({ error: error.message }), {
      headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      status: 400,
    });
  }
});
