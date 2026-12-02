# Règles comptables

Aucun module comptable n’est implémenté. Avant sa réalisation, définir le plan comptable applicable au marché visé, la devise et les règles d’arrondi, les périodes, les écritures immuables, les contrepassations, ainsi que les droits de validation. Chaque pièce comptable devra équilibrer débit et crédit et être créée de façon transactionnelle et idempotente. Les validations réglementaires restent à établir avant usage réel.
# Fondations du journal comptable

La migration `202612020003_double_entry_accounting.sql` ajoute les comptes et le journal par organisation. Une écriture contient au moins deux lignes; chaque ligne porte un débit ou un crédit strictement positif, jamais les deux. La somme débit doit égaler la somme crédit.

Les clients authentifiés disposent uniquement de la lecture filtrée par permission `finance.read`. L’ajout passe par `post_journal_entry`, qui vérifie `finance.manage`, l’équilibre du journal et l’appartenance des comptes à la même organisation dans une transaction. La fonction enregistre ensuite un événement d’audit. Il s’agit de la fondation du module: plan de comptes initial, annulations contrôlées, rapprochements, taxes, pièces, devis, factures et écrans de gestion restent à réaliser.
