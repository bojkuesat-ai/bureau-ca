-- =====================================================================
-- Noms des membres retirés du code public (index.html) — 05/12/2026.
--
-- Avant : la liste des membres (PERSONNES) et les titulaires des postes de
-- l'organigramme (GROUPES … qui) étaient écrits dans index.html, donc lisibles
-- par tout le monde sur GitHub.
-- Maintenant :
--   - table ca_personnes (id p01…, prénom, nom, fonction, ordre) : ancienne liste,
--     utilisée pour les bilans déjà déposés, la recherche et les PV ;
--   - titulaires des postes dans ca_org.qui (colonne déjà existante) ;
--   - lecture réservée aux membres actifs du CA (mêmes règles que ca_org :
--     double authentification, pas les cooptés, app ouverte en lecture).
-- Les DONNÉES (noms) ont été insérées directement en base, pas dans ce fichier :
-- ne jamais les remettre dans le dépôt public.
-- Fin de mandat : table vidée comme les autres (pas dans fin_mandat_garder).
-- =====================================================================

create table if not exists public.ca_personnes (
  id text primary key,
  prenom text not null,
  nom text not null,
  fonction text,
  ordre int not null default 0
);
alter table public.ca_personnes enable row level security;
revoke all on public.ca_personnes from anon, public;
grant select on public.ca_personnes to authenticated;

create policy ca_personnes_sel on public.ca_personnes for select using (public.ca_is_actif());
create policy mfa_aal2 on public.ca_personnes as restrictive for all
  using ((select public.mfa_ok())) with check ((select public.mfa_ok()));
create policy pas_les_cooptes on public.ca_personnes as restrictive for all
  using (not public.ca__est_coopte()) with check (not public.ca__est_coopte());
create policy app_fermee on public.ca_personnes as restrictive for select
  using ((select public.app_lecture_ok('ca')));
