-- 30/11/2026 : TB — plus de paiement direct (remboursement seulement).
-- Textes des mails tb_reserver et tb_rappels : « demandes de remboursement ou de paiement direct » → « demandes de remboursement ».
do $$ declare f text; begin
foreach f in array array['tb_rappels','tb_reserver'] loop
  execute replace(pg_get_functiondef(('public.'||f)::regproc), 'demandes de remboursement ou de paiement direct', 'demandes de remboursement');
end loop; end $$;
