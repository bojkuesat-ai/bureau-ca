-- 13/12/2026 — Test d'attaque du 13/12 : trois accès trop larges.
-- 1) Réglages de la Caisse, dépensière, certifications de budget : lisibles par n'importe quel
--    compte (même jamais validé). → réservés aux comptes Caisse validés et au trésorier ;
--    la dépensière ne voit que sa propre ligne.
-- 2) Historique des mails (caisse_mails) : tout compte pouvait y ajouter une ligne inventée.
--    → seuls les comptes Caisse validés écrivent, et le serveur impose l'auteur, la date et
--      efface net_id (lien vers l'envoi réel) pour un ajout venant de l'app.
-- 3) Historique des budgets : lisible par les cooptés. → membres du CA hors cooptés, et trésorier.

alter policy cc_sel on public.caisse_config
  using (public.is_approved() or public.caisse_est_tresorier());

alter policy "Lecture des depensiers" on public.depensiers
  to authenticated
  using (user_id = auth.uid() or public.caisse_est_tresorier());

alter policy lire on public.caisse_budget_certif
  using (public.is_approved() or public.caisse_est_tresorier());

alter policy caisse_mails_ecrire on public.caisse_mails
  with check (created_by = auth.uid() and public.is_approved());

create or replace function public.caisse_mails_auteur()
returns trigger language plpgsql set search_path to 'public', 'pg_temp' as $$
begin
  -- pas SECURITY DEFINER : current_user vaut « authenticated » pour un ajout venant de l'app ;
  -- les fonctions serveur (caisse_decider…) gardent leurs valeurs.
  if current_user in ('authenticated', 'anon') then
    new.created_by := auth.uid();
    new.created_at := now();
    new.net_id := null;
    new.auteur := coalesce((select nullif(trim(name), '') from public.profiles where id = auth.uid()),
                           (select email from public.profiles where id = auth.uid()), '');
  end if;
  return new;
end $$;

create or replace trigger a0_caisse_mails_auteur before insert on public.caisse_mails
  for each row execute function public.caisse_mails_auteur();

alter policy caisse_histo_lecture on public.caisse_budget_histo
  using (public.caisse_est_tresorier() or exists (
    select 1 from public.ca_membres c where c.id = auth.uid() and c.statut = 'actif' and c.role <> 'coopte'));
