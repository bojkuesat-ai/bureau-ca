-- =====================================================================
-- Page d'erreur (ca_meta.erreur_ca / erreur_caisse / erreur_billets) :
-- à chaque activation, changement de code ou désactivation,
--   1) mail automatique « Sécurité-BE » à la présidence et au secrétariat
--      (fin_mandat_destinataires(), rôles presidente et secretaire) ;
--   2) ligne dans le journal de sécurité (ca_audit), visible par l'Admin
--      (membre_id vide : la ligne n'est pas masquée comme celles du propriétaire).
-- Rien n'est retiré : la page d'erreur fonctionne comme avant.
-- 05/12/2026.
-- =====================================================================

create or replace function public.ca_meta_erreur_alerte()
 returns trigger language plpgsql security definer set search_path to 'public'
as $f$
declare
  a record; d record;
  v_uid uuid := auth.uid();
  v_qui text; v_mail_qui text;
  v_quand text := to_char(now() at time zone 'Europe/Brussels', 'DD/MM/YYYY "à" HH24"h"MI');
  v_lignes text := ''; v_apps text := ''; v_avant jsonb := '{}'; v_apres jsonb := '{}';
  v_html text; v_sujet text; v_nb int := 0;
begin
  for a in
    select * from (values
      ('ca',      'Espace CA',   old.erreur_ca,      new.erreur_ca),
      ('caisse',  'Caisse',      old.erreur_caisse,  new.erreur_caisse),
      ('billets', 'Billetterie', old.erreur_billets, new.erreur_billets)) v(app, lib, avant, apres)
    where coalesce(nullif(trim(v.avant), ''), '') is distinct from coalesce(nullif(trim(v.apres), ''), '')
  loop
    v_nb := v_nb + 1;
    v_apps := v_apps || case when v_apps = '' then '' else ', ' end || a.lib;
    v_avant := v_avant || jsonb_build_object(a.app, coalesce(nullif(trim(a.avant), ''), 'aucune'));
    v_apres := v_apres || jsonb_build_object(a.app, coalesce(nullif(trim(a.apres), ''), 'aucune'));
    v_lignes := v_lignes || '<li style="margin:0 0 6px"><b>' || a.lib || '</b> : ' ||
      case
        when coalesce(trim(a.apres), '') = '' then
          'page d''erreur <b>désactivée</b> (elle affichait le code ' || public.audit_txt(trim(a.avant)) || '). L''application est de nouveau accessible.'
        when coalesce(trim(a.avant), '') = '' then
          'page d''erreur <b>activée</b> (code ' || public.audit_txt(trim(a.apres)) || '). Les membres voient une page d''erreur à la place de l''application.'
        else
          'code de la page d''erreur changé (' || public.audit_txt(trim(a.avant)) || ' → ' || public.audit_txt(trim(a.apres)) || '). L''application reste remplacée par la page d''erreur.'
      end || '</li>';
  end loop;
  if v_nb = 0 then return null; end if;

  select nullif(trim(coalesce(m.prenom, '') || ' ' || coalesce(m.nom, '')), '')
         || case when m.role in ('owner', 'proprietaire') then ' (propriétaire)' else '' end,
         lower(u.email)
    into v_qui, v_mail_qui
    from public.ca_membres m left join auth.users u on u.id = m.id
   where m.id = v_uid;
  v_qui := coalesce(v_qui, case when v_uid is null then 'le serveur (tâche automatique ou script)' else 'un compte inconnu' end);

  -- 1) Journal de sécurité (visible par l'Admin).
  begin
    insert into public.ca_audit(membre_id, nom, email, statut_compte, app, categorie, action, cible, details, avant, apres, nuit)
    values (null, v_qui, v_mail_qui, 'membre', 'ca', 'comptes', 'Page d''erreur modifiée — ' || v_apps, v_apps,
            jsonb_build_object('table', 'ca_meta', 'auteur_id', v_uid), v_avant, v_apres, false);
  exception when others then
    raise warning 'ca_meta_erreur_alerte (journal) : % %', sqlstate, sqlerrm;
  end;

  -- 2) Mail à la présidence et au secrétariat.
  v_sujet := '🛑 Page d''erreur modifiée — ' || v_apps;
  v_html := '<h2 style="margin:0 0 10px">Page d''erreur : changement de réglage</h2>'
    || '<p>Le <b>' || v_quand || '</b>, <b>' || public.audit_txt(v_qui) || '</b> a modifié la page d''erreur des applications du Bureau étudiant :</p>'
    || '<ul style="padding-left:18px">' || v_lignes || '</ul>'
    || '<p style="color:#555">Ce mail est envoyé automatiquement à la présidence et au secrétariat à chaque activation ou désactivation de la page d''erreur. '
    || 'Le changement est aussi noté dans le journal de sécurité.</p>';
  for d in
    select distinct lower(trim(x->>'email')) as email
      from jsonb_array_elements(public.fin_mandat_destinataires()) x
     where x->>'role' in ('presidente', 'secretaire') and coalesce(x->>'email', '') <> ''
  loop
    begin
      perform public.mfa_mail(d.email, v_sujet, v_html);
    exception when others then
      raise warning 'ca_meta_erreur_alerte (mail %) : % %', d.email, sqlstate, sqlerrm;
    end;
  end loop;
  return null;
exception when others then
  raise warning 'ca_meta_erreur_alerte : % %', sqlstate, sqlerrm;   -- ne bloque jamais le réglage
  return null;
end $f$;

revoke all on function public.ca_meta_erreur_alerte() from public, anon, authenticated;

create or replace trigger zz_erreur_alerte
  after update of erreur_ca, erreur_caisse, erreur_billets on public.ca_meta
  for each row execute function public.ca_meta_erreur_alerte();
