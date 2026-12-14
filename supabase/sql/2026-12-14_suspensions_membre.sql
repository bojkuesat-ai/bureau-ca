-- 14/12/2026 — Suspension d'un membre par décision du CA (premier usage : un membre).
-- Portée : « budgets » (plus de nouvelle demande de budget dans le CA) et « urgences » (plus de
-- demande urgente hors budget dans la Caisse). Message du CA affiché seul.
-- Seule la Présidente (fonction « Président », double authentification) peut la lever.
-- Création : par le serveur uniquement (décision du CA enregistrée par le propriétaire).

create table if not exists public.ca_suspensions (
  id uuid primary key default gen_random_uuid(),
  membre_id uuid not null references public.ca_membres(id) on delete cascade,
  portee text[] not null default array['budgets','urgences'],
  texte text not null,
  auteur text not null default 'Conseil d''administration',
  created_at timestamptz not null default now(),
  levee_at timestamptz, levee_par text, levee_note text
);
alter table public.ca_suspensions enable row level security;

create policy mfa_aal2 on public.ca_suspensions as restrictive to authenticated
  using ((select public.mfa_ok())) with check ((select public.mfa_ok()));
create policy ca_suspensions_lecture on public.ca_suspensions for select to authenticated
  using (membre_id = auth.uid() or public.ca_is_presidente() or public.caisse_est_tresorier());
create policy ca_suspensions_levee on public.ca_suspensions for update to authenticated
  using (public.ca_is_presidente() and levee_at is null) with check (public.ca_is_presidente());

-- La Présidente ne peut que lever (date, nom, commentaire) : rien d'autre ne change.
create or replace function public.ca_suspensions_garde()
returns trigger language plpgsql set search_path to 'public', 'pg_temp' as $$
begin
  if current_user not in ('authenticated', 'anon') then return new; end if;
  if new.membre_id is distinct from old.membre_id or new.portee is distinct from old.portee
     or new.texte is distinct from old.texte or new.auteur is distinct from old.auteur
     or new.created_at is distinct from old.created_at then
    raise exception 'Une décision du CA ne se modifie pas : elle se lève.' using errcode = 'P0001';
  end if;
  return new;
end $$;
create or replace trigger a1_garde before update on public.ca_suspensions
  for each row execute function public.ca_suspensions_garde();

-- Texte de la suspension active d'un membre pour une portée, ou null.
create or replace function public.ca_suspension_active(p_membre uuid, p_portee text)
returns text language sql stable security definer set search_path to 'public' as $$
  select string_agg(s.texte, ' ' order by s.created_at) from public.ca_suspensions s
   where s.membre_id = p_membre and s.levee_at is null and p_portee = any(s.portee)
  having count(*) > 0;
$$;

-- Demandes de budget (app du CA) : refusées pour un membre suspendu.
create or replace function public.ca_budgets_suspension()
returns trigger language plpgsql set search_path to 'public', 'pg_temp' as $$
declare v text;
begin
  if current_user not in ('authenticated', 'anon') or auth.uid() is null then return new; end if;
  v := public.ca_suspension_active(auth.uid(), 'budgets');
  if v is not null then raise exception '%', v using errcode = 'P0001'; end if;
  return new;
end $$;
create or replace trigger a1_suspension before insert on public.ca_budgets
  for each row execute function public.ca_budgets_suspension();

-- Demandes urgentes (Caisse) : refusées pour un membre suspendu (vérifié dans caisse_controle_budget).
do $m$
declare d text;
begin
  d := pg_get_functiondef('public.caisse_controle_budget'::regproc);
  if position('-- 14/12/2026 : budget du demandeur bloqué par décision du CA' in d) = 0 then
    raise exception 'caisse_controle_budget : repère introuvable, rien modifié.';
  end if;
  d := replace(d, '-- 14/12/2026 : budget du demandeur bloqué par décision du CA',
    $q$-- 14/12/2026 : membre suspendu par décision du CA (portée « urgences »)
    if v_nouvelle_urg then
      v_ca := public.ca_suspension_active(new.user_id, 'urgences');
      if v_ca is not null then raise exception '%', v_ca; end if;
    end if;
    -- 14/12/2026 : budget du demandeur bloqué par décision du CA$q$);
  execute d;
end $m$;
