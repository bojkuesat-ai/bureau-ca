-- 22/11/2026 — Dispense de la double authentification obligatoire, sur décision du propriétaire
-- (même mécanisme que la dispense déjà en place : table mfa_dispenses, lue par mfa_concerne()).
-- 05/12/2026 : noms des membres retirés de ce fichier public (dépôt GitHub) ; le motif en base contient le nom.
insert into public.mfa_dispenses (membre_id, motif) values
 ('49214b18-6ca0-4a5f-9846-4a5a65a952ce','[membre 1] : connexion par mot de passe seul, sur décision du propriétaire'),
 ('ee823462-6df2-4584-bdfa-a4c0166a6735','[membre 2] : connexion par mot de passe seul, sur décision du propriétaire'),
 ('ef93b7ac-539a-4a77-8ce6-a8eb36ccf064','[membre 3] : connexion par mot de passe seul, sur décision du propriétaire')
on conflict do nothing;
