-- 14/12/2026 — Blocage d'un budget « par décision du CA » (premier usage : budget CES).
-- Ce n'est PAS une réserve du trésorier : niveau propre « decision_ca » dans ca_budget_reserves,
-- affiché à part dans le CA et la Caisse, avec le message du CA seul.
-- · Effet identique à une réserve suspensive : plus aucune demande sur le budget, demandes urgentes
--   de ses titulaires bloquées (message du CA, jamais « réserve du trésorier »).
-- · Seule la Présidente (fonction « Président », double authentification) peut le lever.
--   Le trésorier ne peut ni le lever, ni le modifier, ni en créer un depuis l'app.

alter table public.ca_budget_reserves drop constraint ca_budget_reserves_niveau_check,
  add constraint ca_budget_reserves_niveau_check check (niveau = any (array['remarque','reserve','defavorable','decision_ca']));

-- Message affiché pour un budget gelé. Si une décision du CA est active : « DECISION_CA:<texte> »
-- (les apps reconnaissent le préfixe et n'affichent que le texte).
create or replace function public.caisse_budget_gel(p_budget text)
returns text language sql stable security definer set search_path to 'public' as $$
  select coalesce(
    (select 'DECISION_CA:' || string_agg(r.texte, ' · ' order by r.created_at)
       from public.ca_budget_reserves r
      where r.budget_id = p_budget and r.niveau = 'decision_ca' and r.levee_at is null
     having count(*) > 0),
    (select string_agg(coalesce(nullif(trim(r.condition),''), r.texte), ' · ' order by r.created_at)
       from public.ca_budget_reserves r
      where r.budget_id = p_budget and r.suspensive and r.levee_at is null));
$$;

-- Garde : une décision du CA ne se crée, ne se modifie et ne se lève que par la Présidente
-- (ou par le serveur). Un trésorier passe par les règles habituelles pour ses propres réserves.
create or replace function public.ca_budget_reserves_garde_ca()
returns trigger language plpgsql set search_path to 'public', 'pg_temp' as $$
begin
  if current_user not in ('authenticated', 'anon') then return new; end if;
  if (tg_op = 'INSERT' and new.niveau = 'decision_ca')
     or (tg_op = 'UPDATE' and (old.niveau = 'decision_ca' or new.niveau = 'decision_ca')) then
    if not (public.ca_is_presidente() and public.mfa_ok()) then
      raise exception 'Ce blocage a été décidé par le CA : seule la Présidente peut le lever.' using errcode = 'P0001';
    end if;
    if tg_op = 'UPDATE' and (new.niveau is distinct from old.niveau or new.texte is distinct from old.texte
        or new.budget_id is distinct from old.budget_id or new.suspensive is distinct from old.suspensive) then
      raise exception 'Une décision du CA ne se modifie pas : elle se lève.' using errcode = 'P0001';
    end if;
  end if;
  return new;
end $$;

create or replace trigger a1_garde_decision_ca before insert or update on public.ca_budget_reserves
  for each row execute function public.ca_budget_reserves_garde_ca();

-- La Présidente peut lever (mettre à jour) une décision du CA ; le reste ne change pas.
create policy ca_budget_reserves_levee_presidente on public.ca_budget_reserves
  for update to authenticated
  using (niveau = 'decision_ca' and public.ca_is_presidente())
  with check (niveau = 'decision_ca' and public.ca_is_presidente());

-- Contrôle des demandes : message du CA seul, vérifié avant le blocage des urgences par compte.
CREATE OR REPLACE FUNCTION public.caisse_controle_budget()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_cfg jsonb; v_regle text; v_oblig boolean;
  v_total numeric; v_titre text; v_cons numeric; v_mes_resa numeric; v_fin date; v_gel text;
  v_lim int; v_nb int; v_nouvelle_urg boolean; v_ca text;
begin
  if v_uid is null or public.caisse_est_tresorier() then return new; end if;
  if new.status = 'Refusée' then return new; end if;
  -- TB : contrôlée par tb_controle_requests
  if new.tb_id is not null and new.budget_id is null and not coalesce(new.hors_budget, false) then return new; end if;

  if tg_op = 'UPDATE' then
    if new.amount is not distinct from old.amount
       and new.budget_id is not distinct from old.budget_id
       and new.hors_budget is not distinct from old.hors_budget
       and new.expense_date is not distinct from old.expense_date
       and old.status <> 'Refusée' then
      return new;
    end if;
    if new.budget_id is not distinct from old.budget_id
       and new.hors_budget is not distinct from old.hors_budget
       and new.amount <= old.amount
       and new.expense_date is not distinct from old.expense_date
       and old.status <> 'Refusée' then
      return new;
    end if;
  end if;

  select compta into v_cfg from public.caisse_config where id = 1;
  v_cfg := coalesce(v_cfg, '{}'::jsonb);
  v_regle := v_cfg -> 'budgetObligMembres' ->> new.user_id::text;
  v_oblig := case v_regle when 'toujours' then true when 'jamais' then false
                          else coalesce((v_cfg ->> 'budgetOblig')::boolean, false) end;

  if coalesce(new.hors_budget, false) then
    v_nouvelle_urg := tg_op = 'INSERT' or not coalesce(old.hors_budget, false);
    if length(trim(coalesce(new.urgence_motif, ''))) < 10 then
      raise exception 'Demande urgente : expliquez pourquoi elle est urgente (10 caractères minimum).';
    end if;
    -- 14/12/2026 : budget du demandeur bloqué par décision du CA → message du CA seul
    if v_nouvelle_urg then
      select string_agg(distinct substr(public.caisse_budget_gel(b.id::text), 13), ' · ') into v_ca from public.budgets_caisse() b
      where public.caisse_budget_gel(b.id::text) like 'DECISION_CA:%'
        and public.caisse_budget_cloture(b.id::text) is null
        and (b.id::text = new.budget_id::text or to_jsonb(b.membres) ? new.user_id::text);
      if v_ca is not null then raise exception '%', v_ca; end if;
    end if;
    if v_nouvelle_urg and coalesce((v_cfg -> 'urgDesactive' ->> new.user_id::text)::boolean, false) then
      raise exception 'Les demandes urgentes hors budget ne sont pas ouvertes pour votre compte. Contactez le trésorier.';
    end if;
    -- un budget du demandeur suspendu par une réserve du trésorier bloque aussi ses demandes urgentes
    if v_nouvelle_urg then
      select string_agg(b.titre, ' », « ') into v_gel from public.budgets_caisse() b
      where public.caisse_budget_gel(b.id::text) is not null
        and public.caisse_budget_cloture(b.id::text) is null
        and (b.id::text = new.budget_id::text or to_jsonb(b.membres) ? new.user_id::text);
      if v_gel is not null then
        raise exception 'Les demandes urgentes sont bloquées : votre budget « % » est suspendu par une réserve du trésorier. Contactez le trésorier.', v_gel;
      end if;
    end if;
    v_lim := coalesce(nullif(v_cfg ->> 'urgLimiteMois', '')::int, 0);
    if v_nouvelle_urg and v_lim > 0 then
      select count(*) into v_nb from public.requests r
      where r.user_id = new.user_id and r.hors_budget and r.status <> 'Refusée' and r.id <> new.id
        and to_char(r.created_at at time zone 'Europe/Brussels', 'YYYY-MM')
          = to_char(now() at time zone 'Europe/Brussels', 'YYYY-MM');
      if v_nb >= v_lim then
        raise exception 'Limite atteinte : % demande(s) urgente(s) hors budget maximum par mois. Contactez le trésorier.', v_lim;
      end if;
    end if;
  end if;

  if new.budget_id is null then
    if v_oblig and not coalesce(new.hors_budget, false) then
      raise exception 'Budget obligatoire : choisissez un de vos budgets approuvés, ou faites une demande urgente hors budget.';
    end if;
    return new;
  end if;

  perform pg_advisory_xact_lock(hashtext('caisse_budget:' || new.budget_id::text));

  select b.titre into v_titre from public.budgets_caisse() b where b.id::text = new.budget_id::text;
  if not found then
    raise exception 'Ce budget n''est pas (ou plus) un de vos budgets approuvés.';
  end if;
  if exists(select 1 from public.ca_budgets c where c.id::text = new.budget_id::text and c.parent_budget_id is not null) then
    raise exception 'Rattachez la demande au budget principal, pas à son complément.';
  end if;
  if public.caisse_budget_cloture(new.budget_id::text) is not null then
    raise exception 'Le budget « % » est clôturé : plus aucune demande ne peut y être rattachée.', v_titre;
  end if;

  v_gel := public.caisse_budget_gel(new.budget_id::text);
  if v_gel like 'DECISION_CA:%' then
    raise exception '%', substr(v_gel, 13);
  end if;
  if v_gel is not null then
    raise exception 'Budget « % » gelé : en attente de levée de la réserve du trésorier (%). Les demandes urgentes sont aussi bloquées tant que la réserve n''est pas levée.', v_titre, v_gel;
  end if;

  v_fin := public.caisse_budget_fin(new.budget_id::text);
  if v_fin is not null and new.expense_date > v_fin then
    raise exception 'Budget « % » utilisable jusqu''au % seulement : il ne couvre pas une dépense du %.',
      v_titre, to_char(v_fin, 'DD/MM/YYYY'), to_char(new.expense_date, 'DD/MM/YYYY');
  end if;

  if not coalesce(new.hors_budget, false) then
    v_total := public.caisse_budget_total(new.budget_id::text);
    v_cons := public.caisse_budget_engage(new.budget_id::text, new.id);
    -- les réservations du demandeur sur ce budget sont consommées par cette demande
    select coalesce(sum(x.montant), 0) into v_mes_resa from public.caisse_budget_reservations x
      where x.budget_id = new.budget_id::text and x.user_id = new.user_id and x.statut = 'active';
    v_cons := v_cons - v_mes_resa;
    if v_cons + new.amount > v_total + 0.005 then
      raise exception 'Budget atteint : il reste % € sur « % » et votre demande fait % €. Si c''est urgent, faites une demande urgente hors budget.',
        to_char(greatest(v_total - v_cons, 0), 'FM999999990.00'), v_titre, to_char(new.amount, 'FM999999990.00');
    end if;
  end if;
  return new;
end $function$;

-- Réservations de budget (trésorier) : message neutre, sans attribuer le gel au trésorier.
do $m$
declare f text; d text;
begin
  foreach f in array array['public.caisse_reserver','public.caisse_modifier_reservation'] loop
    select pg_get_functiondef(p.oid) into d from pg_proc p where p.oid = to_regproc(f);
    if d is not null and position('gelé par une réserve du trésorier.' in d) > 0 then
      execute replace(d, 'gelé par une réserve du trésorier.', 'gelé (réserve suspensive ou décision du CA).');
    end if;
  end loop;
end $m$;
