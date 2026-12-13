-- 13/12/2026 — Un mouvement bancaire ING ne peut être enregistré qu'une seule fois dans la Caisse.
-- Le n° de mouvement est lu dans la note : « [mouvement 1080] » (import, rapprochement)
-- ou « mouvement n° 1080 » (dépenses de la présidente). Les remboursements groupés notés
-- « [mouvement 963 — … » ne sont pas concernés (plusieurs écritures pour un même virement).
-- Contrôle séparé pour les dépenses et pour les recettes.

create or replace function public.ref_mouvement(t text)
returns text language sql immutable as $$
  select coalesce(substring(t from '\[mouvement (\d+)\]'), substring(t from 'mouvement n°\s*(\d+)'))
$$;

create or replace function public.garde_mouvement_unique()
returns trigger language plpgsql security definer set search_path to 'public' as $$
declare
  r text := public.ref_mouvement(new.note);
  d date; m numeric; o text;
begin
  if r is null then return new; end if;
  if tg_op = 'UPDATE' and public.ref_mouvement(old.note) is not distinct from r then return new; end if;
  if tg_table_name = 'expenses' then
    select expense_date, amount, object into d, m, o from public.expenses
     where id <> new.id and public.ref_mouvement(note) = r limit 1;
  else
    select income_date, amount, object into d, m, o from public.incomes
     where id <> new.id and public.ref_mouvement(note) = r limit 1;
  end if;
  if found then
    raise exception 'Le mouvement bancaire n° % est déjà enregistré dans la Caisse (% · % € · %).',
      r, to_char(d, 'DD/MM/YYYY'), replace(to_char(m, 'FM999999990.00'), '.', ','), o
      using errcode = 'P0001';
  end if;
  return new;
end $$;

create or replace trigger a1_mouvement_unique before insert or update of note on public.expenses
  for each row execute function public.garde_mouvement_unique();

create or replace trigger a1_mouvement_unique before insert or update of note on public.incomes
  for each row execute function public.garde_mouvement_unique();
