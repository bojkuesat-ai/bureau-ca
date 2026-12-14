-- 14/12/2026 : le trésorier reçoit un mail quand la Présidente lève
--   • un blocage de budget décidé par le CA (ca_budget_reserves, niveau « decision_ca ») ;
--   • une suspension de membre décidée par le CA (ca_suspensions).
-- Destinataires : les comptes « tresorier » de la caisse (adresse lue dans profiles, jamais écrite ici).

create or replace function public.ca_notifier_levee() returns trigger
language plpgsql security definer set search_path = public, extensions, pg_temp as $$
declare
  v_nom text; v_sujet text; v_quoi text; v_suite text; v_html text; v_quand text; v_to text; v_net bigint;
  e text;
begin
  if old.levee_at is not null or new.levee_at is null then return null; end if;
  if tg_table_name = 'ca_budget_reserves' then
    if new.niveau is distinct from 'decision_ca' then return null; end if;
    select titre into v_nom from public.ca_budgets where id::text = new.budget_id::text;
    v_nom := coalesce(nullif(trim(v_nom), ''), 'budget');
    v_sujet := 'Budget débloqué par la Présidente — ' || v_nom;
    v_quoi := 'le blocage décidé par le CA sur le budget « ' || replace(replace(replace(v_nom, '&', '&amp;'), '<', '&lt;'), '>', '&gt;') || ' »';
    v_suite := 'Les demandes sur ce budget sont de nouveau possibles.';
  else
    select nullif(trim(coalesce(prenom, '') || ' ' || coalesce(nom, '')), '') into v_nom from public.ca_membres where id = new.membre_id;
    v_nom := coalesce(v_nom, 'un membre');
    v_sujet := 'Suspension levée par la Présidente — ' || v_nom;
    v_quoi := 'la suspension de ' || replace(replace(replace(v_nom, '&', '&amp;'), '<', '&lt;'), '>', '&gt;');
    v_suite := 'Ses demandes de budget et ses demandes urgentes sont de nouveau possibles.';
  end if;
  v_quand := to_char(new.levee_at at time zone 'Europe/Brussels', 'DD/MM/YYYY à HH24:MI');
  e := replace(replace(replace(coalesce(new.levee_par, 'la Présidente'), '&', '&amp;'), '<', '&lt;'), '>', '&gt;');
  v_html := '<p>Bonjour,</p><p>' || e || ' a levé ' || v_quoi || ', le ' || v_quand || '.</p>'
    || case when coalesce(trim(new.levee_note), '') <> ''
            then '<p>Commentaire : ' || replace(replace(replace(trim(new.levee_note), '&', '&amp;'), '<', '&lt;'), '>', '&gt;') || '</p>'
            else '' end
    || '<p>' || v_suite || '</p><p style="color:#777;font-size:12px">Message automatique de la caisse.</p>';
  for v_to in select p.email from public.profiles p
               where to_jsonb(p) ->> 'role' = 'tresorier' and coalesce(p.email, '') <> '' loop
    v_net := public.caisse_envoyer_mail(v_to, v_sujet, v_html, null);
    insert into public.caisse_mails (destinataire, sujet, html, expediteur, reply_to, ok, erreur, lot, auteur, net_id)
    values (v_to, v_sujet, v_html, 'Trésorerie du BE <noreply@bureauetuidant.xyz>', null, true, null, null,
            'Notification automatique', v_net);
  end loop;
  return null;
exception when others then
  raise warning 'ca_notifier_levee (%) : % %', tg_table_name, sqlstate, sqlerrm;   -- ne bloque jamais la levée
  return null;
end $$;

revoke all on function public.ca_notifier_levee() from public, anon, authenticated;

create trigger zz_notif_levee after update of levee_at on public.ca_budget_reserves
  for each row execute function public.ca_notifier_levee();
create trigger zz_notif_levee after update of levee_at on public.ca_suspensions
  for each row execute function public.ca_notifier_levee();
