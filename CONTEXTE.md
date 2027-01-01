# CONTEXTE — à lire en premier (nouvelle conversation)

Dernière mise à jour : 06/12/2026. **Commencer par la section 12** (état au 29/11 et points ouverts).
Il ne contient **aucun secret** (pas de lien secret, pas de clé, pas de mot de passe).

## 1. Règles de travail (préférences du propriétaire, Esat)

- Réponses **très brèves**, en français.
- Quand il écrit « ne code pas encore » / « réponds en bref » : expliquer, puis **attendre son « go »**.
- Tout concerne **uniquement le CA**. La Caisse est réservée aux membres du CA. Rien pour l'extérieur.
- Tester les changements serveur dans une **transaction annulée** (bloc `do $$ … raise exception 'TEST …' $$`).
  Supabase peut demander une confirmation à l'utilisateur : s'il ne répond pas, le dire et attendre.
- Après une modification : contrôle de syntaxe, commit, push, puis vérifier que la publication a réussi (`gh run list`).
- Supabase demande une **confirmation** pour les scripts contenant `drop` : prévenir Esat avant, il clique « Autoriser » (sinon la demande est annulée).
- Fonction Edge : la déployer avec le **contenu complet** du fichier, puis relire la version en ligne et la comparer au dépôt.
- Ne pas inventer de chiffres d'exemple : donner les vrais chiffres (requête SQL) ou dire clairement « exemple ».
- Libellés : utiliser **exactement** les mots demandés par Esat, sans ajouter de détail entre parenthèses.
- Ne jamais écrire le lien secret du propriétaire dans le dépôt (seul son hash est en base).
- **Dépôt public** : ne jamais y écrire le nom d'un autre membre ni ses données personnelles (sécurité, dispenses, demandes, dépenses). Écrire la fonction (« la présidente », « un membre ») ou renvoyer à la table. Ne pas réécrire l'historique Git (05/12/2026).
- Pour pousser sur GitHub depuis une nouvelle session : ajouter le dépôt `bojkuesat-ai/bureau-ca` (accès « push »).
- Workflow habituel : Esat demande → réponse **brève** avec le plan (et les questions) → il dit « go » / « gooo » → on fait, on vérifie, on résume en quelques lignes.
- **Ne jamais signer à la place de quelqu'un** (actes, PV, courriers…), même à sa demande : proposer qu'il signe lui-même dans l'app.
- Mail ponctuel demandé par Esat : le montrer d'abord, puis l'envoyer avec `select public.fm_mail(dest, sujet, html, expéditeur)` (ex. expéditeur « Mise à jour-app-BE ») ; vérifier `net._http_response` (200).
- Les fichiers du stockage Supabase (extraits CSV, PDF…) **ne sont pas lisibles** depuis la session (réseau bloqué) : demander à Esat de les joindre dans la conversation.

## 2. Où est quoi

| Élément | Emplacement |
|---|---|
| Espace CA | `index.html` (racine) |
| Caisse | `caisse/index.html` |
| Billetterie | `billets/` |
| Service worker (réseau d'abord) | `sw.js` |
| SQL (documentation des migrations, déjà appliquées) | `supabase/sql/*.sql` |
| Fonctions serveur (Edge, Deno) | `supabase/functions/<nom>/index.ts` |
| Notes détaillées par fonctionnalité | `supabase/README.md` |
| Contrôle de syntaxe | `node .github/verifier-syntaxe.mjs` (nécessite `esbuild` : `npm install --no-save esbuild@0.24.2`) |

- **Supabase** : projet `mlgzdfyqjhvyubrywuim` (base, Auth, fonctions Edge, `pg_cron`, `pg_net`).
- **Publication** : GitHub Pages (`https://bojkuesat-ai.github.io/bureau-ca/`). Cache d'environ 10 minutes ; en cas de doute, ajouter `?v=…`.
- Version affichée dans l'app CA : constante `CA_VERSION` dans `index.html` (actuellement « 2026-11-25 · Transparence, CES, Messages : réglages du propriétaire » ; la Caisse n'a pas de constante de version).

## 3. Rôles et droits

