-- 14/12/2026 : un membre peut être empêché d'écrire au trésorier depuis l'app CA.
-- La liste est lue par send-email (clé de service) ; aucune règle RLS : invisible depuis les apps.
-- Les mails de la caisse ne sont pas concernés (send-email ne bloque que les envois marqués « app: ca »).

create table if not exists public.mail_blocages (
  membre_id  uuid not null,
  app        text not null default 'ca',
  vers       text not null default 'tresorier' check (vers in ('tresorier')),
  created_at timestamptz not null default now(),
  primary key (membre_id, app, vers)
);
alter table public.mail_blocages enable row level security;
revoke all on public.mail_blocages from anon, authenticated;

-- adresses du trésorier : compte caisse « tresorier » et fiche CA de la fonction Trésorier (adresse principale et secondaire)
create or replace function public.mail_bloque(p_uid uuid, p_dest text[], p_app text) returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select exists (select 1 from public.mail_blocages b where b.membre_id = p_uid and b.app = p_app and b.vers = 'tresorier')
     and exists (
       select 1 from unnest(p_dest) d
        where lower(trim(d)) in (
          select lower(trim(p.email)) from public.profiles p where p.role = 'tresorier' and p.email is not null
          union select lower(trim(m.email)) from public.ca_membres m
                 where (m.fonction ilike 'trésor%' or m.fonction ilike 'tresor%'
                        or m.id in (select id from public.profiles where role = 'tresorier')) and m.email is not null
          union select lower(trim(m.email_alt)) from public.ca_membres m
                 where (m.fonction ilike 'trésor%' or m.fonction ilike 'tresor%'
                        or m.id in (select id from public.profiles where role = 'tresorier')) and m.email_alt is not null));
$$;
revoke all on function public.mail_bloque(uuid, text[], text) from public, anon, authenticated;
grant execute on function public.mail_bloque(uuid, text[], text) to service_role;
