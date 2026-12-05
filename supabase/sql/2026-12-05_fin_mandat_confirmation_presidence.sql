-- =====================================================================
-- Fin de mandat — rien n'est effacé sans la confirmation de la présidence (05/12/2026).
--
-- Avant : le jour de la suppression, tout était vidé dès que les archives étaient
-- envoyées (liens de 30 jours) et la sauvegarde finale faite, même si personne
-- n'avait téléchargé les archives.
-- Maintenant :
--   - le mail des archives envoyé à la présidente contient un bouton « Confirmer la
--     réception des archives » (page confirmer-archives.html, jeton à usage unique,
--     seul son hash est en base : fin_mandat.reception_jeton_hash) ;
--     s'il n'y a pas de présidente parmi les destinataires, c'est la secrétaire ;
--   - tant que ce n'est pas confirmé : pas de sauvegarde finale ni de suppression,
--     rappel à la présidente 3 jours après l'envoi puis tous les 7 jours (liens neufs) ;
--   - fin_mandat_vider() refuse de vider sans cette confirmation ;
--   - les mails rappellent l'obligation légale : 7 ans (10 ans en fiscal / TVA).
-- Fonction Edge « fin-mandat » v5 et page confirmer-archives.html (même date).
-- =====================================================================

alter table public.fin_mandat add column if not exists reception_confirmee timestamptz;
alter table public.fin_mandat add column if not exists reception_par text;
alter table public.fin_mandat add column if not exists reception_jeton_hash text;
alter table public.fin_mandat add column if not exists relance_reception timestamptz;

-- Tâche toutes les 10 min : n'appelle la fonction Edge que lorsqu'une étape est due.
create or replace function public.fin_mandat_tick()
returns text language plpgsql security definer set search_path to 'public', 'net' as $$
declare f fin_mandat; v_anon text := 'sb_publishable_xoVRiE99YOepw-sb5Tmtcg_SJ3VE_0s'; v_appel boolean := false;
begin
  select * into f from fin_mandat where id = 1;
  if not found then return 'rien'; end if;
  if f.statut = 'termine' then
    if f.purge_fait is null and f.suppression_fait is not null and now() >= f.suppression_fait + interval '60 days' then
      perform net.http_post(
        url := 'https://mlgzdfyqjhvyubrywuim.supabase.co/functions/v1/fin-mandat',
        headers := jsonb_build_object('Content-Type', 'application/json', 'Authorization', 'Bearer ' || v_anon, 'apikey', v_anon,
                     'x-cron-secret', (select cron_secret from public.bil_config where id = 1)),
        body := jsonb_build_object('action', 'tick'), timeout_milliseconds := 10000);
      return 'purge';
    end if;
    return 'rien';
  end if;
  if f.statut <> 'programme' then return 'rien'; end if;
  if now() >= f.prevenance_le and f.prevenance_fait is null and now() < f.archives_le then
    perform fin_mandat_prevenir(); return 'prévenance';
  end if;
  -- Archives à faire, ou suppression due ET réception confirmée par la présidence.
  if (now() >= f.archives_le and f.archives_envoye is null)
     or (now() >= f.suppression_le and f.suppression_fait is null and f.reception_confirmee is not null) then
    v_appel := true;
  end if;
  -- Rappel à la présidence : 3 jours après l'envoi des archives, puis tous les 7 jours.
  if f.archives_envoye is not null and f.reception_confirmee is null
     and now() >= coalesce(f.relance_reception + interval '7 days', f.archives_envoye + interval '3 days') then
    v_appel := true;
  end if;
  if v_appel then
    if f.en_cours is not null and f.en_cours > now() - interval '9 minutes' then return 'en cours'; end if;
    perform net.http_post(
      url := 'https://mlgzdfyqjhvyubrywuim.supabase.co/functions/v1/fin-mandat',
      headers := jsonb_build_object('Content-Type', 'application/json', 'Authorization', 'Bearer ' || v_anon, 'apikey', v_anon,
                   'x-cron-secret', (select cron_secret from public.bil_config where id = 1)),
      body := jsonb_build_object('action', 'tick'), timeout_milliseconds := 10000);
    return 'étape';
  end if;
  return 'rien';
end $$;
revoke all on function public.fin_mandat_tick() from public, anon, authenticated;

-- Patches ciblés (le reste des fonctions est inchangé ; chaque motif doit être trouvé).
do $m$
declare d text;
begin
  -- 1) Vidage : refusé sans la confirmation de la présidence.
  select pg_get_functiondef('public.fin_mandat_vider'::regproc) into d;
  if position('reception_confirmee' in d) = 0 then
    d := replace(d, $x$  if f.sauvegarde is null then raise exception 'Sauvegarde finale absente : suppression refusée.'; end if;$x$,
      $x$  if f.sauvegarde is null then raise exception 'Sauvegarde finale absente : suppression refusée.'; end if;
  if f.reception_confirmee is null then raise exception 'Réception des archives non confirmée par la présidence : suppression refusée.'; end if;$x$);
    if position('reception_confirmee' in d) = 0 then raise exception 'fin_mandat_vider : motif introuvable'; end if;
    execute d;
  end if;

  -- 2) Nouvelles dates d'archives : la confirmation et le rappel repartent de zéro.
  select pg_get_functiondef('public.fin_mandat_regler'::regproc) into d;
  if position('reception_confirmee' in d) = 0 then
    d := replace(d, $x$    archives_envoye = case when p_archives > now() then null else archives_envoye end,$x$,
      $x$    archives_envoye = case when p_archives > now() then null else archives_envoye end,
    reception_confirmee = case when p_archives > now() then null else reception_confirmee end,
    reception_par = case when p_archives > now() then null else reception_par end,
    reception_jeton_hash = case when p_archives > now() then null else reception_jeton_hash end,
    relance_reception = case when p_archives > now() then null else relance_reception end,$x$);
    if position('reception_confirmee' in d) = 0 then raise exception 'fin_mandat_regler : motif introuvable'; end if;
    execute d;
  end if;

  -- 3) État affiché au propriétaire : jamais le hash du jeton.
  select pg_get_functiondef('public.fin_mandat_etat'::regproc) into d;
  if position('reception_jeton_hash' in d) = 0 then
    d := replace(d, $x$to_jsonb(f) - 'en_cours'$x$, $x$to_jsonb(f) - 'en_cours' - 'reception_jeton_hash'$x$);
    if position('reception_jeton_hash' in d) = 0 then raise exception 'fin_mandat_etat : motif introuvable'; end if;
    execute d;
  end if;

  -- 4) Mail de prévenance : la suppression attend la confirmation de la présidence.
  select pg_get_functiondef('public.fin_mandat_prevenir'::regproc) into d;
  if position('confirmé avoir reçu' in d) = 0 then
    d := replace(d, $x$Le nouveau CA repartira d''une application vide.</p>'$x$,
      $x$Le nouveau CA repartira d''une application vide.</p>'
      || '<p>La suppression n''a lieu qu''après que la présidence a confirmé avoir reçu et téléchargé les archives.</p>'$x$);
    if position('confirmé avoir reçu' in d) = 0 then raise exception 'fin_mandat_prevenir : motif introuvable'; end if;
    execute d;
  end if;
end $m$;
