-- 13/12/2026 — Sécurité des demandes (point 3 de la vérification du 13/12) :
-- 1) un membre ne peut ni pré-remplir à la création ni modifier ensuite les champs réservés
--    au trésorier (payée, décidée, exportée, preuve validée, relances, classement, signature…).
--    Seuls les appels directs d'un compte (app / API, rôle « authenticated » ou « anon ») sont
--    contrôlés : le trésorier et les fonctions serveur (ajouter_preuves, caisse_demande_signer,
--    caisse_decider…) passent. Le membre peut toujours VIDER décision / preuve validée
--    (renvoi d'une demande refusée ou à corriger).
-- 2) caisse_decider : si l'app envoie l'IBAN que le trésorier a vu (iban_vu / benef_iban_vu)
--    et que la demande a changé depuis, la décision est refusée (« rechargez »).

create or replace function public.requests_champs_reserves()
returns trigger language plpgsql set search_path to 'public', 'pg_temp' as $$
begin
  -- pas SECURITY DEFINER : current_user vaut « authenticated » pour un appel direct,
  -- et le propriétaire de la fonction pour un appel venant d'une fonction serveur.
  if current_user not in ('authenticated', 'anon') or public.is_tresorier() then return new; end if;
  if tg_op = 'INSERT' then
    new.paid_at := null; new.decided_at := null; new.exported_at := null; new.decision_note := '';
    new.preuve_validee_at := null; new.preuve_validee_par := null;
    new.preuve_non_donnee_at := null; new.preuve_non_donnee_motif := null;
    new.relance_at := null; new.preuve_relance_at := null;
    new.reexamen_at := null; new.reexamen_msg := null;
    new.origin_expense := null; new.hors_budget_assume := false; new.signature_code := null;
    return new;
  end if;
  if new.paid_at is distinct from old.paid_at
     or new.exported_at is distinct from old.exported_at
     or new.relance_at is distinct from old.relance_at
     or new.preuve_relance_at is distinct from old.preuve_relance_at
     or new.origin_expense is distinct from old.origin_expense
     or new.hors_budget_assume is distinct from old.hors_budget_assume
     or new.signature_code is distinct from old.signature_code
     or new.kind is distinct from old.kind
     or (new.decided_at is distinct from old.decided_at and new.decided_at is not null)
     or (new.decision_note is distinct from old.decision_note and coalesce(new.decision_note, '') <> '')
     or (new.preuve_validee_at is distinct from old.preuve_validee_at and new.preuve_validee_at is not null)
     or (new.preuve_validee_par is distinct from old.preuve_validee_par and new.preuve_validee_par is not null) then
    raise exception 'Ce champ est réservé au trésorier.' using errcode = 'P0001';
  end if;
  return new;
end $$;

create or replace trigger a2_champs_reserves before insert or update on public.requests
  for each row execute function public.requests_champs_reserves();

