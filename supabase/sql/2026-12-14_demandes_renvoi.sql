-- 14/12/2026 : un membre peut de nouveau corriger et renvoyer sa demande « À corriger » ou « Refusée ».
-- Avant : garde_requests refusait tout changement de montant, d'IBAN ou d'effacement du message du trésorier,
-- et la règle RLS ne laissait pas le membre toucher une demande « À corriger ».
-- Montant, IBAN et bénéficiaire restent bloqués dès que la demande est validée ou payée.

create or replace function public.garde_requests() returns trigger
language plpgsql security definer set search_path = public as $$
declare ouvert boolean := old.status in ('En attente', 'À corriger', 'Refusée');
        renvoi boolean := old.status in ('Refusée', 'À corriger') and new.status = 'En attente';
begin
  if public.is_tresorier() then return new; end if;
  if new.status is distinct from old.status and not renvoi then
    raise exception 'Vous ne pouvez pas modifier le statut de la demande.';
  end if;
  if new.user_id is distinct from old.user_id
     or new.paid_at is distinct from old.paid_at
     or new.preuve_non_donnee_at is distinct from old.preuve_non_donnee_at
     or new.preuve_non_donnee_motif is distinct from old.preuve_non_donnee_motif
     or (not ouvert and (new.amount is distinct from old.amount
                         or new.iban is distinct from old.iban
                         or new.beneficiary_iban is distinct from old.beneficiary_iban
                         or new.beneficiary is distinct from old.beneficiary))
     or (new.decision_note is distinct from old.decision_note
         and not (renvoi and coalesce(new.decision_note, '') = '')) then
    raise exception 'Seules les pièces justificatives et votre commentaire sont modifiables.';
  end if;
  return new;
end $$;

alter policy requests_update_owner on public.requests
  using ((user_id = auth.uid()) and (status = any (array['En attente', 'Refusée', 'À corriger'])))
  with check ((user_id = auth.uid()) and (status = any (array['En attente', 'Refusée', 'À corriger'])));

-- une demande « À corriger » n'est pas encore décidée : le membre peut la retirer.
-- Une demande « Refusée » reste dans l'historique (seul le trésorier peut la supprimer).
alter policy requests_delete on public.requests
  using (is_tresorier() or ((user_id = auth.uid()) and (status = any (array['En attente', 'À corriger']))));

-- Le statut « À corriger » (bouton « Renvoyer pour correction » du trésorier) n'était pas accepté par la base :
-- la contrainte ne connaissait que les 4 statuts d'origine, le bouton échouait donc toujours.
alter table public.requests
  drop constraint requests_status_check,
  add constraint requests_status_check
    check (status = any (array['En attente', 'Validée', 'Remboursée', 'Refusée', 'À corriger']));
