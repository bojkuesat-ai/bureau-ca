-- 13/12/2026 — Billetterie : mail de bienvenue au premier scan valide (vert) d'un billet.
-- Une seule fois par billet (le scan « déjà entré » ou refusé n'envoie rien), seulement si
-- l'inscription a un e-mail. Envoi par le serveur (pg_net, asynchrone) : le scan n'est pas ralenti,
-- et une erreur d'envoi ne bloque jamais l'entrée. Hors connexion : envoyé à la synchronisation.

create or replace function public.bil_mail_bienvenue(p_ins uuid)
returns void language plpgsql security definer set search_path to 'public', 'pg_temp' as $$
declare i public.bil_inscriptions; e public.bil_evenements; c public.bil_commissions;
  v_diner boolean; v_sujet text; v_html text;
begin
  select * into i from public.bil_inscriptions where id = p_ins;
  if not found or coalesce(trim(i.email), '') = '' then return; end if;
  select * into e from public.bil_evenements where id = i.evenement_id;
  select * into c from public.bil_commissions where id = e.commission_id;
  v_diner := coalesce(e.titre, '') ~* 'd[iî]ner';
  v_sujet := case when v_diner then 'Bienvenue au ' || e.titre else 'Bienvenue — ' || coalesce(e.titre, '') end
          || case when coalesce(e.titre, '') ~* 'no[eë]l' then ' 🎄' else '' end;
  v_html := '<p>Bonjour ' || public.audit_txt(coalesce(nullif(trim(i.prenom), ''), 'à toi')) || ',</p>'
    || '<p>Bienvenue ! Ton entrée ' || case when v_diner then 'au <b>' else 'à <b>' end
    || public.audit_txt(coalesce(e.titre, 'l''événement')) || '</b> vient d''être validée.<br>'
    || 'Merci pour ta présence, profite bien ' || case when v_diner then 'du dîner' else 'de l''événement' end || ' !</p>'
    || '<p>' || case when c.nom is not null then 'La commission ' || public.audit_txt(c.nom) || ' — ' else '' end
    || 'Délégation étudiante de la Faculté de Droit et de Criminologie</p>';
  perform public.fm_mail(trim(i.email), v_sujet, v_html,
    case when c.nom is not null then 'Commission ' || c.nom else 'Délégation étudiante' end);
end $$;

revoke execute on function public.bil_mail_bienvenue(uuid) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public.bil_scan(p_code text, p_evenements uuid[] DEFAULT NULL::uuid[], p_scan_code text DEFAULT NULL::text, p_scanne_le timestamp with time zone DEFAULT NULL::timestamp with time zone, p_appareil text DEFAULT NULL::text, p_horsligne boolean DEFAULT false, p_par text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_code text := public.bil_norm_code(p_code); ids uuid[]; i public.bil_inscriptions; r record; v_lien uuid;
  quand timestamptz := least(coalesce(p_scanne_le, now()), now()); res text; doublon boolean := false; v_par text;
begin
  if coalesce(p_scan_code,'') <> '' then
    select * into r from public.bil_scan_lien_resoudre(p_scan_code);
    if (r.lien).id is null then return jsonb_build_object('resultat', 'acces', 'message', 'Lien de scan invalide, révoqué ou expiré.'); end if;
    ids := r.ids; v_lien := (r.lien).id; v_par := (r.lien).prenom || ' (lien)';
    update public.bil_scan_liens set nb_scans = nb_scans + 1, dernier_scan = now() where id = v_lien;
  else
    if auth.uid() is null then return jsonb_build_object('resultat', 'acces', 'message', 'Connexion requise.'); end if;
    select array_agg(x) into ids from unnest(coalesce(p_evenements,'{}')) x where public.bil_peut_evenement(x);
    select trim(coalesce(prenom,'') || ' ' || coalesce(nom,'')) into v_par from public.ca_membres where id = auth.uid();
  end if;
  if quand < now() - interval '3 days' then quand := now(); end if;
  select * into i from public.bil_inscriptions where code = v_code and evenement_id = any(coalesce(ids,'{}'));
  if not found then
    insert into public.bil_scans(evenement_id, code, resultat, appareil, par, horsligne, scanne_le, lien_id)
    values (case when array_length(ids,1) = 1 then ids[1] end, left(v_code, 40), 'inconnu', p_appareil, v_par, p_horsligne, quand, v_lien);
    return jsonb_build_object('resultat', 'inconnu', 'code', v_code);
  end if;
  if i.statut <> 'inscrit' then
    insert into public.bil_scans(evenement_id, inscription_id, code, resultat, appareil, par, horsligne, scanne_le, lien_id)
    values (i.evenement_id, i.id, v_code, 'invalide', p_appareil, v_par, p_horsligne, quand, v_lien);
    return jsonb_build_object('resultat', 'invalide', 'statut', i.statut, 'nom', i.nom, 'prenom', i.prenom, 'id', i.id);
  end if;
  update public.bil_inscriptions set entre_le = quand, entre_par = v_par, entre_appareil = p_appareil
   where id = i.id and entre_le is null returning * into i;
  if found then
    res := 'ok';
    -- 13/12/2026 : mail de bienvenue (une seule fois, au premier scan valide) ; ne bloque jamais l'entrée.
    begin perform public.bil_mail_bienvenue(i.id); exception when others then null; end;
  else
    select * into i from public.bil_inscriptions where code = v_code; res := 'deja';
    doublon := p_horsligne and coalesce(i.entre_appareil,'') <> coalesce(p_appareil,'');
  end if;
  insert into public.bil_scans(evenement_id, inscription_id, code, resultat, appareil, par, horsligne, scanne_le, lien_id)
  values (i.evenement_id, i.id, v_code, case when doublon then 'doublon' else res end, p_appareil, v_par, p_horsligne, quand, v_lien);
  return jsonb_build_object('resultat', res, 'doublon', doublon, 'id', i.id, 'evenement_id', i.evenement_id, 'nom', i.nom, 'prenom', i.prenom,
    'entre_le', i.entre_le, 'entre_par', i.entre_par, 'entre_appareil', i.entre_appareil);
end $function$;
