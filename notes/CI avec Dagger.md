# CI du labo avec Dagger (proposition)

Note de travail, pas du contenu de rapport. Dépôt concerné : `~/Code/vinoveritas-lab`, branche `local-ci`.

> **État (4 novembre 2026).** Décidé : SDK TypeScript sous Bun, Dagger installé avec Homebrew, en local seulement pour l'instant (pas de GitHub Actions). Fait : étape 1 sans `checks.yml` (les six checks passent), `verify` et `deploy` écrits mais pas encore lancés sur le labo. Journal : étape 32 de `NOTES.md`.

## Idée

Un seul module Dagger, à la racine du dépôt, qui décrit **tests, contrôles et déploiement**. La même commande tourne sur le Mac et dans GitHub Actions : la CI ne fait qu'appeler `dagger`. Chaque étape est une fonction séparée, donc on lance seulement ce qu'on veut (les tests seuls, le déploiement seul, une seule machine…).

Trois niveaux, du plus sûr au plus risqué :

| Niveau | Ce qu'il fait | Besoin du labo ? | Secrets ? | Où |
|---|---|---|---|---|
| 1. Tests statiques (`dagger check`) | fmt, validate, lint, syntax-check, scan de secrets | Non | Non | Mac, GitHub Actions à chaque push et PR |
| 2. Contrôles (`dagger call verify`) | Les plays `verify` de `verify.yml`, en lecture seule | Oui | Oui | Mac (tunnel WireGuard) |
| 3. Déploiement (`dagger call deploy`) | Les playbooks dans l'ordre du README, avec `--only`, `--skip`, `--check-mode` | Oui | Oui | Mac ; un runner sur le serveur plus tard, éventuellement |

`tofu apply` **reste hors de Dagger**. L'état est sur le Mac, et `1-server/` peut réinstaller le serveur. Dagger fait seulement `tofu plan` (lecture).

## Niveau 1 : tests statiques

Fonctions marquées `@check`, sans argument obligatoire, lancées en parallèle par `dagger check` :

