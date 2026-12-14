-- 14/12/2026 — « Retapez votre mot de passe » ne pouvait pas être contourné… sauf par un jeton
-- renouvelé : la vérification regardait l'heure d'émission du jeton (iat), qui change à chaque
-- renouvellement automatique de la session, sans mot de passe.
-- On regarde maintenant l'heure de la dernière saisie RÉELLE du mot de passe (claim « amr »,
-- méthode « password ») : elle ne change pas quand la session se renouvelle.
-- Utilisé par toutes les signatures et confirmations (caisse_mdp_ouvrir, sc_signer, pvs_signer,
-- procuration_signer, courrier_signer, ca_budget_certifier…), qui se font avec une connexion
-- fraîche par mot de passe : rien ne change pour l'utilisateur.

create or replace function public.sc_mdp_frais()
returns void language plpgsql stable set search_path = public, extensions, pg_temp as $$
declare v_ts bigint;
begin
  select max((e ->> 'timestamp')::bigint) into v_ts
    from jsonb_array_elements(coalesce(auth.jwt() -> 'amr', '[]'::jsonb)) e
   where e ->> 'method' = 'password';
  if coalesce(v_ts, 0) < extract(epoch from now())::bigint - 120 then
    raise exception 'Retapez votre mot de passe pour signer.';
  end if;
end $$;

create or replace function public.pvs_mdp_frais()
returns void language plpgsql stable set search_path = public, extensions, pg_temp as $$
declare v_ts bigint;
begin
  select max((e ->> 'timestamp')::bigint) into v_ts
    from jsonb_array_elements(coalesce(auth.jwt() -> 'amr', '[]'::jsonb)) e
   where e ->> 'method' = 'password';
  if coalesce(v_ts, 0) < extract(epoch from now())::bigint - 120 then
    raise exception 'Retapez votre mot de passe pour signer.';
  end if;
end $$;