- `ca_membres.role` : `coopte`, `membre`, `owner` (le propriétaire tant qu'il est au CA), `proprietaire` (après la passation).
- `ca_membres.admin` (booléen) : Admin délégué. `hors_ca` : ne compte pas dans l'effectif du CA.
- `profiles.role = 'tresorier'` (avec `approved`) : trésorier de la Caisse.
- Aujourd'hui : Esat = owner, fonction « Trésorier », trésorier de la Caisse. La présidente = « Président » (fonction CA).
- Fonctions SQL :
  - `ca_is_owner()`, `proprio_est()` (owner ou proprietaire), `proprio_exiger()` ;
  - `ca_est_admin()` : owner, ou Admin actif ; `ca_est_tresorier()`, `is_tresorier()` : trésorier ;
  - `mfa_ok()` = `mfa_ok_base()` (code donné si facteur) **et** `not mfa_exige_moi()` (obligation du 19/11) ;
  - `a_mfa(uuid)`, `mfa_concerne(uuid)` (membre du CA, pas coopté).
- Côté page CA : `estProprioCA()`, `estAdminCA()`, `estTresoCA()`, `proprioOuvert()`, `estCoopte()`.
- Contourner les gardes dans une fonction du propriétaire : `set_config('app.proprio_bypass','1',true)`.

## 4. Propriété, licences, Transparence (en place)

- **Espace Propriétaire** derrière un lien secret (`lireLienSpecial()`), contient aussi : suivi double authentification, **Fin de mandat**.
- **Licence** : l'Admin la demande, le propriétaire l'approuve. À l'échéance, lecture seule. Mails : `licence_mail` (expéditeur « Licence-BE »).
- **Modules en option** et état des apps : `app_etat`, `app_lecture_ok`, `app_garde`, `app_refus_motif`.
- **Transparence** : page visible par tous, historique non modifiable.

## 5. Passation (à faire prochainement)

- `proprio_passation(p_personne, p_cosign)`. Personne prévue : **la présidente** ; cosignataire : **le vice-président**.
- **Attention** : la présidente **reste présidente dans le CA** ; elle devient seulement Admin et **trésorière par intérim dans la Caisse**. La passation ne touche pas à sa fonction CA (vérifié).
- Effets : Admin + `profiles.role='tresorier'` + adresse du trésorier ; le propriétaire passe `proprietaire` + `hors_ca` ; mails de gestion coupés ; push supprimés ; guide `passation_guide_html` envoyé.
- Après : le propriétaire ne garde que l'espace Propriétaire et ne reçoit plus de mails du CA/Caisse (filtre `send-email`) **sauf** expéditeur « Licence-BE » et objet « 🔐 Nouvelle connexion ». → Tout mail destiné au propriétaire doit partir en « Licence-BE ».
- La phrase secrète des sauvegardes est remise **en main propre** par Esat.

## 6. Mails

- Fonction Edge `send-email` (v24), **vérification JWT désactivée** (contrôle propre : `x-cron-secret` = `bil_config.cron_secret`, membre, ou anonyme limité).
- Envoi depuis SQL : `net.http_post` vers `/functions/v1/send-email` avec `x-cron-secret`. Aides : `licence_mail`, `mfa_mail` (Sécurité-BE), `fm_mail(to, sujet, html, expéditeur)`.
- Expéditeurs : « Sécurité-BE », « Licence-BE », « Bureau étudiant », « Documents-BE ». Adresse : `noreply@bureauetuidant.xyz`.

## 7. Double authentification — OBLIGATOIRE le 19/11/2026

- Pour **tous les membres du CA** (pas les cooptés), Espace CA **et** Caisse. Au 15/11 : 2/19 l'ont activée (Esat et un autre membre).
- À faire au plus tard **mercredi 18/11/2026 23 h 59** ; blocage **jeudi 19/11 00 h** (`proprio_config.mfa_obligatoire_le`).
- Serveur : les 81 politiques restrictives `mfa_aal2` refusent tout sans code (même une session ouverte) ; `ca_membres`/`profiles` : seule sa ligne reste lisible ; `app_refus_motif` bloque les écritures des fonctions.
- Pages (même module dans les 2 apps) : bandeau avec compte à rebours, puis écran d'activation guidé (QR, clé à copier, astuce 2e appareil, aide). L'ancienne invitation facultative est coupée.
- Tâches planifiées :
  - `mfa_annonce_1611` : **lundi 16/11 10 h**, une seule annonce (pas de rappel) ;
  - `mfa_point_1811` : mercredi 18/11 18 h, retardataires → Admin + propriétaire ;
  - `mfa_rapport_1911` : **jeudi 19/11 9 h**, bilan au propriétaire seul (Licence-BE) ;
  - `mfa-suivi` (5 min) : mail de confirmation / alerte **uniquement à la personne concernée**.
- Admin › Double authentification (et espace Propriétaire) : liste, « Relancer », « Remettre à zéro » (téléphone perdu ; déconnecte, Journal, mail).

## 8. Caisse : points notables

- **Classement des dépenses payées** (15/11) — mêmes 4 cases dans **Compta**, **Aperçu** et **À traiter** (aucun nom affiché) :
  - **Événements et activités** : remboursements aux membres + paiements directs catégorie « Événement / activité » ;
  - **Codes et syllabus** : catégorie « Codes & syllabus » ou fournisseur Kluwer / die Keure / Larcier / PUB (`RE_CODES_SYLLABUS`) ;
  - **Fonctionnement** : catégorie « Fonctionnement » (salle, entretien, administratif) ;
  - **Événements annulés** : remboursements de billets (catégorie « Billetterie »).
  - Fonctions : `ligneCompta()`, `afficherLignesCompta()`, `LIGNES_COMPTA` (caisse/index.html).
- 31/12/2026 : 5e case / ligne de Comptabilité **« Remboursement étudiant »** (`CAT_REMB_ETU`) = demandes payées **et** dépenses de cette catégorie (pulls, match, acompte d'activité). Classement fait dans la base par la catégorie ; montants et mouvements inchangés.
- 31/12/2026 : 6e case / ligne **« Aide sociale (CES) »** (`CAT_CES`) pour les dossiers CES, même quand un membre a avancé l'argent (ce n'est pas un remboursement étudiant). Aucun nom dans les lignes de la Comptabilité.
- 31/12/2026 : **aucun nom de personne dans les rapports ni la clôture** (journal, comptes annuels, bilan, PowerPoint AG, détail des comptes, rapport par budget) : commission + référence (DEM-… ou mouvement) à la place, objets nettoyés par `sansNoms()` / `objetRecette()`. Les noms restent dans Dépenses, Recettes, À traiter et dans le **dossier de contrôle** (PDF / ZIP).
- 31/12/2026 : 7e case / ligne **« Vie du CA (anniversaires) »** (`CAT_VIE`), hors fonctionnement et hors commissions ; boissons de la journée d'accueil payées par carte → Festif (JANE) dans le PowerPoint.
- 01/01/2027 : les rapports de clôture (journal, détail des comptes, comptes annuels, bilan) ne citent plus l'ancien CA : « Autres remboursements reçus », « Autres dépenses remboursées », « remboursements à recevoir » (`catRapport`, `sansAncienCA`). Données inchangées ; détail conservé dans la Caisse et le dossier de contrôle.
- 31/12/2026 : **PowerPoint de l'AG** : remboursements étudiants hors commissions ; argent revenu (« Remboursement reçu », note de crédit) déduit de la dépense d'origine ; Présidence : dépense rattachée à un budget → commission de ce budget, JANE → Festif ; **tous les TB** (cooptés compris, et ceux payés par carte) → Festif, sauf TB Criminologie → Criminologie ; événements payés par un membre sans fonction → Festif ; avances de la CES pour un budget d'une autre commission (Halloween) → Festif ; factures attendues (estimations) affichées « à venir » sur la commission du responsable, hors total payé, carburant (catégorie Fonctionnement) → « frais de fonctionnement » (`agRubrique`, `agDetail`, `agRetour`). Comptes annuels inchangés (pas de compensation).
- **Catégorie obligatoire** pour tout paiement direct (formulaire `#fd_cat`, facture à échéance payée, dépense attribuée) + fenêtre de confirmation (`demanderCategorie`).
- Au 15/11 : Événements et activités 4 681,95 € · Codes et syllabus 9 321,83 € · Fonctionnement 1 119,93 € · Événements annulés 0 €.
- 07/12/2026 : **Factures à échéance hors commission** — à « Cette facture concerne-t-elle la commission codes & syllabus ? », « Non » n'annule plus : choix du membre concerné (par défaut « Moi (trésorier) », sans e-mail). Avant, « Non » annulait toujours (`feResoudreMembres`).
- Factures PUB (impressions syllabus, ≈ 7 400 €) et Larcier (estimation 3 000 €) **en attente** dans « Factures à échéance » → iront dans Codes et syllabus une fois payées.
- Extraits › « Paiements de billets reçus » : import CSV → rapprochement Billetterie.
- **Factures émises (21/11)** — onglet **« Factures émises »** (rubrique Demandes, à côté de « Factures à échéance » ; même vue que Documents en mode `factem`, l'onglet Documents ne garde que les bons de commande ; pastille = factures en retard) :
  - « Ajouter plusieurs factures à la fois » : plusieurs PDF d'un coup, lecture auto (n°, client, TVA client, date, échéance, montant, communication structurée) → tableau à vérifier → enregistrement (`docLireVente`, `docLotRender`).
  - « Paiements » : compare les virements reçus des extraits CSV ING déposés (ou d'un fichier) aux factures ouvertes : communication structurée (+++ ou ***), puis n° de facture, puis nom + montant, puis montant seul (« à vérifier »). Listes : payées, payées en partie, à vérifier, échéance dépassée, pas encore échues (`docRapprocher`, `docPayRender`).
  - Liste en deux groupes : « Pas encore encaissées » (retards d'abord) et « Déjà encaissées » (encaissées + payées trouvées dans la Caisse ou les extraits, tag « Payée · à confirmer », bouton « Relier à la recette » / « Encaisser »). Les extraits CSV déposés sont lus automatiquement à l'ouverture de l'onglet.
  - Encaissement en plusieurs fois : colonnes `caisse_documents.communication`, `montant_recu`, `paiements` (SQL 2026-11-21). La recette porte « [mouvement N] » ; une recette déjà encodée pour ce virement est reliée, pas doublée.

- Décision en une étape côté serveur (`deciderServeur`), code de vérification sur les décisions du trésorier.
- Traitement à la chaîne, OCR des tickets, onglets regroupés par rubriques (`RUBRIQUES`).
- **Budgets** : approuvés ou refusés par le **trésorier**. Quorum article 16.2 : `ca_budget_regle162_ok`.

## 9. Espace CA : ajouts du 14-15/11

- **Onglets désactivables** dans Admin (`ONGLETS_OPTIONNELS`, `ca_meta.onglets_off`) : Organigramme et Contacts **désactivés**.
- Le regroupement des onglets CA en rubriques a été **écarté** par Esat.
- **✒ Courriers signés** (activé par défaut, coupable dans Admin) : tout membre du CA (pas les cooptés) tape un courrier ou joint un PDF/Word/PPT, le signe (mot de passe + code), envoi à tout le CA. Qualité lue sur le serveur (fonction CA + « Trésorerie de la Caisse » si trésorier). Table `ca_courriers`, `courrier_signer`, `courrier_finaliser`, code au registre (type `courrier`).

## 9 bis. Simulation budget (16/11)

- Onglet **€ Simulation budget** de l'Espace CA, **désactivé par défaut** : Admin › Simulation budget (`ca_meta.simu_budget_actif`, fonction `simu_budget_activer`).
- Calcul serveur `simu_budget_calcul(p_montant)` : trésorerie libre = solde de la caisse (ASBL, hors Novelles) − factures à échéance non payées − estimations − reste des budgets approuvés ouverts − remboursements en cours hors budget. Budgets **clôturés ou gelés** (réserve suspensive non levée) : seules les demandes déjà en cours comptent.
- Faisable si montant ≤ **20 %** de la trésorerie libre. **Dérogation (17/11)** : Admin › « Autoriser quand même… » (`ca_meta.simu_derog`) → limite = plafond saisi (`simu_plafond`) sinon 20 % de (solde − budgets en cours, hors factures). Calcul commun : `simu_budget_chiffres()`. Le maximum n'est affiché que si ce n'est pas faisable.
- **ODJ** : simulation activée → chaque demande de budget est vérifiée (`reu_budget_controle` dans `ca_reunions_garde`) ; faisable = point ajouté + « Simulation du … : faisable » dans la note ; pas faisable = refusé avec le maximum. Faisable ou non : PDF à tous les membres du CA (Budget-BE) ; pas faisable = le maximum est indiqué. Envoi après confirmation.

## 9 ter. Réunions : sujets, ODJ et signature du PV (17/11)

- **Ajouter un point** : choisir un sujet (`REU_SUJETS` / `reu_sujets()`), note facultative. Demande de budget : objet + montant obligatoires. Autre : titre obligatoire. Clôture **la veille à 23 h 59** (heure de Bruxelles), sauf secrétariat. Règles vérifiées par `ca_reunions_garde`. Cooptés : aucun accès (règle `pas_les_cooptes`).
- Réunion : **date + heure** obligatoires (`ca_reunions.heure`). Lien `?go=reunion&r=<id>` dans la convocation et les rappels (expéditeur **Réu-BE**). Aucun rappel automatique : bouton manuel du secrétariat.
- **ODJ 1 h avant** : cron `reunion-odj` (toutes les 5 min) → `reu_odj_envoyer()`, une fois par réunion (`odj_envoye_at`), aux membres du CA actifs (pas cooptés, pas hors CA, pas désabonnés), expéditeur **ODJ Réu-BE**.
- **PV** : plus de bouton « approuvé ». La secrétaire clique « ✍ Signer le PV et l'envoyer à la présidente / au vice-président » (mot de passe puis MFA, `pvs_envoyer` avec le PV généré). Affichage des signatures via `reu_pv_etats()`. Pendant la signature et après : réunion **verrouillée** (`reu_pv_verrouille`). « Retirer de la signature » = `pvs_retirer` (passe en refusé, motif « Retiré… »). PV signé → Documents « PV & CR ».
- Tous les mails de signature de PV : expéditeur **Signature PV du BE** (`EXP_PVSIGN`).

## 10. Fin de mandat programmée — 01/07/2027

- **01/06/2027 10 h** : prévenance de tous les membres.
- **24/06/2027 10 h** : zips « Archives du CA » et « Comptabilité de la Caisse » → présidente, secrétaire, trésorier (liens 30 jours). Copies dans l'espace Propriétaire (Télécharger, **Renvoyer**, **Aperçu**).
- **01/07/2027 00 h** : sauvegarde finale chiffrée, puis **tout est vidé** (comptes sauf le propriétaire, données CA + Caisse + Billetterie, fichiers, registre des signatures, Transparence, journaux). Mail d'adieu, rapport au propriétaire.
- Rien n'est supprimé sans archives envoyées **et** sauvegarde faite. Tâche `fin-mandat` (10 min), fonction Edge `fin-mandat`, SQL `fin_mandat_*`.
- **Purge à J + 60 jours** (05/12/2026, `sql/2026-12-05_fin_mandat_purge_60j.sql`, `fin-mandat` v4) : copies des archives et sauvegarde finale supprimées du stockage `fin-mandat` ; le propriétaire ne garde plus les données du BE. Colonne `fin_mandat.purge_fait`.
- **Confirmation de la présidence** (05/12/2026, `sql/2026-12-05_fin_mandat_confirmation_presidence.sql`, `fin-mandat` **v5**, page `confirmer-archives.html`) : rien n'est effacé (ni sauvegarde finale ni vidage) tant que la présidente (à défaut la secrétaire) n'a pas confirmé la réception des archives via le bouton de son mail (jeton à usage unique, `#j=…`, seul le hash en base : `fin_mandat.reception_jeton_hash`). Colonnes `reception_confirmee`, `reception_par`, `relance_reception`. Rappel 3 jours après l'envoi puis tous les 7 jours (liens neufs). `fin_mandat_vider` refuse sans confirmation ; `fin_mandat_regler` remet la confirmation à zéro si les archives sont reprogrammées ; `fin_mandat_etat` ne renvoie jamais le hash. Mails : obligation légale de conservation **7 ans** (10 ans fiscal / TVA). Espace Propriétaire : étape « 2 bis ».
- **Toute nouvelle table de réglages à garder doit être ajoutée à `fin_mandat_garder`**, sinon elle sera vidée.
- À faire par Esat : cliquer « Aperçu » pour vérifier le contenu des zips (pas encore testé en réel).

## 10 bis. Billetterie : liens de scan (15/11)

- Le code bénévole est supprimé. À la place : **📲 Liens de scan** (un par personne, 24 h, événements du jour ; « tous » réservé à l'Admin/propriétaire). Le lien ne permet que scanner + chercher un nom. Table `bil_scan_liens`, fonctions `bil_scan_lien_*`.

## 10 ter. Billetterie (15/11, suite)

- Un seul billet par adresse ; « Écrire aux inscrits » ; « Annuler l'événement » (mails + demandes de remboursement dans la Caisse, IBAN repris du virement ou demandé par lien `?r=`) ; rapprochement des virements par import CSV (Billetterie et Caisse › Extraits) ; preuve de paiement facultative ; « Céder ma place » jusqu'au début. Détails : `supabase/README.md`.
- Supabase demande une confirmation pour les scripts avec `drop` : Esat doit rester devant l'écran et cliquer « Autoriser ».

## 10 quater. Journal et Transparence (15/11)

- Les connexions et actions du propriétaire (`owner` et `proprietaire`) ne sont **jamais** enregistrées ni visibles par l'Admin ; Transparence n'affiche plus de liste de connexions.
- Corrigé le 05/12/2026 : la page RGPD du CA dit « le propriétaire et l'Admin » ; elle mentionne aussi l'adresse IP enregistrée dans `mail_envois` (purge 90 jours, tâche `mail-purge`).

## 11. Idées restantes (pas demandées pour l'instant)

- Bloquer les mots de passe ayant fuité (réglage Auth de Supabase).
- Caisse : relances automatiques des preuves ; alerte en cas de changement d'IBAN ; récapitulatif mensuel ; petite caisse en espèces ; clôture d'exercice.
- Espace CA : registre des décisions, sondage de disponibilités, assiduité, rapport d'activité, élections du prochain CA, inventaire, partenaires, recherche globale, guide des fonctions.
- Billetterie : plusieurs tarifs, liste d'invités, codes promo (pas demandés).

## Budgets : annonce par le serveur (21/11/2026)
- Le mail « Nouveau budget/projet soumis au vote » part de la fonction `rappels` (serveur), plus du navigateur : tous les membres du CA (hors cooptés), expéditeur **« Budget à voter-BE »** (aussi pour les rappels de budget).
- L'app appelle `rappels` avec `{type:"budget", id, annonce:true}` juste après la création ; le cron `rappels-ca` (15 min) rattrape tout budget « vote » dont `ca_budgets.annonce_le` est vide. Un seul envoi (réservation sur `annonce_le`).

## Dossier de contrôle complet (21/11/2026)
- PDF + ZIP : remboursements, paiements directs, dépenses **et recettes** (REC-xxx, avec la facture émise liée), chacune avec toutes ses pièces (factures, preuves de paiement…). Totaux séparés sorties / entrées.
- ZIP en plus : `Factures-emises/`, `Bons-de-commande/`, `Factures-a-echeance/` (+ `factures-a-echeance.csv`), `Extraits-de-compte/` (extraits déposés couvrant la période), `recapitulatif.csv`, `documents.csv`, `dossier-de-controle.pdf`.
- Extraits : chaque CSV déposé a des boutons **Excel** et **PDF** (fabriqués dans le navigateur depuis le CSV ING : `exOperations`, `exVersXlsx`, `exVersPdf`). Dans le ZIP, `Extraits-de-compte/` contient le CSV + son .xlsx + son .pdf.
- ZIP : `Extraits-de-compte/operations/` = **une fiche PDF par opération bancaire** de la période, rapprochée d'une écriture de la Caisse (n° de mouvement puis même montant à 7 j près, `dosRapprocherOps`), suivie de ses justificatifs ; sans correspondance : nom de fichier `_SANS-ECRITURE` et mention rouge. Tableau `operations.csv`.
- ZIP : `Extraits-de-compte/operations/` = **une fiche PDF par opération bancaire** de la période (date, n°, montant, contrepartie, compte, communication, libellé) — `dosFicheOperation` ; tableau `operations.csv`. Pas de rapprochement avec la Caisse dans ces fiches (choix du 21/11).
- ZIP : en plus, `Extraits-de-compte/operations-avec-justificatifs/` = la même fiche rapprochée d'une écriture de la Caisse (n° de mouvement, sinon même montant à 7 j près — `dosRapprocherOps`) et suivie de ses justificatifs ; `_SANS-ECRITURE` si rien trouvé ; tableau `operations-avec-justificatifs.csv`.

## Envois groupés par le serveur : fonction `diffuser` (21/11/2026)
- `envoyerNotifCA`, `envoyerNotifCAListe`, `envoyerAvecPiece`, l'annonce urgente et `notifEvenementCA` appellent la fonction `diffuser` (mode `ca` : destinataires calculés côté serveur ; mode `liste` : 300 adresses max). La boucle d'envoi tourne sur le serveur (EdgeRuntime.waitUntil) : fermer la page n'arrête plus rien. Choix de notifications appliqués côté serveur (`notif_preparer_srv`).
- Chaque mail passe par `send-email` avec le jeton de la personne (mêmes limites, même journal). Si `diffuser` ne répond pas, repli sur l'ancien envoi navigateur (`…Local`).
- Diffusion manuelle (onglet Mailing) : aussi par `diffuser` (lots de 300, option `desabo` : la marque {{DESABO}} reçoit le lien de désabonnement de chacun côté serveur).

## Sécurité et alertes (21/11/2026)
- `audit_alerte` : le propriétaire ne reçoit plus « Nouvel appareil » ni « Activité nocturne » (choix du propriétaire). Les autres alertes restent.
- Tâches `rappels-ca` et `envois-auto` : secret lu dans `bil_config.cron_secret` ; les fonctions `rappels` et `envois-auto` n'acceptent plus que lui (la variable `CRON_SECRET`, exposée, est ignorée).
- Rapprochement réel (01/07–19/11) : toutes les opérations bancaires ont leur écriture ; les deux virements de l'ancien CA (31/08 : 208,59 € ; 17/09 : 187,50 €) correspondent à la somme de plusieurs recettes « Remboursement du CA sortant ».
- `taches_surveiller` : les délais d'attente de la base (« Timeout of 5000 ms ») ne comptent plus ; alerte à partir de 5 vraies erreurs / heure.
- Rapprochement banque ↔ Caisse (et fiches du ZIP) : second passage `groupePourOperation` / `sousSomme` — un virement = plusieurs écritures (même sens, ±7 j, total exact).

## Mode clair / sombre (21/11/2026)
- Espace CA et Caisse : bouton `[data-theme-toggle]` (barre de l'utilisateur dans le CA, en-tête de la Caisse). Sombre par défaut.
- Choix mémorisé sur l'appareil (`localStorage["be-theme"] = "clair" | "sombre"`), commun aux deux apps ; appliqué dans <head> avant l'affichage (pas de flash).
- Thème clair = surcharge des variables CSS sous `html[data-theme="clair"]` + quelques corrections ciblées. Les fenêtres de sécurité (MFA) restent sombres, et les mails/PDF ne changent pas.

- 22/11/2026 : dispense de double authentification ajoutée pour 3 membres (table `mfa_dispenses`, qui en contenait déjà une).
- 24/11/2026 : **décharge double authentification** (`sql/2026-11-24_mfa_decharges.sql`, fonction `mfa-decharge`, page `decharge-mfa.html`). Lien Sécurité-BE (sans expiration, une fois) envoyé à 4 membres (liste dans la table `mfa_decharges`). Signature au mot de passe sans code → `mfa_dispenses` + PDF (code SIG-…) dans `fin-mandat/decharges-mfa` (espace Propriétaire › Fin de mandat › Copies gardées) + PDF par mail à la personne seule.

## PV : police, taille et export Word (22/11/2026)
- Rédaction du PV : choix de la police (Calibri, Arial, Times, Garamond, Cambria, Georgia, Verdana) et de la taille (9 à 12 pt, 10 pt par défaut). Enregistrés dans `pv_contenu.police/taille` ; dernier choix gardé sur l'appareil (`be-pv-style`). Utilisés par l'aperçu, le PDF signé et le Word.
- Bouton « Télécharger en Word (.docx) » (`reu-word`, `pvDocxBlob` / `pvDocxFichiers` : HTML du PV → WordprocessingML, JSZip de caisse/lib). Styles Word réels (Titre, Titre 1/2, listes, pied « Page x / y »). Les procurations signées (PDF) ne sont pas dans le Word.
- Mise en page plus classique : en-tête « Bureau étudiant · Conseil d'administration », texte justifié, plus de « Document généré automatiquement », « ✓ traité », « Proposé par ».
- Dépôt du PV final dans la réunion (22/11/2026) : partie « Procès-verbal » → champ « PV final » (PDF fait dans Word, `S.reuPvFichier[reunion]`). `reuPvSigner` envoie ce PDF (contrôle %PDF-, 20 Mo max) sinon le PV généré ; procurations en annexe dans les deux cas. Onglet « PV à signer » : plus de « + Faire signer un PV » ; « Corriger dans la réunion » (`pvs-ouvrir-reu`) pour un PV refusé lié à une réunion.
- 25/11/2026 : **budget CES « urgences »** (2 000 €, réserve du trésorier sur la totalité). DEM-2026-063 (2 000 €) refusée par Esat comme « mise à jour » : le demandeur demande désormais au fur et à mesure (ex. 250 €). `sql/2026-11-25_budget_certification_ca.sql` : table `caisse_budget_certif` (mention + 3 points), `caisse_certif_ca_signer()` (type de signature `certif_ca`), `caisse_certifs_ca`. Caisse : mention sous le budget, fenêtre « Certification — Aide urgente » (date du vote du CA obligatoire + mot de passe) à l'envoi, PDF « Certification d'approbation du CA » joint. Contrôle côté app seulement.
- 25/11/2026 : **rappel annuel subside BEA/CASE** (`sql/2026-11-25_rappel_subside_bea.sql`) : tâche `subside-bea-rappel`, chaque 1er mars à 08h07 UTC, mail « Trésorerie-BE » à la présidence et à la trésorerie en poste (`subside_rappel_annuel()`). Date à ajuster selon le calendrier du BEA.
- 25/11/2026 : **📁 Dossier de la secrétaire** (onglet `secdossier`, `sql/2026-11-25_dossier_secretaire.sql`). Secrétaire, Admin, propriétaire : tout voir — automatique (PV signés / refusés / en attente via `sec_dossier_pv()`, documents « PV & CR », ODJ + présences de chaque réunion, courriers signés par le secrétariat) + documents déposés par catégorie, bouton « Télécharger tout (ZIP) » (`secdZip`). Autres membres du CA (pas cooptés) : « Envoyer un document à la secrétaire », ne voient que leurs envois. Le déposant modifie/supprime ; la secrétaire (et le propriétaire) peut supprimer tout dépôt. Pastille seulement (pas de mail). Table `ca_sec_dossier`, fichiers `ca-documents/secretariat/<id>/…` (lecture restreinte par `ca_st_doc_sel`), inclus dans le ZIP « Archives du CA » (fonction `fin-mandat` v2).
- 25/11/2026 : dossier de la secrétaire — **plusieurs fichiers par document** (`ca_sec_dossier.fichiers` jsonb, max 20, `sql/2026-11-25_dossier_secretaire_multi.sql`). Avant l'envoi : liste des fichiers avec ✕ (retirer) et ✎ (remplacer), ajout d'autres fichiers. Le déposant peut ensuite ajouter / retirer / remplacer des fichiers. ZIP : un sous-dossier par document à plusieurs fichiers.
- 25/11/2026 : dossier de la secrétaire — la secrétaire (et le propriétaire) peut **retirer** (✕) ou **modifier** (✎ nom affiché + note) les éléments automatiques **dans le dossier seulement** ; les originaux (PV, réunions, courriers, Documents) ne changent jamais. « Afficher les éléments retirés » → « Remettre ». Les retirés ne vont pas dans le ZIP. Table `ca_sec_auto` (clé `pv:`, `doc:`, `reu:`, `cour:`), `sql/2026-11-25_dossier_secretaire_auto.sql`.
- 25/11/2026 : dossier de la secrétaire — **recherche + filtres** (texte, rubrique, année, déposant), **aperçu** PDF / image dans l'app (`secdApercu`), **glisser-déposer** + bouton 📷 Photo, bouton **« 📁 Dossier secrétaire »** sur chaque document de l'onglet Documents (copie du fichier), **corbeille 30 jours** (`supprime_le`, RPC `sec_dossier_corbeille`, `sql/2026-11-25_dossier_secretaire_corbeille.sql` ; restauration ou suppression définitive ; purge automatique par l'app après 30 jours).
- 25/11/2026 : **fin de mandat — dossier de la secrétaire** (fonction `fin-mandat` v3) : 3e zip `dossier-secretaire-…` (même rangement que le bouton ZIP du dossier, construit par `secPlan()` / `partieSec()`), le 24/06/2027 envoyé **à la secrétaire seule** (`ca_meta.secretaires`, sinon secrétariat de `fin_mandat_destinataires`) pour le transmettre à la nouvelle secrétaire (liens 30 jours). Copie dans Propriétaire › Fin de mandat ; « Renvoyer » (case secrétariat) renvoie aussi ce zip ; « Aperçu » le fabrique aussi. Corbeille et éléments retirés exclus, noms modifiés repris.
- 05/12/2026 : **page d'erreur** (`sql/2026-12-05_page_erreur_alerte.sql`) : déclencheur `zz_erreur_alerte` sur `ca_meta` (erreur_ca / erreur_caisse / erreur_billets) → à chaque activation, changement de code ou désactivation : mail « Sécurité-BE » à la présidence et au secrétariat (`fin_mandat_destinataires()`) + ligne dans `ca_audit` (membre_id vide, donc visible par l'Admin, même si c'est le propriétaire). La page d'erreur elle-même est inchangée.
- 05/12/2026 : **noms hors du code public** (`sql/2026-12-05_noms_hors_code_public.sql`) : l'organigramme (titulaires des postes) est dans `ca_org.qui` et l'ancienne liste `PERSONNES` (p01…p19) dans la table `ca_personnes`, chargée par `loadPersonnes()` ; `index.html` ne contient plus de noms de membres (titulaire affiché via `quiPoste(p)`). Lecture : membres actifs du CA avec double authentification, pas les cooptés. Les noms ont été insérés en base, **jamais dans le dépôt**. Fichiers renommés : `2026-11-22_mfa_dispenses_3_membres.sql`, `2026-11-16_rapport_tresorerie_presidente.sql`. Le nom de la personne de confiance reste dans l'espace Soutien (fonction présentée aux étudiants, créée pour la représentation criminologie).
- 05/12/2026 : **données personnelles** — noms et détails personnels des autres membres retirés de ce fichier (remplacés par leur fonction ou par la table concernée). L'historique Git n'est pas réécrit.
- 05/12/2026 : **sécurité** — `send-email` v25 : les comptes Firebase de l'ancienne app QR (projet be-events-13c5c) ne peuvent plus envoyer de mails (le compte partagé scan@qrentry.app, mot de passe visible dans le dépôt public qr-verification, est aussi **désactivé** dans Firebase). Journal mail_envois : 0 envoi par un compte Firebase depuis le 23/10/2026. Fin de mandat : purge J + 60 jours (voir section 10).
- 06/12/2026 : **Soutien psy, CES et Médiation désactivés** (`proprio_config.modules`, + `ca_meta.ces_actif` pour la CES). Interrupteurs « Soutien psy », « CES », « Médiation » dans l'espace Propriétaire › Réglages techniques › Onglets (avec Organigramme, Contacts…). Désactivé = onglet caché pour tout le monde, propriétaire compris (`MODULES_PROPRIO_SEUL`) ; la page étudiants `?soutien` affiche « pas disponible » (lit `app_etat` en anonyme). Rien n'est effacé. `sql/2026-12-06_soutien_ces_mediation_off.sql`.
- 25/11/2026 : **onglet Transparence désactivé par défaut**. Réglage « Onglet Transparence » dans l'espace Propriétaire (au-dessus des modules en option) → `proprio_config.transparence_actif`, via `proprio_reglages({transparence})` ; `app_etat` renvoie `transparence`. Le bandeau Transparence de la Caisse (après passation) n'est pas concerné. `sql/2026-11-25_transparence_reglage.sql`.
- 25/11/2026 : **CES** : même règle que Transparence — réglage dans l'espace Propriétaire (`ca_meta.ces_actif`, désactivé, défaut `false`) ; désactivée, l'onglet « Soutien social — CES » disparaît pour tout le monde, **propriétaire compris** (`cesOngletVisible`).
- 25/11/2026 : **onglet Messages de l'Espace CA désactivé par défaut** (la Caisse n'est pas concernée). Réglage « Onglet Messages » dans l'espace Propriétaire → `proprio_config.messages_ca_actif`, `proprio_reglages({messages_ca})`, `app_etat` → `messages_ca`. `sql/2026-11-25_messages_ca_reglage.sql`.
- 28/11/2026 : Caisse — le **trésorier ne reçoit plus** les alertes « Budget presque épuisé » (80 %) ni « Budget épuisé » (100 %), même pour un budget qui lui est attribué : seuls les titulaires les reçoivent (`alerteBudget80` / `alerteBudget100`). Rubrique « Budgets à 80 % ou plus » retirée du récapitulatif hebdomadaire du trésorier (`tachesBudgetTreso`).
- 28/11/2026 : Caisse › Extraits — **dépôt et rapprochement fusionnés** en un encadré « Déposer et vérifier les extraits de compte » : le dépôt enregistre les fichiers et compare aussitôt le (premier) CSV avec la Caisse ; bouton **« Vérifier »** sur chaque CSV de la liste (`data-exrap`, relit le fichier depuis le stockage). Encadré « Comparer la banque et la Caisse » supprimé. Billetterie inchangée.
- 28/11/2026 : **Gestion journalière sans signature** (décision du trésorier, en connaissance de cause vis-à-vis de l'art. 20 / du vérificateur). `gj_creer` : plus de mot de passe ni de signature, acte `valide` dès la création, plus de mail « à signer » ; `gj_completer` : urgence possible sur un acte valide (créateur ou trésorier). App : bouton « Enregistrer l'acte », plus de boutons Signer / Réserve / Refuser ni de filtre « À signer » ; blocs de signature (carte + PDF) seulement pour les anciens actes signés. Les 4 actes 2026-001 à 004 (nettoyage salle fac, canapés, serrures urgentes, boissons COFEO/FINEST) sont valides. `sql/2026-11-28_gj_sans_signature.sql`.
- 28/11/2026 : fiche d'une demande (Caisse) — encadré **« 📎 Gestion journalière : acte GJ-… »** (avec « 🔴 dépense urgente » et son motif) quand la demande est rattachée à un acte ; RPC `gj_actes_demandes()` (le demandeur voit ses demandes, trésorier / présidente tout), `sql/2026-11-28_gj_demandes.sql`. Acte 2026-001 élargi aux produits d'entretien ACTION achetés par un membre (223,68 €). Le motif d'urgence n'est PAS mis dans `requests.urgence_motif` (réservé aux demandes urgentes hors budget).

## 12. État au 29/11/2026 et points ouverts (à lire en premier)

**Fait du 25 au 29/11** (détails dans les lignes datées ci-dessus) : dossier de la secrétaire (+ multi-fichiers, éléments auto modifiables, recherche, aperçu, corbeille 30 j, zip de fin de mandat `fin-mandat` v3) ; onglets Transparence, CES et Messages (CA) désactivés par défaut, réglages dans l'espace Propriétaire ; Caisse : plus d'alertes budget 80/100 % pour le trésorier, Extraits « Déposer et vérifier », Gestion journalière **sans signature**, lien GJ sur la fiche des demandes.

**Données corrigées à la main (Caisse)**
- Budget « Budget impression PUB 1er numéro des Novelles 26-27 » (350 €) **rouvert** le 25/11 (histo « Budget rouvert »).
- **Carte du BE …9042 utilisée par la présidente** : ses petites dépenses (COFEO SERVICES, FINEST GLOBE…) sont mises à son nom (`created_by` = la présidente, `author_name` = son nom, `origine` = `presidente`), catégorie **« Boissons de réunion / pour cooptés »**, date = date réelle de l'achat (celle du libellé carte, pas la date comptable), note « Paiement par la carte du BE (…9042), utilisée par [nom de la présidente]. Justificatif : extrait de compte ING BE74 3630 5774 0807, mouvement n° N (hh h mm). Pas de ticket ni de facture nécessaire. », **sans pièce jointe** (Esat ne veut pas l'extrait joint), et rattachées à l'acte GJ **2026-004**.
- Les 265,45 € du 24/11 (venus de l'autre compte du BE, BE39 … 3319) : libellé « Vente de codes et de syllabus » + note sur l'erreur de compte des QR codes.

**Gestion journalière (gj_actes)** : 2026-001 Nettoyage, désinfection et produits d'entretien de la salle facultaire (223,68 €) · 2026-002 Canapés (110 €) · 2026-003 Serrures, **urgente** (595 €, motif : anciens admins et cooptés avaient les clés, risque de vol de codes et de matériel) · 2026-004 Boissons de réunion / pour cooptés (26,30 €, 14 COFEO + 5 FINEST). Descriptions justifiées par l'**art. 20** (et 10.3 pour la carte). Billet de foot d'un membre (67 €) volontairement **hors** GJ.

**Rapprochement bancaire** : fait pour **toutes** les opérations du 01/07 au 28/11/2026 (mouvements 910 → **1107**) ; totaux banque = Caisse au centime. Convention : dépense / recette → « [mouvement N] » ajouté à la note ; demande → ligne d'historique (`events`) « Paiement confirmé par l'extrait de compte ING BE74 3630 5774 0807 : mouvement n° N du JJ/MM/AAAA — montant ». Virements groupés : 945 (208,59 €, LACHEHEB) et 963 (187,50 €, NACIRI) = remboursements du CA sortant (8 + 14 recettes). **Prochain extrait : à partir du mouvement 1108.**

**Statuts (PDF fourni par Esat, pas dans le dépôt)** — articles utiles : 10.2 (engagement par deux administrateurs agissant conjointement), 10.3 (président et trésorier gèrent les comptes et le terminal de paiement), **17** (actes signés par deux administrateurs), **20** (gestion journalière : deux délégués conjointement dont la présidence ; vie quotidienne, intérêt mineur ou urgence), 25.x (CES, confidentialité), 38 (comptes annuels).

**Points ouverts**
1. GJ **sans signature** : contraire aux art. 17 et 20 (Esat informé, il accepte). Question laissée sans réponse : remettre la double signature (chacun signe lui-même) ? Ne pas signer à leur place.
2. Pas trouvé de **PV du CA déléguant** la gestion journalière (art. 20) à la présidente et à Esat.
3. ~~`fin-mandat` v3 non relue~~ : comparée le 05/12/2026 (identique au dépôt), puis v4 déployée et relue.
4. Billetterie : son encadré CSV n'a pas été fusionné avec « Déposer et vérifier » (Esat : « pour le moment »).
5. Chiffrement : Esat a décidé de **ne pas** chiffrer davantage (IBAN, messages, mails) — ne pas reproposer.