| Check | Commande dans le conteneur | Remarque |
|---|---|---|
| `tofu-fmt` | `tofu fmt -check -recursive 1-server 2-lab` | |
| `tofu-validate` | `tofu init -backend=false && tofu validate`, pour `1-server/` et `2-lab/` | À vérifier : `2-lab/` lit `ansible/secrets/windows.yml`. Si `validate` en a besoin, fournir un faux fichier |
| `yamllint` | `yamllint ansible/` | Ajouter un `.yamllint` |
| `ansible-lint` | `ansible-lint ansible/` | Ajouter un `.ansible-lint` ; des corrections à prévoir au premier passage |
| `ansible-syntax` | `ansible-playbook --syntax-check` sur chaque playbook | Exige un `ansible/requirements.yml` (manque aujourd'hui) |
| `secrets-scan` | `gitleaks detect` | Le dépôt est **public** et des secrets traînent à côté (`.env`, `tfvars`, `ansible/secrets/`) |

`ansible/requirements.yml` à créer, avec les collections réellement utilisées : `ansible.posix`, `ansible.windows`, `community.windows`, `microsoft.ad`, `openvswitch.openvswitch`, `pfsensible.core`. Il servira aussi sur le Mac, le serveur et ADMIN01 (aujourd'hui `pfsensible.core` n'est que sur le Mac).

Les versions de tofu et d'ansible-core sont figées dans l'image du conteneur (aujourd'hui sur le Mac : OpenTofu 1.13.2, ansible-core 2.21.5).

## Niveau 2 : contrôles du labo

`dagger call verify --zone=linux` lance le premier passage de `verify.yml` depuis le conteneur, via ProxyJump comme depuis le Mac. `dagger call verify --zone=windows` lance le second **sur ADMIN01** : rsync de `ansible/` (secrets compris), puis `ssh root@admin01 ansible-playbook verify.yml --tags verify --limit windows`. On garde ainsi le principe « seul ADMIN01 joint les Windows » (flux F11), ce qui est cohérent avec la mission 2.

Pour le rapport : ces contrôles prouvent que les mesures sont testées, et leur sortie peut servir de preuve.

## Niveau 3 : déploiement

Une fonction `deploy` qui connaît l'ordre du README et l'endroit d'où lancer chaque étape :

| Étape | Playbook | Lancé |
|---|---|---|
| `ovs` | `ovs.yml` | conteneur |
| `admin01` | `admin01.yml` | conteneur |
| `siem01` | `siem01.yml` | conteneur |
| `pfsense` | `pfsense.yml` | conteneur (ProxyJump par ADMIN01) |
| `dc01`, `ad-users`, `fs01`, `file-shares` | idem | ADMIN01 |
| `client01` | F21 ouverte, `client01.yml`, F21 refermée (même en cas d'échec) | conteneur pour F21, ADMIN01 pour le playbook |
| `wazuh-agents` | `wazuh_agents.yml --limit admin01,ovs`, puis `--limit windows` | conteneur, puis ADMIN01 |

Options :

- `--only=pfsense,ovs` : seulement ces étapes, dans l'ordre normal ;
- `--skip=client01` : tout sauf ces étapes ;
- `--check-mode` : `ansible-playbook --check --diff`, pour voir ce qui changerait sans rien toucher ;
- `--verify=false` : ne pas enchaîner les contrôles après le déploiement (par défaut, on les enchaîne).

Et une fonction `plan --root=2-lab` pour `tofu plan`, en lecture seule. `1-server/` demande les identifiants OVH (`--ovh-env=file:./1-server/.env`).

## Exemples de commandes

```bash
dagger check                                   # tous les tests statiques
dagger check ansible-lint                      # un seul test
dagger call verify --zone=linux --ssh=$SSH_AUTH_SOCK
dagger call deploy --only=pfsense --check-mode --ssh=$SSH_AUTH_SOCK --pfsense-secrets=file:./ansible/secrets/pfsense.yml
dagger call deploy --skip=client01,wazuh-agents --ssh=$SSH_AUTH_SOCK --windows-secrets=file:./ansible/secrets/windows.yml --pfsense-secrets=file:./ansible/secrets/pfsense.yml
```

Les secrets n'entrent jamais dans le cache ni dans les logs de Dagger : ils sont passés en `file:`, `env:` ou `op://` (1Password, que tu as déjà). `ansible/secrets/` est exclu du répertoire envoyé au conteneur et n'y est monté que comme secret. La clé SSH reste dans l'agent du Mac (`--ssh=$SSH_AUTH_SOCK`).

## Code

Dans le dépôt : `dagger.json` et `.dagger/src/index.ts` (TypeScript, runtime Bun). Mode d'emploi : section « Tests et déploiement avec Dagger » du `README.md` du dépôt.

## GitHub Actions

- `.github/workflows/checks.yml` : à chaque push et PR, sur un runner hébergé par GitHub, `dagger/dagger-for-github@v8` avec `verb: check`. Pas de secret, pas d'accès au labo : sans risque.
- Le déploiement depuis GitHub, **plus tard ou jamais**. Il faudrait un runner auto-hébergé sur le serveur `pve` (le seul à joindre le réseau nat). Or le dépôt est **public** : GitHub déconseille les runners auto-hébergés sur un dépôt public, parce qu'une PR venue d'un fork peut exécuter du code sur la machine. Si on le fait : déclenchement manuel seulement (`workflow_dispatch`), sur `main`, un environnement `lab` avec approbation, ou alors passer le dépôt en privé. D'ici là, le déploiement se lance depuis le Mac, avec la même commande `dagger`.

## Points à vérifier

- Le conteneur Dagger sur le Mac (OrbStack) joint-il `10.99.0.1` à travers le tunnel WireGuard ? Normalement oui (NAT par l'hôte), à tester.
- L'inventaire choisit ProxyJump selon `hostname -s == pve`. Dans un conteneur, ce n'est jamais `pve` : sur le serveur, il faudra une variable pour forcer le mode direct.
- Version de Dagger : 0.21.11 retenue (formule Homebrew, figée dans `dagger.json`). La 1.0 est en bêta et sa syntaxe de filtres change (`dagger check --check=lint`).

## Étapes proposées

1. `requirements.yml`, configs de lint, module Dagger avec les checks du niveau 1 (fait) ; `checks.yml` dans GitHub Actions (plus tard).
2. `verify` (niveau 2), testé depuis le Mac.
3. `deploy` (niveau 3), d'abord en `--check-mode`, puis pour de vrai, étape par étape.
4. Éventuellement, `plan` pour OpenTofu, puis le runner sur `pve`.
