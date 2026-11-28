-- =====================================================================
--  Gestion journalière sans signature (28/11/2026) — migration gj_sans_signature
--  Décision du trésorier : la double signature n'est plus demandée.
--  - gj_creer : plus de mot de passe ni de signature ; l'acte est « valide » dès sa création ;
--    plus de mail « un acte attend votre signature ».
--  - Les actes en attente passent à « valide ». Les signatures déjà données restent affichées.
--  gj_signer reste en base (plus appelé par l'app).
-- =====================================================================
create or replace function public.gj_creer(p_type text, p_intitule text, p_description text, p_montant numeric, p_date date,
  p_budget uuid default null::uuid, p_liens jsonb default '[]'::jsonb)
 returns uuid language plpgsql security definer set search_path to 'public', 'pg_temp' as $function$
declare
  r text := public.gj__role(); a public.gj_actes; v_annee int; v_num int; total numeric; v_id uuid := gen_random_uuid();
begin
  if r is null then raise exception 'Réservé au trésorier et à la présidente.'; end if;
  if p_type not in ('budget','depense') then raise exception 'Type inconnu.'; end if;
  if trim(coalesce(p_intitule,'')) = '' then raise exception 'Indiquez un intitulé.'; end if;
  if p_date is null then raise exception 'Indiquez la date de la décision.'; end if;
  if p_date > (now() at time zone 'Europe/Brussels')::date then raise exception 'La date de la décision ne peut pas être dans le futur.'; end if;
  if p_budget is not null and (p_type <> 'depense' or not exists
       (select 1 from public.gj_actes b where b.id = p_budget and b.type = 'budget' and b.statut <> 'refuse')) then
    raise exception 'Budget de gestion journalière introuvable.';
  end if;

  lock table public.gj_actes in share row exclusive mode;
  v_annee := extract(year from p_date)::int;
  select coalesce(max(numero),0) + 1 into v_num from public.gj_actes where annee = v_annee;

  insert into public.gj_actes (id, annee, numero, type, intitule, description, montant, date_decision, budget_id,
                               cree_par, cree_role, statut)
  values (v_id, v_annee, v_num, p_type, trim(p_intitule), coalesce(trim(p_description),''),
          round(coalesce(p_montant,0),2), p_date, p_budget, auth.uid(), r, 'valide');

  if p_type = 'depense' and jsonb_array_length(coalesce(p_liens,'[]'::jsonb)) > 0 then
    total := public.gj__liens_maj(v_id, p_liens);
    update public.gj_actes set montant = total where id = v_id;
  end if;
  select * into a from public.gj_actes where id = v_id;
  if a.montant <= 0 then raise exception 'Le montant doit être supérieur à zéro.'; end if;
  return v_id;
end; $function$;

update public.gj_actes set statut = 'valide', updated_at = now() where statut = 'attente';

-- migration gj_completer_sans_signature : « dépense urgente » possible sur un acte déjà valide,
-- par la personne qui l'a introduit (ou le trésorier).
create or replace function public.gj_completer(p_acte text, p_urgente boolean, p_motif_urgence text)
 returns void language plpgsql security definer set search_path to 'public' as $function$
declare v_role text; a gj_actes;
begin
  v_role := gj_mon_role();
  if v_role is null then raise exception 'Réservé aux délégués à la gestion journalière.'; end if;
  select * into a from gj_actes where id::text = p_acte for update;
  if not found then raise exception 'Acte introuvable.'; end if;
  if a.statut = 'refuse' then raise exception 'Acte refusé.'; end if;
  if a.type <> 'depense' then raise exception 'Seule une dépense peut être urgente.'; end if;
  if not (a.cree_par = auth.uid() or v_role = 'tresorier') then
    raise exception 'Seule la personne qui a introduit l''acte peut le marquer urgent.';
  end if;
  if p_urgente and coalesce(trim(p_motif_urgence), '') = '' then raise exception 'Le motif de l''urgence est obligatoire.'; end if;
  update gj_actes set urgente = coalesce(p_urgente, false),
    motif_urgence = case when p_urgente then trim(p_motif_urgence) end
  where id = a.id;
end $function$;
