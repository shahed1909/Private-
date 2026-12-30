import { createClient } from '@supabase/supabase-js';

// Supabase publishable keys are intended for browser apps. RLS, not key secrecy, protects data.
// This project key was provided by the owner; do not replace it with a service_role key.
const SUPABASE_URL = import.meta.env.VITE_SUPABASE_URL || 'https://dcnegpqqkpltyfvnvswk.supabase.co';
const SUPABASE_PUBLISHABLE_KEY = import.meta.env.VITE_SUPABASE_ANON_KEY || 'sb_publishable_WU7ao4f0WNG6bw07zhGrgQ_7MwnTSqS';

export const supabaseConfigured = Boolean(SUPABASE_URL && SUPABASE_PUBLISHABLE_KEY);
export const supabase = createClient(SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY, {
  auth: { persistSession: true, autoRefreshToken: true, detectSessionInUrl: true },
});
