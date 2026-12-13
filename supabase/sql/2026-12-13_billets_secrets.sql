-- 13/12/2026 — Billetterie : les organisateurs (membres d'une commission) lisaient les jetons
-- personnels des participants (secret = lien du billet, confirm_token, rembt_token = lien de
-- remboursement) et pouvaient modifier n'importe quelle colonne d'une inscription
-- (payé, montant, IBAN du payeur…). Un organisateur pouvait ainsi ouvrir le billet d'un autre,
-- le céder, ou demander son remboursement vers un autre compte.
-- 1) Ces trois jetons ne sont plus lisibles depuis l'app (droits par colonne) ; le serveur
--    (fonctions, envois de mails) les lit toujours.
-- 2) Une modification directe depuis l'app ne peut toucher qu'à l'entrée (entre_le, entre_par,
--    entre_appareil) ; tout le reste passe par les fonctions serveur, qui font leurs contrôles.

revoke select on public.bil_inscriptions from authenticated, anon;
grant select (id, evenement_id, code, nom, prenom, email, reponses, fichiers, preuve_path, communication,
  coopte, statut, source, paye, montant, email_confirme_le, valide_le, valide_par, refus_motif,
  billet_envoye_le, attente_mail_le, presence, presence_le, presence_demandee_le, rappel_le, relance_le,
  sondage_envoye_le, entre_le, entre_par, entre_appareil, desinscrit_le, created_at, updated_at,
  statut_avant_annulation, annule_mail_le, iban_payeur, iban_titulaire, paye_constate_le, rembt_statut,
  rembt_request_id, transfere_le, transfere_de)
  on public.bil_inscriptions to authenticated;

create or replace function public.bil_inscriptions_garde_app()
returns trigger language plpgsql set search_path to 'public', 'pg_temp' as $$
declare libres text[] := array['entre_le', 'entre_par', 'entre_appareil', 'updated_at'];
begin
  -- pas SECURITY DEFINER : current_user vaut « authenticated » pour une modification venant de l'app ;
  -- les fonctions serveur et les fonctions Edge (clé de service) ne sont pas concernées.
  if current_user not in ('authenticated', 'anon') then return new; end if;
  if (to_jsonb(new) - libres) is distinct from (to_jsonb(old) - libres) then
    raise exception 'Modification refusée : seule l''entrée peut être corrigée ici ; le reste passe par les boutons de la billetterie.'
      using errcode = 'P0001';
  end if;
  return new;
end $$;

create or replace trigger a1_garde_app before update on public.bil_inscriptions
  for each row execute function public.bil_inscriptions_garde_app();
