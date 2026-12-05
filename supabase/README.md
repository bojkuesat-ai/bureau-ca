# Côté serveur (Supabase)

Copie versionnée de ce qui tourne sur le projet Supabase `mlgzdfyqjhvyubrywuim`.
La source de vérité reste Supabase : après toute modification dans le dashboard,
recopier le code ici.

**Aucun secret dans ce dossier.** Les clés (service role, Amazon SES, `cron_secret`,
`CRON_SECRET`, `SALLE_CRON_SECRET`, `SAUVEGARDE_PHRASE`) sont uniquement dans
Supabase › Edge Functions › Secrets et dans la table `bil_config`.

## functions/ — « Verify JWT » à respecter au déploiement

| Fonction | Verify JWT | Rôle |
|---|---|---|
| `send-email` | **OFF** | Envoi central (Amazon SES). Anti-spam : serveur / membre (500 dest./h) / anonyme (gabarits). Reconnaît les jetons Firebase de l'app QR. |
| `billets-mail` | OFF | Mails de la Billetterie, expéditeur par commission (`bil_commissions.expediteur`). |
| `rappels` | OFF | Rappels de vote / budget / présence. |
| `relance-bilans` | ON | Relance anonyme des bilans moraux. |
| `notifier-auteur` | ON | Avertit l'auteur d'un signalement. |
| `mediation` | OFF | Mails de médiation. |
| `soutien-notif` | OFF | Alerte neutre soutien psy / CES. |
| `envois-auto` | OFF | Cron 10 min : mails programmés, tâches, récap idées. |
| `salle-cron` | OFF | Cron 5 min : salle facultaire. |
| `notifications` | OFF | Web Push. |
| `sauvegarde` | OFF | Sauvegarde chiffrée hebdomadaire. |

`send-email/ancienne-version-v21.ts.txt` = version d'avant le durcissement (retour arrière possible).

### Anti-spam (send-email)
Depuis le 10/11/2026 (v23), `ANON_HTML_TOLERE = false` : avec la seule clé publique,
seuls les gabarits serveur partent. L'app QR (dépôt `qr-verification`, v201) envoie le
jeton Firebase de ses responsables. Remettre à `true` uniquement en cas d'urgence.

## sql/
Scripts exécutés dans l'éditeur SQL, par date. Les scripts plus anciens
(`billetterie.sql`, `journal.sql`, `salle_facultaire.sql`, `double_authentification.sql`,
`soutien*.sql`…) n'ont pas encore été récupérés : les ajouter ici au fur et à mesure.

### Registre des signatures (13/11/2026)
`sql/2026-11-13_signatures_code_verification.sql`. Chaque signature par mot de passe
(procuration, PV, demande Caisse signée, doublon écarté, signature conjointe, gestion
journalière) reçoit un **code de vérification** `XXXX-XXXX-XXXX-XXXX` calculé par le
serveur (HMAC-SHA256 avec le secret de `signatures_secret`, table illisible via l'API)
et consigné dans `signatures_registre` (insertion seule, trigger anti-modification).
- Fonctions appelées par les apps : `procuration_signer`, `procuration_annuler`,
  `procuration_pdf`, `caisse_demande_signer`, `signature_verifier(app, code)`.
- `pvs_envoyer`, `pvs_signer`, `sc_creer`, `sc_signer` enregistrent aussi leur code ;
  `gj_actes` passe par le trigger `gj_actes_code_signature`.
- Les apps vérifient via l'onglet « Vérifier une signature » (CA : tout ; Caisse : ses
  signatures seulement). Les documents signés avant cette date gardent leur ancien code local.
- **Ne jamais exporter ni recopier `signatures_secret`** : sans lui, aucun code n'est
  vérifiable ; s'il fuit, tout le registre peut être falsifié. Il n'est pas dans la sauvegarde.

