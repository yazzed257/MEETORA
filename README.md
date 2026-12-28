# MEETORA

Private, invite-only rooms for people who already know each other. This build is not a public random stranger-matching service.

## Stack
- Static frontend hosted on Vercel
- Supabase Auth (email one-time link)
- Supabase Postgres + Row Level Security
- Supabase Realtime for private room messages

## Setup
1. In Supabase, open SQL Editor and run `supabase/schema.sql`.
2. In Supabase Authentication > URL Configuration, add your Vercel deployment URL to Site URL / Redirect URLs.
3. Open the site and paste your Supabase Project URL and **anon/publishable key** into the setup screen. These values are public client configuration. Never use or expose the service_role/secret key.
4. In Vercel, import this GitHub repository. Choose Framework Preset **Other**, Build Command blank, Output Directory `.`, then deploy.

## Current scope
- Email sign-in link
- Create and join private rooms by invite code
- Realtime text chat with RLS membership checks
- Leave room and copy invite code

Voice and video are not enabled yet. They require a WebRTC signaling implementation, a TURN service for reliable connectivity, explicit media permissions, and additional privacy/safety controls. Do not present this prototype as a finished public chat platform.
