import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
}

const json = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, 'Content-Type': 'application/json' },
  })

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders })
  if (req.method !== 'POST') return json(405, { error: 'Method not allowed' })

  const authorization = req.headers.get('Authorization')
  const token = authorization?.replace(/^Bearer\s+/i, '')
  if (!token) return json(401, { error: 'Missing bearer token' })

  const supabaseUrl = Deno.env.get('SUPABASE_URL')
  const anonKey = Deno.env.get('SUPABASE_ANON_KEY')
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')
  if (!supabaseUrl || !anonKey || !serviceRoleKey) {
    return json(500, { error: 'Server environment is incomplete' })
  }

  // Validate the caller's JWT and MFA/admin status with a user-scoped client.
  const caller = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: `Bearer ${token}` } },
    auth: { persistSession: false, autoRefreshToken: false },
  })
  const { data: userData, error: userError } = await caller.auth.getUser(token)
  if (userError || !userData.user) return json(401, { error: 'Invalid session' })
  const { data: isAdmin, error: adminError } = await caller.rpc('is_admin')
  if (adminError || isAdmin !== true) return json(403, { error: 'Admin MFA session required' })

  let requestId: string
  try {
    const payload = await req.json()
    requestId = String(payload?.request_id ?? '')
    if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(requestId)) {
      return json(400, { error: 'Invalid request_id' })
    }
  } catch {
    return json(400, { error: 'Invalid JSON body' })
  }

  const service = createClient(supabaseUrl, serviceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  })
  const { data: request, error: lookupError } = await service
    .from('verification_requests')
    .select('id, invoice_path, status')
    .eq('id', requestId)
    .maybeSingle()

  if (lookupError) return json(500, { error: 'Could not load verification request' })
  if (!request) return json(404, { error: 'Verification request not found' })
  if (request.status === 'pending') return json(409, { error: 'Decide the verification request before cleanup' })

  const { error: deleteError } = await service.storage
    .from('purchase-invoices')
    .remove([request.invoice_path])

  if (deleteError) return json(500, { error: 'Decision saved, but invoice deletion failed' })
  return json(200, { success: true, request_id: request.id, deleted: true })
})