### Décisions du trésorier (Caisse, 13/11/2026)
`sql/2026-11-13_caisse_decisions_code_verification.sql`. Chaque changement de statut d'une
demande fait par le trésorier (validée, refusée, à corriger, remboursée, remise en attente,
virement rejeté) reçoit lui aussi un code de vérification, inscrit dans `signatures_registre`
(types `decision_*`) par le trigger `zy_caisse_decision_code` sur `requests`.
- `requests.decision_code` = dernière décision ; `requests.decision_codes` = historique.
  Ces colonnes ne sont écrites que par le trigger (valeurs du navigateur ignorées).
- Le code figure dans le panneau de la demande, l'historique et le mail envoyé au membre.

### Contrôles des signatures Caisse (13/11/2026)
`sql/2026-11-13_caisse_signatures_controles.sql`.
- `signature_verifier` signale une demande **modifiée après signature** (`modifie_apres`,
  `champs_modifies`, `actuel`) ou **supprimée** (`supprimee`). La signature reste valide.
- Décisions du trésorier : un changement de statut n'est accepté que si le mot de passe a été
  retapé dans les 5 minutes (`caisse_mdp_ouvrir` → table `caisse_mdp_frais`, contrôlé par le
  trigger `zy_caisse_decision_code`). Les tâches serveur (sans utilisateur) ne sont pas concernées.

