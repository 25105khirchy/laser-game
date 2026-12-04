class_name CloudConfig
extends RefCounted
## Paramètres du backend Supabase.
## La clé "anon" est publique par conception : la sécurité repose sur RLS + la fonction
## submit_score (voir backend/supabase_schema.sql). Ne JAMAIS mettre la clé service_role ici.
## Laisser vide => mode hors ligne (classement local dans user://).

const SUPABASE_URL := ""          # ex : "https://abcdxyz.supabase.co"
const SUPABASE_ANON_KEY := ""     # ex : "eyJhbGciOi..."
const CLIENT_VERSION := "1.0.0"
const LEADERBOARD_POLL_SECONDS := 10.0
const REQUEST_TIMEOUT := 8.0
