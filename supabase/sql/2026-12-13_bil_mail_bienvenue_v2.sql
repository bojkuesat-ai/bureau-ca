-- 13/12/2026 (v2) — Mail de bienvenue au scan : texte raccourci, sans la mention « Délégation
-- étudiante ». Signature propre à chaque commission (bil_commissions.mail_signature, réglée en base :
-- le nom du ou de la responsable n'est pas écrit dans ce dépôt public). À défaut : « La commission X ».

alter table public.bil_commissions add column if not exists mail_signature text;

create or replace function public.bil_mail_bienvenue(p_ins uuid)
returns void language plpgsql security definer set search_path to 'public', 'pg_temp' as $$
declare i public.bil_inscriptions; e public.bil_evenements; c public.bil_commissions;
  v_diner boolean; v_noel boolean; v_sujet text; v_html text; v_sig text;
begin
  select * into i from public.bil_inscriptions where id = p_ins;
  if not found or coalesce(trim(i.email), '') = '' then return; end if;
  select * into e from public.bil_evenements where id = i.evenement_id;
  select * into c from public.bil_commissions where id = e.commission_id;
  v_diner := coalesce(e.titre, '') ~* 'd[iî]ner';
  v_noel := coalesce(e.titre, '') ~* 'no[eë]l';
  v_sujet := case when v_diner then 'Bienvenue au ' || e.titre else 'Bienvenue — ' || coalesce(e.titre, '') end
          || case when v_noel then ' 🎄' else '' end;
  v_sig := coalesce(nullif(trim(c.mail_signature), ''), case when c.nom is not null then 'La commission ' || c.nom end, '');
  v_html := '<p>Bonjour ' || public.audit_txt(coalesce(nullif(trim(i.prenom), ''), 'à toi')) || ',</p>'
    || '<p>Bienvenue et merci pour ta présence !<br>'
    || case when v_diner then 'Profite bien de ton dîner' else 'Profite bien de l''événement' end
    || case when v_noel then ' 🎄' else ' !' end || '</p>'
    || case when v_sig <> '' then '<p>' || replace(public.audit_txt(v_sig), E'\n', '<br>') || '</p>' else '' end;
  perform public.fm_mail(trim(i.email), v_sujet, v_html,
    case when c.nom is not null then 'Commission ' || c.nom else 'Billetterie' end);
end $$;

revoke execute on function public.bil_mail_bienvenue(uuid) from public, anon, authenticated;