## Vérification automatique
`.github/workflows/verification.yml` contrôle la syntaxe des pages et des fonctions Edge à
chaque push (croix rouge et mail en cas d'erreur ; le site est publié quand même).

### Décision du trésorier en une étape (Caisse, 13/11/2026)
`sql/2026-11-13_caisse_decider.sql`. `caisse_decider(id, statut_attendu, patch, évènement, mail)` :
statut + historique (`events`, nom lu sur le serveur) + code de vérification + mail au membre
(`caisse_envoyer_mail` via pg_net, adresse lue sur le serveur) dans **une seule transaction**.
Statut différent de celui attendu → `conflit`, rien n'est écrit ni envoyé. Champs modifiables
limités (status, decision_note, decided_at, paid_at, pay_mode, attachments, reexamen_*, exported_at).
Le texte du mail vient de l'app ; `{{CODE_DECISION}}` y est remplacé par le code délivré.
- `caisse_mails.net_id` : référence de l'envoi ; `caisse_mail_statut(ids)` le lit (l'app prévient
  le trésorier si le mail n'est pas parti) ; tâche `caisse-mails-statuts` (*/10) reporte ok/erreur.
- Utilisée par : décision dans le panneau, validation et paiement par lot, série de virements
  (qui ne marque plus que les demandes encore « Validée »).

### Lecture des tickets (Caisse, 13/11/2026)
`caisse/lib/ocr/` : tesseract.js 7 + modèle français, chargés seulement quand une photo est jointe.
Lecture dans le navigateur (rien n'est envoyé). La page autorise `'wasm-unsafe-eval'` (WebAssembly).

### Alerte « Nouvelle connexion » au titulaire du compte (CA + Caisse, 13/11/2026)
`sql/2026-11-13_alerte_nouvel_appareil.sql`. Dans `audit_noter` (connexion) : si l'appareil
(`be:appareil-id`) n'a jamais été vu pour ce compte, mail de Securite-BE **à la personne**
(app, appareil, heure, IP). Une alerte par appareil, toutes apps confondues (CA et Caisse ;
la Billetterie n'est pas concernée). Table `securite_appareils` ; premier appareil d'un compte
et appareils déjà présents dans le journal : sans mail ; 5 alertes max par compte et par heure.
L'alerte au propriétaire (« 🚨 Nouvel appareil — … ») existait déjà et n'a pas changé.

### Propriétaire, Admin, état des apps, modules, licences (13/11/2026)
`sql/2026-11-13_proprietaire_licences.sql` (en-tête = mode d'emploi complet).
- **Propriétaire** (`ca_membres.role = 'owner'`) : espace « 🔑 Propriétaire » du CA, ouvert par un
  **lien secret** (`#proprietaire=…`, hash dans `proprio_config.lien_hash`) + connexion + 2FA.
  Licences, état des apps, modules, fonctions (Admin, trésorier, cosignataire GJ, « hors CA »),
  réglages techniques (2FA, sauvegardes, page d'erreur, onglets, CES, zone dangereuse, export).
- **Admin délégué** (`ca_membres.admin`) : onglet Admin (comptes, coopté·es, bilans, droits, liste e-mail).
- **Trésorier** (`profiles.role`) nommé par le propriétaire ; décide aussi des budgets du CA.
- **Blocage serveur** : trigger `a0_app_garde` + politique `app_fermee` sur les tables de `app_tables`.
- **Licence** : `licence_demander` → mail au propriétaire → `proprio_licence_approuver` → lien
  `#licence=…` → `licence_activer` (le demandeur devient Admin) ; rappels `licence-rappels` (07:13 UTC).

## Double authentification obligatoire, budgets du trésorier, guide de passation (13/11/2026)

Fichier : `sql/2026-11-13_mfa_obligatoire_passation_guide.sql` (migrations `proprio_9`, `proprio_10`).

- Double authentification : **facultative** (retour en arrière le 14/11/2026, migrations `proprio_11` et `proprio_12`). Un bandeau discret la propose aux membres du CA (« Plus tard » pour le masquer). Elle reste exigée pour qui l'a activée.
- Budgets de la Caisse : approuvés ou refusés par le trésorier. L'effectif du CA exclut le propriétaire retiré et les membres « hors CA ».
- Passation : le guide complet part par mail à la nouvelle Admin / trésorière ; les notifications push du propriétaire sont supprimées.
- `send-email` v24 : après la passation, le propriétaire ne reçoit plus aucun mail du CA ni de la Caisse (sauf licence et « Nouvelle connexion »). Les réponses vont à l'Admin.

## Invitation à la double authentification (14/11/2026)

- Mail unique « Sécurité-BE » le samedi 14/11/2026 à 10:00 (tâche `mfa_invitation_1411`, fonction `mfa_invitation_envoyer()`), seulement aux membres actifs du CA (pas les coopté·es) sans double authentification. La table `mfa_invitations` empêche tout second envoi ; la tâche se supprime après l'envoi.
- Espace CA et Caisse : bandeau pour les membres du CA tant qu'elle n'est pas activée, et popup une seule fois (par compte et par appareil). Personne hors du CA ne voit rien.

### Courriers signés (CA, 14/11/2026)
`sql/2026-11-14_courriers_signes.sql`. Onglet « ✒ Courriers signés » (activé par défaut, coupable
dans Admin) : tout membre du CA (pas les coopté·es ni le propriétaire retiré, `courrier_peut()`)
tape un courrier ou joint un fichier (PDF, Word, PowerPoint, OpenDocument, 15 Mo max), le signe
avec son mot de passe (+ code si double authentification), et il part par mail à tout le CA.
- `courrier_signer` : qualité lue sur le serveur (fonction CA, + « Trésorerie de la Caisse » si
  `ca_est_tresorier()`), code au registre (type `courrier`). Table `ca_courriers` en lecture seule.
- Texte → PDF du courrier ; PDF joint → PDF + page de signature ; Word/PPT → fichier tel quel +
  page de signature PDF (empreinte SHA-256). `courrier_finaliser` enregistre le PDF puis l'envoi.

## Double authentification OBLIGATOIRE le 19/11/2026 (décidé le 15/11/2026)
`sql/2026-11-15_mfa_obligatoire_19_11.sql` (migration `mfa_obligatoire_19_11`).
- Concernés : membres actifs du CA (membre, owner, proprietaire), **pas les coopté·es** (`mfa_concerne`).
- Date limite : mercredi 18/11/2026 23:59 ; blocage dès `proprio_config.mfa_obligatoire_le` (jeudi 19/11 00:00 Bruxelles).
- Serveur : `mfa_ok()` = `mfa_ok_base()` (ancien) **et** `not mfa_exige_moi()` → les 81 politiques restrictives
  `mfa_aal2` refusent tout sans code validé, même une session restée ouverte. `ca_membres` / `profiles` :
  seule sa propre ligne reste lisible (écran d'activation). `app_refus_motif` bloque aussi les écritures des
  fonctions serveur ; `ca_pv_signatures` et `ca_courriers` ont reçu la politique `mfa_aal2`.
- Pages (CA + Caisse, même module) : bandeau avec compte à rebours, puis écran d'activation guidé
  (QR, clé à copier, astuce 2e appareil, aide). Vérifié au chargement, au retour sur l'onglet, à l'heure pile.
- Mails « Sécurité-BE » : annonce **lundi 16/11 10:00** (`mfa_annonce_1611`, une fois, table `mfa_annonces`),
  point **mercredi 18/11 18:00** à l'Admin et au propriétaire (`mfa_point_1811`), confirmation / alerte à chaque
  activation ou retrait (`mfa-suivi`, toutes les 5 min, table `mfa_suivi_etat`). Pas de rappel aux membres.
- Admin › Double authentification (et espace Propriétaire) : liste, « Relancer » (`mfa_relancer`, 6 h mini),
  « Remettre à zéro » (`mfa_reinitialiser` : supprime les facteurs, déconnecte, Journal, mail).
- Bilan au propriétaire seul le **jeudi 19/11 à 09:00** (`mfa_rapport_1911`, `mfa_rapport_proprio`).
- Pour décaler la date : `update proprio_config set mfa_obligatoire_le = '…' where id = 1;`

## Fin de mandat programmée — 01/07/2027 (décidé le 15/11/2026)
`sql/2026-11-15_fin_de_mandat.sql` (migration `fin_de_mandat`) + fonction Edge `fin-mandat` (Verify JWT **désactivé**).
- **01/06/2027 10:00** : prévenance à tous les comptes sauf le propriétaire (`fin_mandat_prevenir`).
- **24/06/2027 10:00** : deux zips (parties de 40 Mo max) dans le stockage privé `fin-mandat` :
  « archives du CA » (tableaux CSV + fichiers `ca-documents`, résultats de votes sans bulletins) et
  « comptabilité de la Caisse » (tableaux CSV + `justificatifs`). Liens de 30 jours à la présidente, la
  secrétaire et le trésorier en fonction ce jour-là (`fin_mandat_destinataires`, adresses figées).
  Les échanges confidentiels (soutien, CES, médiation, messages privés, bilans) ne sont pas remis.
- **01/07/2027 00:00** : sauvegarde finale chiffrée (SAUVEGARDE_PHRASE) dans `fin-mandat/sauvegarde-finale/`,
  puis `fin_mandat_vider()` (service uniquement : vérifie archives + sauvegarde, vide tout le schéma public
  sauf `fin_mandat_garder`, supprime tous les comptes sauf le propriétaire, nouveau secret de signature),
  puis tous les fichiers (sauf `fin-mandat`), mail d'adieu, rapport au propriétaire (expéditeur Licence-BE).
- **J + 60 jours** (05/12/2026, `sql/2026-12-05_fin_mandat_purge_60j.sql`) : purge de tout le stockage `fin-mandat`
  (copies des archives, dossier de la secrétaire, sauvegarde finale), `fin_mandat.purge_fait`, mail au propriétaire.
  « Renvoyer » est alors refusé. Délai dans `fin_mandat_tick` (interval '60 days') et dans la fonction (PURGE_JOURS).
- Tâche `fin-mandat` toutes les 10 min (`fin_mandat_tick`) : n'appelle la fonction Edge que si une étape est due.
- Espace Propriétaire › Fin de mandat : dates, annuler / reprogrammer (`fin_mandat_regler`), copies gardées
  (Télécharger), « Renvoyer » (nouveaux liens 30 jours), « Aperçu » (zips pour le propriétaire seul).
- **Toute nouvelle table de réglages à garder doit être ajoutée à `fin_mandat_garder`**, sinon elle sera vidée.

## Billetterie : liens de scan (15/11/2026)

Remplace le « code de scan des bénévoles » (colonne `bil_evenements.scan_code` et fonctions `bil_scan_code_*` supprimées).
SQL : `supabase/sql/2026-11-15_billetterie_liens_scan.sql`.

- Table `bil_scan_liens` (aucune politique : accès par fonctions seulement ; seul le hash SHA-256 du jeton est gardé). Vidée à la fin du mandat.
- Un lien par personne (prénom), valable **24 h**, couvre les événements actifs **du jour de sa création** :
  ceux des commissions du créateur (`bil_peut_evenement_uid`), ou **tous** (option réservée à l'Admin / au propriétaire, `bil_est_owner`).
- Le lien `billets/?scan#JETON` permet **uniquement** de scanner et de chercher un nom (`bil_scan`, `bil_scan_liste`, `bil_scan_compteur`, `bil_scan_acces`).
- Création / liste / révocation : `bil_scan_lien_creer`, `bil_scan_liens_liste`, `bil_scan_lien_revoquer` (connexion + double authentification).
- Scans tracés dans `bil_scans` (`par` = « Prénom (lien) », `lien_id`), compteur `nb_scans` sur le lien.
- Page : bouton « 📲 Liens de scan » dans l'en-tête et dans Réglages de l'événement ; le lien n'est affiché qu'une fois (QR, copier, partager).

## Journal et Transparence sans le propriétaire (15/11/2026)

SQL : `supabase/sql/2026-11-15_journal_sans_proprietaire.sql`. Les connexions et actions du compte propriétaire (`owner` **et** `proprietaire` après la passation) ne sont plus enregistrées (`audit_ecrire`, `audit_trigger`, `audit_est_owner`), ni lisibles par l'Admin (politique `ca_audit_lecture` + `audit_proprio_id()`), ni comptées dans `audit_tableau`. Transparence n'affiche plus de liste de connexions (`transparence_etat`). Le mail « 🔐 Nouvelle connexion » au propriétaire est inchangé.

## Billetterie : annulation, remboursements, transfert, rapprochement, messages (15/11/2026)

SQL : `supabase/sql/2026-11-15_billetterie_annulation_transfert.sql` · fonction Edge `billets-mail` (v10).

- **Un seul billet par adresse** et par événement : index unique `bil_insc_un_billet_par_mail` + contrôle dans `bil_insc_controle`. Page publique : « Renvoyer mon billet » (action `renvoyer`, limitée à 3/h par adresse).
- **Message aux inscrits** (Suivi › « ✉ Écrire aux inscrits ») : action `message` par lots, trace dans `bil_messages`.
- **Annulation** (Réglages › « Annuler l'événement », motif + ANNULER) : `bil_srv_annuler` → événement et inscriptions `annule` ; action `annuler` par lots : mail à chacun + `bil_srv_rembt_creer`.
  - Payeur avec IBAN connu → demande **directe** dans la Caisse (`requests`, kind `direct`, catégorie « Billetterie », demandeur = qui a annulé).
  - Sinon lien `billets/?r=JETON` (page publique) → IBAN + titulaire → `bil_srv_rembt_iban` → demande créée.
  - Suivi dans l'onglet Inscriptions de l'événement annulé (`bil_rembt_etats` : « remboursé » quand la demande est payée).
  - `depot_autorise` : le serveur (sans utilisateur) n'est pas soumis aux horaires de dépôt.
- **Rapprochement des virements** : action `rapprocher` (responsable : ses événements ; trésorier : tous). Import CSV dans la Billetterie (onglet Inscriptions) **et** dans la Caisse (Extraits › « Paiements de billets reçus »). Communication structurée + montant → validation + billet ; IBAN du payeur gardé pour un remboursement.
- **Preuve de paiement facultative** : sans preuve, l'inscription attend le virement (« Attend le virement »).
- **Transfert** : billet public › « Céder ma place » jusqu'au début de l'événement (`bil_srv_transferer`) : nouveau code, nouveau lien, mail aux deux personnes.