create or replace function public.caisse_decider(p_id uuid, p_statut_attendu text, p_patch jsonb, p_evenement text, p_mail jsonb DEFAULT NULL::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'net'
AS $function$
declare
  v_cles text[] := array['status','decision_note','decided_at','paid_at','pay_mode','attachments',
                         'reexamen_msg','reexamen_at','exported_at','iban_vu','benef_iban_vu'];
  k text; q requests; v_avant text; v_nom text; v_to text; v_html text; v_sujet text;
  v_net bigint; v_code text; v_change boolean; v_iban text; v_biban text;
begin
  if auth.uid() is null then raise exception 'Connexion requise.'; end if;
  if not is_tresorier() then raise exception 'Réservé au trésorier.'; end if;
  if not mfa_ok() then raise exception 'Entrez votre code de double authentification.'; end if;
  if jsonb_typeof(p_patch) <> 'object' then raise exception 'Modification invalide.'; end if;
  for k in select jsonb_object_keys(p_patch) loop
    if not (k = any(v_cles)) then raise exception 'Champ non autorisé : %', k; end if;
  end loop;

  select status, iban, beneficiary_iban into v_avant, v_iban, v_biban from requests where id = p_id for update;
  if not found then raise exception 'Demande introuvable.'; end if;
  if v_avant is distinct from p_statut_attendu then
    return jsonb_build_object('ok', false, 'conflit', true, 'statut', v_avant);
  end if;
  -- 13/12/2026 : l'IBAN a-t-il changé depuis que le trésorier a ouvert la demande ?
  if (p_patch ? 'iban_vu' and upper(regexp_replace(coalesce(p_patch->>'iban_vu', ''), '\s', '', 'g'))
                              is distinct from upper(regexp_replace(coalesce(v_iban, ''), '\s', '', 'g')))
     or (p_patch ? 'benef_iban_vu' and upper(regexp_replace(coalesce(p_patch->>'benef_iban_vu', ''), '\s', '', 'g'))
                              is distinct from upper(regexp_replace(coalesce(v_biban, ''), '\s', '', 'g'))) then
    raise exception 'Le compte bancaire de cette demande a été modifié depuis que vous l''avez ouverte. Rechargez la demande et vérifiez l''IBAN avant de décider.';
  end if;

  update requests set
    status        = case when p_patch ? 'status'        then p_patch->>'status'                   else status end,
    decision_note = case when p_patch ? 'decision_note' then p_patch->>'decision_note'            else decision_note end,
    decided_at    = case when p_patch ? 'decided_at'    then (p_patch->>'decided_at')::timestamptz else decided_at end,
    paid_at       = case when p_patch ? 'paid_at'       then (p_patch->>'paid_at')::timestamptz    else paid_at end,
    pay_mode      = case when p_patch ? 'pay_mode'      then p_patch->>'pay_mode'                 else pay_mode end,
    attachments   = case when p_patch ? 'attachments'   then p_patch->'attachments'               else attachments end,
    reexamen_msg  = case when p_patch ? 'reexamen_msg'  then p_patch->>'reexamen_msg'             else reexamen_msg end,
    reexamen_at   = case when p_patch ? 'reexamen_at'   then (p_patch->>'reexamen_at')::timestamptz else reexamen_at end,
    exported_at   = case when p_patch ? 'exported_at'   then (p_patch->>'exported_at')::timestamptz else exported_at end
  where id = p_id
  returning * into q;

  v_change := q.status is distinct from v_avant;
  v_code := case when v_change then q.decision_code else null end;
  select name into v_nom from profiles where id = auth.uid();

  insert into events (request_id, who, what)
  values (p_id, coalesce(v_nom, ''), left(coalesce(nullif(p_evenement, ''), 'Décision du trésorier')
    || case when v_code is not null then ' — code de vérification ' || v_code else '' end, 1000));

  if p_mail is not null and jsonb_typeof(p_mail) = 'object' then
    select email into v_to from profiles where id = q.user_id;
    if coalesce(v_to, '') = '' then
      return jsonb_build_object('ok', true, 'code', v_code, 'statut', q.status, 'mail_erreur', 'adresse du membre introuvable');
    end if;
    v_sujet := left(coalesce(p_mail->>'sujet', 'Caisse — ' || coalesce(q.object, '')), 300);
    v_html := replace(coalesce(p_mail->>'html', ''), '{{CODE_DECISION}}', coalesce(v_code, ''));
    v_net := caisse_envoyer_mail(v_to, v_sujet, v_html, nullif(p_mail->>'reply_to', ''));
    insert into caisse_mails (destinataire, sujet, html, expediteur, reply_to, ok, erreur, lot, auteur, net_id)
    values (v_to, v_sujet, left(v_html, 200000), 'Trésorerie du BE <noreply@bureauetuidant.xyz>',
            nullif(p_mail->>'reply_to', ''), true, null, nullif(p_mail->>'lot', ''), coalesce(v_nom, ''), v_net);
  end if;

  return jsonb_build_object('ok', true, 'code', v_code, 'statut', q.status, 'mail_id', v_net);
end $function$;
