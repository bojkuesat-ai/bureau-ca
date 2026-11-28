-- =====================================================================
--  Gestion journalière : lien visible sur la fiche des demandes (28/11/2026) — migration gj_demandes
--  gj_actes_demandes() : pour chaque demande rattachée à un acte (non refusé), la référence,
--  l'intitulé et l'urgence. Le demandeur voit ses propres demandes ; le trésorier / la présidente, tout.
-- =====================================================================
create or replace function public.gj_actes_demandes()
 returns table (request_id text, ref text, intitule text, urgente boolean, motif_urgence text, statut text)
 language sql stable security definer set search_path to 'public' as $$
  select l.ref_id, 'GJ-' || a.annee || '-' || lpad(a.numero::text, 3, '0'), a.intitule, coalesce(a.urgente, false), a.motif_urgence, a.statut
    from gj_liens l
    join gj_actes a on a.id = l.acte_id
    join requests r on r.id::text = l.ref_id
   where l.source = 'request' and a.statut <> 'refuse' and auth.uid() is not null
     and (r.user_id = auth.uid() or public.gj__role() is not null or public.is_tresorier());
$$;
revoke all on function public.gj_actes_demandes() from public, anon;
grant execute on function public.gj_actes_demandes() to authenticated;
