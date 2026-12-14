-- 14/12/2026 : trois tables de l'app CA étaient lisibles par n'importe quel compte connecté,
-- même pas encore validé. Lecture réservée désormais aux membres validés (ca_is_actif).

alter policy ca_meta_sel on public.ca_meta
  using (public.ca_is_actif() or public.ca_est_tresorier() or public.ca_is_owner());

alter policy car_sel on public.ca_annonce_reactions
  using (public.ca_is_actif());

alter policy tb_config_sel on public.tb_config
  using (public.is_approved() or public.ca_is_actif());

-- Le code de cooptation n'est plus lisible directement (il servait à « prouver » une inscription coopté·e).
-- ATTENTION : une nouvelle colonne de ca_meta devra être ajoutée à ce grant pour être lisible par l'app.
revoke select on public.ca_meta from anon, authenticated;
grant select (id, nom, bilan_actif, secretaires, cloture_odj, modele_odj, bilan_etat, bilan_publie, bilan_publie_le,
              bilan_relance_le, direction, onglets_off, erreur_ca, erreur_caisse, ces_actif, salle_resp, salle_charte,
              salle_fermetures, erreur_billets, billets_maintenance, billets_deco_le, simu_budget_actif, simu_derog,
              simu_plafond, simu_annonce_at)
  on public.ca_meta to authenticated;

-- lecture du code, sans en générer un nouveau : secrétariat et administration seulement
create or replace function public.ca_code_coopte_lire() returns text
language plpgsql stable security definer set search_path = public, pg_temp as $$
begin
  if not (public.ca_est_secretaire() or public.ca_est_admin()) then return null; end if;
  return (select code_coopte from public.ca_meta where id = 1);
end $$;
revoke all on function public.ca_code_coopte_lire() from public, anon;
grant execute on function public.ca_code_coopte_lire() to authenticated;
