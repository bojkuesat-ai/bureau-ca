-- 06/12/2026 : Soutien psy, CES et Médiation désactivés (réglage du propriétaire).
-- Aucune donnée effacée. Réactivation : espace Propriétaire › Modules en option.
update proprio_config set modules = modules || '{"soutien":false,"ces":false,"mediation":false}'::jsonb, maj_le = now() where id = 1;
update ca_meta set ces_actif = false where id = 1;
