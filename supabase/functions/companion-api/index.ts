// Edge Function "companion-api" — boîte aux lettres cloud 24h/24 de « Toi & moi ».
// Utilisée automatiquement par l'app Android / PWA lorsque le PC KDE (Tailscale) est éteint.
// Auth : clé publishable (@supabase/server) + code couple fort vérifié avec anti-bruteforce.
import { withSupabase } from 'npm:@supabase/server@1'

const BUCKET = 'souvenirs'
const MAX_BODY_CHARS = 4000
const MAX_NOTE_CHARS = 240
const MAX_CAPTION_CHARS = 240
const MAX_PHOTO_BYTES = 8 * 1024 * 1024
const MAX_DATA_URL_CHARS = Math.ceil(MAX_PHOTO_BYTES * 1.4) + 128
const DAY_MS = 24 * 60 * 60 * 1000

const RATE_WINDOW_MS = 60_000
const RATE_MAX_FAILURES = 8
const RATE_BLOCK_MS = 5 * 60_000

type Payload = Record<string, unknown>
type RateEntry = { failures: number[]; blockedUntil: number }

const rateStore = new Map<string, RateEntry>()

const CORS_HEADERS: Record<string, string> = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type, apikey, Authorization, X-Pairing-Code',
}

const jsonResponse = (body: Record<string, unknown>, status = 200) =>
  Response.json(body, { status, headers: CORS_HEADERS })

const fail = (error: string, status = 400) => jsonResponse({ ok: false, error }, status)

const str = (value: unknown, max: number): string =>
  typeof value === 'string' ? value.trim().slice(0, max) : ''

function getClientIp(req: Request): string {
  const cf = req.headers.get('cf-connecting-ip')?.trim()
  if (cf) return cf
  const xff = req.headers.get('x-forwarded-for')?.split(',')[0]?.trim()
  if (xff) return xff
  return 'unknown'
}

function isRateLimited(ip: string): boolean {
  const now = Date.now()
  const entry = rateStore.get(ip)
  if (!entry) return false
  if (entry.blockedUntil > now) return true
  entry.failures = entry.failures.filter((t) => now - t < RATE_WINDOW_MS)
  if (entry.failures.length === 0) rateStore.delete(ip)
  return false
}

function recordAuthFailure(ip: string): void {
  const now = Date.now()
  const entry = rateStore.get(ip) ?? { failures: [], blockedUntil: 0 }
  entry.failures = entry.failures.filter((t) => now - t < RATE_WINDOW_MS)
  entry.failures.push(now)
  if (entry.failures.length >= RATE_MAX_FAILURES) {
    entry.blockedUntil = now + RATE_BLOCK_MS
    entry.failures = []
  }
  rateStore.set(ip, entry)
}

function parseDeliverAt(value: unknown): string {
  const now = Date.now()
  const parsed = typeof value === 'string' ? Date.parse(value) : NaN
  if (Number.isNaN(parsed)) return new Date(now).toISOString()
  const clamped = Math.min(Math.max(parsed, now), now + 7 * DAY_MS)
  return new Date(clamped).toISOString()
}

function decodeDataUrl(dataUrl: string): { bytes: Uint8Array; mime: string; ext: string } | null {
  if (dataUrl.length > MAX_DATA_URL_CHARS) return null
  const match = /^data:(image\/(jpeg|png|webp));base64,([A-Za-z0-9+/=]+)$/.exec(dataUrl)
  if (!match) return null
  const binary = atob(match[3])
  const bytes = new Uint8Array(binary.length)
  for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i)
  const ext = match[2] === 'jpeg' ? 'jpg' : match[2]
  return { bytes, mime: match[1], ext }
}

const supabaseHandler = withSupabase({ auth: 'publishable' }, async (req, ctx) => {
  if (req.method !== 'POST') return fail('Méthode non autorisée', 405)

  const ip = getClientIp(req)
  if (isRateLimited(ip)) {
    return fail('Trop de tentatives invalides. Réessaie dans 5 minutes.', 429)
  }

  let payload: Payload
  try {
    payload = await req.json()
  } catch {
    return fail('JSON invalide')
  }

  const action = str(payload.action, 40)
  const pairingCode = (
    str(payload.pairingCode, 64) || str(req.headers.get('x-pairing-code'), 64)
  ).toUpperCase()
  if (!pairingCode) return fail('Code couple manquant', 401)

  const admin = ctx.supabaseAdmin
  const { data: couple, error: coupleError } = await admin
    .from('couples')
    .select('id')
    .eq('pairing_code', pairingCode)
    .maybeSingle()

  if (coupleError) return fail('Erreur base de données', 500)
  if (!couple) {
    recordAuthFailure(ip)
    return fail('Code couple inconnu', 403)
  }

  switch (action) {
    case 'ping':
      return jsonResponse({ ok: true, mode: 'supabase-cloud' })

    case 'send_message': {
      const body = str(payload.body, MAX_BODY_CHARS)
      if (!body) return fail('Message vide')
      const scheduledTime = str(payload.scheduledTime, 5)
      const deliverImmediately = payload.deliverImmediately !== false
      const { data, error } = await admin
        .from('morning_messages')
        .insert({
          couple_id: couple.id,
          body,
          sender_note: str(payload.senderNote, MAX_NOTE_CHARS) || "Un message d'elle, rien que pour toi.",
          scheduled_time: /^\d{2}:\d{2}$/.test(scheduledTime) ? scheduledTime : '07:30',
          deliver_immediately: deliverImmediately,
          deliver_at: parseDeliverAt(payload.deliverAt),
        })
        .select('id, deliver_at')
        .single()
      if (error) return fail("Impossible d'enregistrer le message", 500)
      return jsonResponse({ ok: true, queuedInCloud: true, message: data })
    }

    case 'send_photo': {
      const rawUrl = typeof payload.imageDataUrl === 'string' ? payload.imageDataUrl : ''
      if (rawUrl.length > MAX_DATA_URL_CHARS) {
        return fail('Image trop lourde (8 Mo max)', 413)
      }
      const decoded = decodeDataUrl(rawUrl)
      if (!decoded) return fail('Image invalide (JPEG, PNG ou WebP attendu)')
      if (decoded.bytes.byteLength > MAX_PHOTO_BYTES) {
        return fail('Image trop lourde (8 Mo max)', 413)
      }

      const storagePath = `${couple.id}/${crypto.randomUUID()}.${decoded.ext}`
      const { error: uploadError } = await admin.storage
        .from(BUCKET)
        .upload(storagePath, decoded.bytes, { contentType: decoded.mime })
      if (uploadError) return fail("Impossible d'envoyer la photo", 500)

      const { data, error } = await admin
        .from('album_photos')
        .insert({
          couple_id: couple.id,
          storage_path: storagePath,
          caption: str(payload.caption, MAX_CAPTION_CHARS) || 'Notre petit coin à nous.',
          is_menu_cover: payload.setAsFavorite === true,
        })
        .select('id')
        .single()
      if (error) {
        await admin.storage.from(BUCKET).remove([storagePath])
        return fail("Impossible d'enregistrer la photo", 500)
      }
      return jsonResponse({ ok: true, queuedInCloud: true, photo: data })
    }

    default:
      return fail('Action inconnue')
  }
})

export default {
  fetch(req: Request, ...rest: unknown[]) {
    if (req.method === 'OPTIONS') {
      return new Response(null, { status: 204, headers: CORS_HEADERS })
    }
    return (supabaseHandler as (r: Request, ...a: unknown[]) => Promise<Response>)(req, ...rest)
  },
}
