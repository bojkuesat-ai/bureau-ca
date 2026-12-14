-- 14/12/2026 — Salle facultaire : blocage manuel d'un membre (sans réservation en cause).
-- Une ligne de ca_salle_blocages sans reservation_id = « non autorisé » (décision, pas un départ
-- non déclaré). La demande de réservation est alors refusée avec le seul message « Non autorisé. ».
-- Les blocages pour départ non déclaré gardent leur message. Levée : bouton « Débloquer »
-- des responsables de la salle, comme avant.

do $m$
declare d text;
begin
  d := pg_get_functiondef('public.ca_salle_demander'::regproc);
  if position($q$raise exception 'Vous ne pouvez plus réserver : un départ n''a pas été déclaré. Contactez les responsables de la salle.';$q$ in d) = 0 then
    raise exception 'ca_salle_demander : texte attendu introuvable, rien modifié.';
  end if;
  d := replace(d,
    $q$raise exception 'Vous ne pouvez plus réserver : un départ n''a pas été déclaré. Contactez les responsables de la salle.';$q$,
    $q$raise exception '%', case when exists(select 1 from ca_salle_blocages where membre_id = auth.uid() and reservation_id is null)
      then 'Non autorisé.' else 'Vous ne pouvez plus réserver : un départ n''a pas été déclaré. Contactez les responsables de la salle.' end;$q$);
  execute d;
end $m$;
