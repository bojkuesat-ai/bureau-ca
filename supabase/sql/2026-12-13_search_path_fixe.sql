-- 13/12/2026 — Point 7 de la vérification de sécurité : chemin de recherche fixe pour les
-- 28 fonctions signalées par Supabase (« function_search_path_mutable »).
-- Même chemin que le réglage par défaut actuel (public, extensions) : aucun changement de
-- comportement, mais un schéma ou un objet temporaire ne peut plus détourner ces fonctions.
-- pg_net reste dans « public » : ses fonctions sont dans le schéma « net », et la déplacer
-- obligerait à la réinstaller (coupure des envois automatiques).

alter function public.audit_categorie(text) set search_path = public, extensions, pg_temp;
alter function public.audit_cible(text, jsonb) set search_path = public, extensions, pg_temp;
alter function public.audit_nettoyer(text, jsonb) set search_path = public, extensions, pg_temp;
alter function public.audit_nuit(timestamp with time zone) set search_path = public, extensions, pg_temp;
alter function public.audit_txt(text) set search_path = public, extensions, pg_temp;
alter function public.bil_aujourdhui() set search_path = public, extensions, pg_temp;
alter function public.bil_est_coopte(public.ca_membres) set search_path = public, extensions, pg_temp;
alter function public.bil_norm_code(text) set search_path = public, extensions, pg_temp;
alter function public.bil_touch() set search_path = public, extensions, pg_temp;
alter function public.caisse_eur(numeric) set search_path = public, extensions, pg_temp;
alter function public.caisse_h(text) set search_path = public, extensions, pg_temp;
alter function public.heures_ouverture() set search_path = public, extensions, pg_temp;
alter function public.mfa_boutons() set search_path = public, extensions, pg_temp;
alter function public.mfa_guide_html(text, boolean) set search_path = public, extensions, pg_temp;
alter function public.push_txt(text, integer) set search_path = public, extensions, pg_temp;
alter function public.pvs_mdp_frais() set search_path = public, extensions, pg_temp;
alter function public.ref_mouvement(text) set search_path = public, extensions, pg_temp;
alter function public.reu_odj_ferme(date, time without time zone, timestamp with time zone) set search_path = public, extensions, pg_temp;
alter function public.reu_odj_ferme(date, time without time zone) set search_path = public, extensions, pg_temp;
alter function public.reu_odj_ferme(date) set search_path = public, extensions, pg_temp;
alter function public.reu_sujets() set search_path = public, extensions, pg_temp;
alter function public.sc_mdp_frais() set search_path = public, extensions, pg_temp;
alter function public.sc_protege_actif() set search_path = public, extensions, pg_temp;
alter function public.sync_display_name() set search_path = public, extensions, pg_temp;
alter function public.transparence_intouchable() set search_path = public, extensions, pg_temp;
alter function public.verrou_expenses() set search_path = public, extensions, pg_temp;
alter function public.verrou_incomes() set search_path = public, extensions, pg_temp;
alter function public.verrou_requests() set search_path = public, extensions, pg_temp;
