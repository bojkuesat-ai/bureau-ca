-- =====================================================================
-- Fin de mandat — purge 60 jours après la suppression (05/12/2026).
-- Appliqué sur le projet (migration « fin_mandat_purge_60j »).
--
-- Avant : après la suppression du 01/07/2027, les copies des archives et la
-- sauvegarde finale restaient sans limite dans le stockage privé « fin-mandat »
-- (espace Propriétaire). Le propriétaire gardait donc les données du BE.
-- Maintenant : 60 jours après la suppression (suppression_fait + 60 jours),
-- la fonction Edge « fin-mandat » (v4) supprime tout le stockage « fin-mandat »,
-- note la purge (fin_mandat.purge_fait, fin_mandat_envois) et prévient le propriétaire.
-- Le délai est aussi dans la fonction Edge (PURGE_JOURS = 60) : garder les deux identiques.
-- =====================================================================

alter table public.fin_mandat add column if not exists purge_fait timestamptz;

-- Tâche toutes les 10 min : n'appelle la fonction Edge que lorsqu'une étape est due
-- (nouvelle étape : la purge, quand la fin de mandat est « terminée »).
create or replace function public.fin_mandat_tick()
returns text language plpgsql security definer set search_path to 'public', 'net' as $$
declare f fin_mandat; v_anon text := 'sb_publishable_xoVRiE99YOepw-sb5Tmtcg_SJ3VE_0s';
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
  if (now() >= f.archives_le and f.archives_envoye is null) or (now() >= f.suppression_le and f.suppression_fait is null) then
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
