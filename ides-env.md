---
title: Anatomie d'un IDE moderne
description: Comprendre les composants d'un environnement de développement (LSP, tree-sitter, formatter, linter, DAP, build cache) à travers cinq éditeurs et six langages.
tags: [tutorial, cours, devops, ide]
---

# But du cours

À la fin de ce cours vous saurez :

- nommer les **composants** d'un IDE moderne et expliquer le rôle de chacun (langage server, formatter, linter, debugger, parseur, cache de compilation) ;
- choisir le bon outil pour le bon symptôme — savoir si votre problème vient du *LSP*, du *linter*, du *formatter* ou de l'éditeur lui-même ;
- reconnaître les outils-stars de l'écosystème : `vtsls`, `rust-analyzer`, `tinymist`, `nixd`, `terraform-ls`, `tofu-ls`, `eslint`, `biome`, `alejandra`, `codelldb`, `mold`, `sccache`, `tree-sitter`… ;
- ouvrir le même projet dans VSCode, Neovim, Helix, Zed et Emacs sans rien réinstaller, parce que les grands éditeurs modernes savent généralement parler LSP, et beaucoup savent aussi parler DAP, directement ou via extensions.

On utilisera un flake Nix appelé `ide-env` comme cobaye : il installe les cinq éditeurs et toute la batterie d'outils en une seule commande. **Nix n'est pas le sujet du cours** — c'est juste de la colle pour qu'on puisse essayer les outils sans passer une journée à les installer un par un.

---

## Pourquoi parler de « composants » ?

Quand vous ouvrez VSCode pour la première fois, tout ce que vous voyez c'est un éditeur de texte avec quelques boutons. En réalité, ce que vous tenez dans les mains c'est un orchestre. Une dizaine de programmes indépendants tournent en arrière-plan et discutent entre eux pour vous donner :

- la **coloration syntaxique** (les mots-clés en bleu, les chaînes en vert) ;
- l'**auto-complétion** intelligente (« quand je tape `arr.`, propose-moi les méthodes d'un tableau ») ;
- les **erreurs en temps réel** (le squiggle rouge sous la variable mal orthographiée) ;
- le **formatage automatique** (vos parenthèses à la bonne place quand vous sauvegardez) ;
- le **renommer-partout** (changer le nom d'une fonction et que toutes les références suivent) ;
- le **debugger** (poser un breakpoint et inspecter les variables) ;
- la **recherche dans tout le projet** (`Ctrl+Maj+F`).

Chacune de ces fonctions est rendue par un programme distinct. Et le beau dans tout ça, c'est que **ces programmes ne savent pas dans quel éditeur ils tournent**. Vous pouvez prendre `rust-analyzer` et le brancher sur VSCode, sur Neovim, sur Helix, sur Emacs ou sur Zed — il fait exactement la même chose dans les cinq.

Comprendre cette séparation, c'est savoir *qui est responsable de quoi*. Quand quelque chose va de travers, vous savez quel composant interroger — au lieu de redémarrer l'éditeur en croisant les doigts.

---

## La carte des composants

```mermaid
flowchart TD
    Editor["Éditeur<br/>(VSCode / Neovim / Helix / Zed / Emacs)"]
    Editor -->|protocole LSP| LSP["Language Server<br/>(rust-analyzer, vtsls, tinymist...)"]
    Editor -->|protocole DAP| DAP["Debug Adapter<br/>(codelldb, vscode-js-debug)"]
    Editor -->|bibliothèque| TS["Tree-sitter<br/>(grammaire + parsing)"]
    Editor -->|appel direct| Fmt["Formatter<br/>(biome, rustfmt, alejandra...)"]
    Editor -->|appel direct| Lint["Linter<br/>(eslint, clippy, statix...)"]
    LSP -->|sait compiler| Compiler["Compilateur du langage<br/>(rustc, tsc, typst...)"]
    Compiler --> Cache["Build cache + linker<br/>(sccache, mold)"]
```

Cinq composants principaux, deux protocoles standards (**LSP** et **DAP**), une bibliothèque commune (**Tree-sitter**), et l'éditeur au milieu qui coordonne tout ça.

| Composant      | Question qu'il répond                                           | Exemples                                |
|----------------|-----------------------------------------------------------------|-----------------------------------------|
| Éditeur        | « Comment vous voyez et tapez le texte »                        | VSCode, Neovim, Helix, Zed, Emacs       |
| Language Server (LSP) | « Que veut dire ce code ? » (types, complétion, refs, erreurs) | `rust-analyzer`, `vtsls`, `tinymist`    |
| Tree-sitter    | « Quelle est la structure de ce fichier ? »                     | grammaires `nix`, `rust`, `typescript`… |
| Formatter      | « Donne-moi une version proprement indentée »                   | `biome`, `rustfmt`, `alejandra`         |
| Linter         | « Y a-t-il des anti-patterns ? »                                | `eslint`, `clippy`, `statix`, `tflint`  |
| Debug Adapter (DAP) | « Pose un breakpoint et inspecte les variables »           | `codelldb`, `vscode-js-debug`           |
| Build cache    | « Ai-je déjà compilé ça ? Réutilise-le »                        | `sccache`                               |
| Linker         | « Assemble les objets compilés en un binaire — vite »           | `mold`                                  |

On va passer chacun en revue.

---

## 1. Le Language Server Protocol (LSP)

### Le problème qu'il résout

Avant le LSP, chaque éditeur avait son propre plugin pour chaque langage. Vous codez en Python ? Il fallait :

- un plugin Python pour VSCode,
- un plugin Python pour Vim,
- un plugin Python pour Emacs,
- un plugin Python pour Sublime Text…

Et le même travail pour chaque langage. **N éditeurs × M langages = N×M plugins à maintenir** par la communauté. Tout le monde réinventait la même intelligence dans son coin, mal.

En 2016 Microsoft propose une idée simple : **le protocole**. Un seul programme par langage (le *language server*), qui échange des messages JSON-RPC avec l'éditeur. En pratique, beaucoup de serveurs utilisent stdin/stdout, mais le protocole peut aussi passer par d'autres transports selon les clients et serveurs. Tous les éditeurs implémentent ce protocole une fois pour toutes. **N + M** au lieu de N×M.

```mermaid
sequenceDiagram
    participant Editor as Éditeur
    participant LSP as Language Server
    Editor->>LSP: textDocument/didOpen { uri: "main.rs", text: "..." }
    Editor->>LSP: textDocument/didChange { changes: [...] }
    Editor->>LSP: textDocument/completion { position: 12, 5 }
    LSP-->>Editor: [{ label: "println!", kind: Snippet }, ...]
    Editor->>LSP: textDocument/hover { position: 8, 12 }
    LSP-->>Editor: { contents: "fn print() -> ()" }
```

L'éditeur envoie « le fichier vient d'être ouvert », « la ligne 12 vient de changer », « propose-moi des complétions à la position 12 :5 ». Le serveur répond. Aucune des deux parties ne sait quel programme est de l'autre côté.

### Les LSP que vous croiserez

| Langage         | LSP                          | Spécialité                                                            |
|-----------------|------------------------------|-----------------------------------------------------------------------|
| TypeScript / JS | `vtsls`                      | Wrapper LSP qui embarque l'extension TypeScript officielle de VS Code côté serveur |
| Rust            | `rust-analyzer`              | Évalue les macros, les traits, les génériques                         |
| Nix             | `nixd`                       | LSP moderne qui *évalue* votre flake pour donner des suggestions précises |
| Typst           | `tinymist`                   | LSP + preview live du document Typst                                   |
| Terraform/HCL   | `terraform-ls`               | Serveur de langage officiel pour Terraform                            |
| OpenTofu/HCL    | `tofu-ls`                    | Serveur de langage officiel OpenTofu ; à préférer pour les projets OpenTofu |
| Ansible (YAML)  | `ansible-language-server`    | Schéma + références de modules                                        |
| Tailwind CSS    | `tailwindcss-language-server`| Complétion des classes dans n'importe quel template                   |

### Astuces de terrain

> ****Note importante**** : un LSP est un processus à part. Quand il devient « bizarre » (complétions absentes, erreurs fantômes), votre premier réflexe n'est pas de redémarrer l'éditeur, c'est de **redémarrer le serveur**.

```bash
# Dans Neovim avec nvim-lspconfig
:LspRestart

# Dans Emacs (eglot)
M-x eglot-shutdown
M-x eglot

# Dans Helix
:lsp-restart

# Dans VSCode
F1 → "<langage>: Restart Server"   # cible le bon serveur sans recharger tout VSCode
# Fallback gros marteau : "Developer: Reload Window"
```

En Neovim pur, `:LspRestart` n'est pas une commande core : elle vient de `nvim-lspconfig`, que le flake installe. Sans ce plugin, on redémarre plutôt les clients avec les API Lua `vim.lsp.stop_client()` puis `vim.lsp.start()`.

Si le serveur n'arrive même pas à démarrer :

```bash
which rust-analyzer        # Le binaire est-il dans le PATH ?
rust-analyzer --version    # Est-il du bon âge pour votre projet ?
```

Et un grand classique : **ouvrez le fichier depuis la racine du projet**, pas depuis un sous-dossier perdu. Les LSP cherchent un marqueur (`Cargo.toml`, `package.json`, `flake.nix`, `.git/`) pour savoir où commence votre projet.

---

## 2. Tree-sitter

### Le problème qu'il résout

Comment colorer un fichier en bleu/vert/jaune ? Pendant des décennies, les éditeurs utilisaient des **regex** : « tout ce qui matche `\bfunction\b` est un mot-clé ». Ça marche pour les cas simples, ça casse dès qu'on a une chaîne de caractères qui contient le mot `function`, des macros, du JSX, ou n'importe quelle construction un peu vivante.

Tree-sitter est un **parseur incrémental** : il construit l'arbre syntaxique complet de votre fichier très rapidement, et le met à jour à chaque frappe **sans tout reparser**. L'éditeur n'a plus à deviner ce qu'est un mot-clé : il lui demande à l'arbre.

```
function greet(name) {
  return `Hello ${name}!`
}
```

Devient un arbre :

```
program
└── function_declaration
    ├── identifier: greet
    ├── formal_parameters: (name)
    └── statement_block
        └── return_statement
            └── template_string
                ├── string_fragment: "Hello "
                ├── template_substitution: ${name}
                └── string_fragment: "!"
```

L'éditeur peut alors : colorer chaque type de nœud, sélectionner « la fonction entière », naviguer aux frères/parents, plier les blocs…

> Tree-sitter ne remplace pas un compilateur, un LSP ou un linter. Il sait construire une structure syntaxique robuste et incrémentale, mais les diagnostics affichés dans l'éditeur viennent le plus souvent du LSP, du compilateur ou du linter.

### Où vous le trouvez

| Éditeur | Comment c'est branché                                       |
|---------|-------------------------------------------------------------|
| Neovim  | Plugin `nvim-treesitter`, grammaires installées séparément  |
| Helix   | Natif depuis le début ; configuration dans `languages.toml` |
| Emacs   | Intégré au cœur (`treesit`) depuis Emacs 29                 |
| Zed     | Intégré au cœur                                             |
| VSCode  | Utilise surtout les grammaires TextMate pour la coloration syntaxique, complétées par les semantic tokens des extensions/LSP ; Tree-sitter existe via extensions ou expérimentations, mais ce n'est pas le modèle standard général |

### Astuces

- Si la coloration syntaxique fait n'importe quoi sur un fichier, la grammaire tree-sitter est probablement obsolète ou mal installée. Reconstruire ou mettre à jour la grammaire est souvent la solution.
- Dans Neovim : `:TSUpdate` régénère les grammaires.
- Dans Emacs : `treesit-extra-load-path` doit pointer vers les `.so` des grammaires.
- Tree-sitter permet aussi des **textobjects** : `vif` dans Neovim sélectionne « l'intérieur de la fonction ». À combiner avec des plugins comme `nvim-treesitter-textobjects`.

---

## 3. Formatter

### Définition stricte

Un formatter **réarrange votre code sans changer son sens**. Il n'ajoute pas de logique, ne renomme pas de variables, ne corrige pas de bugs. Il prend du code valide et le ressort avec une mise en forme cohérente : indentation, sauts de ligne, espaces, alignement.

```typescript
// Avant
const x={a:1,    b:2}

// Après biome format
const x = { a: 1, b: 2 };
```

| Langage    | Formatter                  | Note                                              |
|------------|----------------------------|---------------------------------------------------|
| JS / TS    | `biome`                    | Toolchain web rapide écrite en Rust ; formatter/linter pouvant remplacer Prettier/ESLint dans certains projets |
| Rust       | `rustfmt`                  | Inclus dans la toolchain Rust officielle          |
| Nix        | `alejandra`                | Opinionné, déterministe                           |
| Typst      | `typstyle`                 | Formatter populaire, rapide et opinionné pour Typst |
| Terraform  | `terraform fmt`            | Inclus dans `terraform` lui-même                  |

### Format-on-save

Quasiment tous les éditeurs supportent « formatter à chaque sauvegarde ». C'est **le bon réflexe** :

```jsonc
// VSCode settings.json
"editor.formatOnSave": true
```

```toml
# Helix languages.toml — déjà fait dans le flake
[[language]]
name = "rust"
auto-format = true
```

```lua
-- Neovim (avec conform.nvim, déjà fait dans le flake)
format_on_save = { timeout_ms = 2000, lsp_format = "fallback" }
```

> ****Note importante**** : la version du formatter doit être **figée dans le projet**, pas dans votre éditeur perso. Si vous avez `biome 1.9` et votre collègue `biome 1.10`, chacun sauve un fichier différemment et le diff devient illisible. Quand on a un flake, c'est résolu : tout le monde utilise la même version, point.

### Différence avec un linter

Un **formatter** dit « voilà ta mise en page ». Un **linter** dit « ton code a un problème ». Le linter peut aussi proposer des fix automatiques, mais son rôle premier c'est de **signaler**.

---

## 4. Linter

| Linter           | Cible            | Ce qu'il attrape                                                 |
|------------------|------------------|------------------------------------------------------------------|
| `eslint`         | JS / TS          | Variables inutilisées, conventions, règles configurables         |
| `biome` (linter mode) | JS / TS    | Toolchain web rapide qui combine formatter, linter et autres outils |
| `clippy`         | Rust             | Usages risqués ou non idiomatiques selon les lints activés, par exemple `.unwrap()` si `clippy::unwrap_used` est activé, `clone` inutiles, etc. |
| `statix`         | Nix              | Anti-patterns, `let in` qui peuvent être inlinés                 |
| `deadnix`        | Nix              | Bindings et arguments morts                                      |
| `tflint`         | Terraform        | Mauvaises pratiques, providers obsolètes                         |
| `ansible-lint`   | Ansible YAML     | Idempotence, modules dépréciés                                   |

### Le piège classique

Beaucoup débutants pensent que « toutes les erreurs viennent du LSP ». Faux. Quand vous voyez un squiggle :

```mermaid
flowchart LR
    Sq["Squiggle dans l'éditeur"]
    Sq --> Q1{"Erreur de type ?<br/>Variable inconnue ?"}
    Q1 -->|Oui| LSP["Vient souvent du LSP<br/>(rust-analyzer, vtsls...)"]
    Q1 -->|Non| Q2{"Style ? Anti-pattern ?<br/>Variable inutilisée ?"}
    Q2 -->|Oui| Lint["Vient souvent du linter<br/>(eslint, clippy, statix...)"]
    Q2 -->|Non| Q3{"Erreur de syntaxe<br/>ou compilation ?"}
    Q3 -->|Oui| Compiler["Vient souvent du compilateur<br/>ou du LSP qui l'expose"]
    Q3 -->|Non| Other["Regarder la source du diagnostic<br/>dans l'éditeur"]
```

Tree-sitter peut expliquer une coloration ou un pliage cassé, mais pas, en général, un diagnostic de type « variable inconnue », « type invalide » ou « lint interdit ».

Savoir d'où vient le message vous fait gagner des heures. Dans VSCode, passez la souris sur le squiggle : l'origine est indiquée entre crochets (`[ts]`, `[eslint]`, `[rust-analyzer]`).

---

## 5. Le protocole DAP — pour le debugger

DAP = **Debug Adapter Protocol**. Même idée que LSP, appliquée au debug : un seul adaptateur par langage, parlé par tous les éditeurs.

```mermaid
sequenceDiagram
    participant Editor as Éditeur
    participant DAP as Debug Adapter
    participant Prog as Programme cible
    Editor->>DAP: setBreakpoints { lines: [42] }
    DAP->>Prog: lance avec breakpoints
    Prog-->>DAP: stopped at line 42
    DAP-->>Editor: stopped event
    Editor->>DAP: scopes / variables / stackTrace
    DAP-->>Editor: { locals: { x: 5, name: "alp" } }
```

Les deux adaptateurs que vous croiserez le plus :

- **`codelldb`** : debugger pour Rust, C, C++. Built-in dans l'extension `vadimcn.vscode-lldb` de VSCode, réutilisable depuis Neovim via `nvim-dap`.
- **`vscode-js-debug`** : pour JS/TS, Node, navigateur. Idem, réutilisable hors VSCode.

### Tip principal

Beaucoup de problèmes DAP sont en réalité des **chemins mal renseignés**. Dans Neovim avec `nvim-dap` :

```lua
dap.adapters.codelldb = {
  type = "server",
  port = "${port}",
  executable = {
    command = "/chemin/exact/vers/codelldb",   -- ⚠️ ici
    args = { "--port", "${port}" },
  },
}
```

Si ce chemin est faux ou bouge entre deux machines, rien ne marche. Avec un flake, le chemin est résolu vers le Nix store et ne bouge plus.

---

## 6. Le moteur de complétion

Distinct du LSP. Le **LSP fournit la liste des candidats** (« voici les méthodes de cet objet »). Le **moteur de complétion** est ce qui *affiche* le menu, gère le filtrage flou, applique le snippet, fusionne les sources (LSP + snippets + chemins de fichiers + mots du buffer).

| Éditeur | Moteur                                  |
|---------|-----------------------------------------|
| Neovim  | `blink-cmp` (moteur de complétion avec fuzzy matcher Rust) ou `nvim-cmp` (référence historique) |
| Emacs   | `corfu` (in-buffer) + `cape` (sources)  |
| Helix   | Intégré                                 |
| Zed     | Intégré                                 |
| VSCode  | Intégré                                 |

Astuce : si la complétion est lente, commencez par distinguer deux choses : le temps que met le LSP à produire les candidats, et le temps que met l'éditeur à les afficher, filtrer et trier. La lenteur peut venir du serveur LSP, d'un gros workspace, de l'indexation, ou du moteur de complétion côté éditeur. Les moteurs modernes comme `blink-cmp`, `nvim-cmp`, `corfu` ou les moteurs intégrés des éditeurs peuvent être très rapides, mais leurs performances dépendent aussi de la configuration et des sources activées.

---

## 7. Cache de compilation et linker rapide

Vous compilez un projet Rust. Vous changez une ligne. `cargo build` reprend tout. Pourquoi ?

Parce que Cargo compile chaque crate dans son propre dossier local. Si vous avez deux projets qui dépendent tous les deux de `serde`, vous compilez `serde` **deux fois**.

### `sccache`

Le **cache de compilation**. Branché en `RUSTC_WRAPPER`, il intercepte chaque appel à `rustc`, hache les inputs, et regarde dans un cache global. Si le hash existe, il sert le résultat depuis le cache.

```bash
export RUSTC_WRAPPER="sccache"
cargo build      # premier build : peuple le cache
cargo clean
cargo build      # second build : beaucoup plus rapide, servi depuis le cache
```

### `mold`

Le **linker**. Quand `rustc` ou `clang` a fini de compiler tous les `.o`, il faut les coller ensemble en un binaire. C'est l'étape `linker`. Le `ld` historique est lent. **mold** est un linker récent écrit pour la vitesse — sensiblement plus rapide que `ld` sur de gros projets, surtout sur l'étape de link finale.

```bash
export CARGO_TARGET_X86_64_UNKNOWN_LINUX_GNU_RUSTFLAGS="-C link-arg=-fuse-ld=mold"
```

Selon la plateforme et le toolchain, la configuration de `mold` peut passer par `RUSTFLAGS`, par `.cargo/config.toml`, ou par un linker explicite comme `clang` avec `-fuse-ld=mold`. Vérifiez la méthode recommandée pour votre environnement.

Effet combiné `sccache + mold`, ordres de grandeur à adapter selon la machine, le projet, le taux de cache hit et la configuration du linker :

| Scénario                            | Sans optimisation | Avec mold + sccache              |
|-------------------------------------|-------------------|----------------------------------|
| Premier build complet               | long              | un peu plus court (link plus rapide) |
| Build incrémental                   | court             | très court                       |
| Clean + rebuild après un build précédent | long          | court (cache hit sccache)        |

C'est la différence entre « j'attends en regardant l'écran » et « ça compile pendant que je relis mon code ».

---

## 8. Outils CLI compagnons

Pas dans l'éditeur, mais branchés partout :

| Outil       | Rôle                                                              |
|-------------|-------------------------------------------------------------------|
| `ripgrep`   | `grep` ultra-rapide, base de toute recherche plein-texte          |
| `fd`        | `find` moderne ; à coupler avec `fzf` et telescope                |
| `fzf`       | Sélecteur flou ; raccourcis shell (`Ctrl-T`, `Ctrl-R`)            |
| `lazygit`   | TUI Git : staging, branches, rebase sans quitter le terminal      |
| `delta`     | Pager `git diff` avec coloration syntaxique                       |
| `gh`        | GitHub CLI : `gh pr create`, `gh issue list`                      |
| `jq` / `yq` | Manipulation JSON / YAML                                          |
| `httpie`    | `http GET https://...` plus lisible que `curl`                    |
| `bat`       | `cat` avec coloration syntaxique                                  |

Astuce : `rg`, `fd`, `fzf` ensemble = une recherche projet plus rapide que n'importe quel « Find in files » d'IDE.

```bash
fzf --preview 'bat --color=always {}'   # liste de fichiers prévisualisée
rg --files-with-matches "TODO" | fzf    # tous les fichiers avec un TODO
```

---

## 9. Visualisation PDF — un cas concret avec Typst

Cas typique : vous écrivez un cours en `.typ`, vous compilez, vous voulez voir le PDF **sans changer de fenêtre**.

| Éditeur | Mécanisme                              | Astuce                                                              |
|---------|----------------------------------------|---------------------------------------------------------------------|
| VSCode  | Extension `tomoki1207.pdf`             | Onglet PDF à côté ; rechargé automatiquement à chaque compilation   |
| Emacs   | `pdf-tools`                            | `auto-revert-mode` sur `pdf-view-mode-hook` pour le reload          |
| Neovim  | Autocmd `BufReadCmd *.pdf` → `zathura` | `:e foo.pdf` lance zathura en détaché                               |
| Helix   | Pas de plugin → externe                | `:sh zathura /chemin/vers/fichier.pdf &` ou lancement depuis un terminal |
| Zed     | Pas d'extension PDF → externe          | Idem                                                                 |

`zathura` est le visualiseur recommandé : léger, navigation au clavier façon vim, démarrage instantané, utilisable sous X11 comme sous Wayland. `mupdf` est l'alternative.

---

## 10. La colle : Nix

Maintenant qu'on sait *quoi* installer (un LSP par langage, un formatter par langage, un linter par langage, deux DAP, tree-sitter, sccache, mold, ripgrep…), reste le **comment**.

Approche manuelle : suivre les instructions de chaque outil, espérer qu'elles soient à jour, vérifier les versions, recommencer sur la machine suivante.

Approche déclarative avec **Nix Home Manager** : on liste ce qu'on veut dans un fichier, on tape une commande, et les binaires sont exposés dans le profil utilisateur et ajoutés au `PATH`. Selon la version de Nix et la configuration, `~/.nix-profile` peut être un lien vers un profil stocké ailleurs. Sur une autre machine, même fichier, même commande, même résultat.

Le projet `ide-env` fait exactement ça pour les outils de ce cours :

```bash
# Sur n'importe quel poste Linux, en une commande :
home-manager switch \
  --flake github:USER/ide-env#generic \
  --impure
```

Ce que ça fait derrière :

```mermaid
flowchart LR
    F["flake.nix"] --> Editors["installs:<br/>code, nvim, hx,<br/>zed, emacs"]
    F --> LSPs["installs:<br/>vtsls, rust-analyzer,<br/>tinymist, nixd,<br/>terraform-ls, tofu-ls"]
    F --> Fmts["installs:<br/>biome, rustfmt,<br/>alejandra, typstyle"]
    F --> Linters["installs:<br/>eslint, clippy,<br/>statix, tflint"]
    F --> Cache["installs:<br/>sccache + mold"]
    F --> Configs["écrit:<br/>~/.config/Code/<br/>~/.config/helix/<br/>~/.config/nvim/"]
```

Chaque éditeur est livré **avec ses LSP déjà câblés sur le bon binaire**. Aucun téléchargement depuis l'UI, aucune dérive entre machines.

> Le rôle de Nix s'arrête là pour ce cours. Si vous voulez comprendre comment Nix marche en interne (le store, les dérivations, les overlays), c'est un sujet à part entière. Pour aujourd'hui, voyez-le comme un installeur ultra-fiable.

---

## Exercice 1 — Identifier les composants en marche

**Description** : lancez votre éditeur préféré sur un projet Rust, ouvrez un fichier `main.rs`, et identifiez chaque composant qui tourne.

**Outils nécessaires** : `ide-env` activé (ou n'importe quel setup avec rust-analyzer + un éditeur).

**Étapes** :

- [ ] Ouvrir un fichier `.rs` quelconque.
- [ ] Lancer `ps aux | grep -E 'rust-analyzer|sccache'` dans un autre terminal. Combien de processus voyez-vous ?
- [ ] Taper du Rust invalide (ex: `let x = "hello;`). Quel composant signale l'erreur ? Très probablement `rust-analyzer` ou `rustc` via le LSP. Tree-sitter peut perturber la coloration ou la structure affichée, mais il n'est généralement pas la source du diagnostic.
- [ ] Taper du Rust valide mais mal stylé (ex: `let x = vec![1,2,3].iter().clone().collect();`). Qui signale ? Le LSP, clippy, ou rustfmt ?
- [ ] Sauvegarder. Le fichier change-t-il ? Qui fait quoi ?

**Ressources** : la fenêtre « Output » de VSCode (`Ctrl+Shift+U`) permet de filtrer par serveur — vous y voyez littéralement ce que `rust-analyzer` répond à chaque requête.

---

## Exercice 2 — Brancher le même LSP sur deux éditeurs

**Description** : prouvez que `rust-analyzer` est bien indépendant de l'éditeur.

**Étapes** :

- [ ] Trouver le chemin exact du binaire :
  ```bash
  which rust-analyzer
  ```
- [ ] Ouvrir un fichier `.rs` dans **Helix**. Vérifier que `:lsp-workspace-command` répond.
- [ ] Quitter, ouvrir le même fichier dans **Neovim**. Vérifier qu'`:LspInfo` (ou `:checkhealth lsp`) montre la même version de `rust-analyzer`.
- [ ] Quitter, ouvrir dans **Emacs** avec eglot. Comparer.
- [ ] Conclusion : trois éditeurs, un même binaire serveur réutilisable par plusieurs éditeurs. Chaque éditeur lance généralement son propre processus.

**Indice** : si un éditeur dit « no language server », c'est qu'il ne sait pas où chercher. Chaque éditeur a sa façon de configurer le chemin (eglot l'auto-détecte, helix le lit dans `languages.toml`, neovim dans `vim.lsp.config`).

---

## Exercice 3 — Diagnostiquer un squiggle

**Description** : un collègue vous montre un fichier Rust avec un avertissement jaune. Il ne sait pas d'où ça vient.

**Étapes** :

- [ ] Passer la souris sur le squiggle. Quel est le préfixe entre crochets (`[clippy]`, `[rust-analyzer]`, `[rustc]`) ?
- [ ] Si c'est `clippy` : ouvrir `cargo clippy` en ligne de commande, reproduire. Lire la doc du lint (`https://rust-lang.github.io/rust-clippy/master/`).
- [ ] Si c'est `rust-analyzer` : c'est une erreur de typage ou de résolution. Recompiler avec `cargo check` ; si le terminal montre la même chose, c'est un vrai bug du code.
- [ ] Si c'est `rustc` : idem, c'est une vraie erreur de compilation.
- [ ] Si c'est mystérieux : redémarrer le LSP. Si l'erreur disparaît, c'était de la cache LSP périmée.

---

## Aller plus loin

| Vous voulez…                                            | Regardez…                                                                          |
|---------------------------------------------------------|------------------------------------------------------------------------------------|
| Comprendre le protocole LSP en détail                   | <https://microsoft.github.io/language-server-protocol/specifications/lsp/3.17/specification/> |
| Voir ce que tree-sitter fait visuellement               | <https://tree-sitter.github.io/tree-sitter/playground>                             |
| Comparer formatters JS                                  | <https://biomejs.dev/blog/biome-v1/>                                               |
| Configurer DAP dans Neovim                              | <https://github.com/mfussenegger/nvim-dap>                                         |
| Profiler un build Rust lent                             | `cargo build --timings` puis ouvrir `target/cargo-timings/cargo-timing.html` |
| Tout réinstaller en une commande sur une nouvelle machine | `ide-env` — voir son `README.md`                                           |

---

# Des questions ?

Quelques commandes à garder sous la main quand quelque chose cloche :

```bash
# Quel LSP tourne pour ce fichier ?
ps aux | grep -E 'analyzer|tsserver|vtsls|tinymist|nixd'

# Le formatter est-il sur le PATH ?
which biome rustfmt alejandra typstyle

# Mon cache rust est-il sain ?
sccache --show-stats

# Mes grammaires tree-sitter sont-elles à jour (Neovim) ?
:TSUpdate

# Mes versions correspondent-elles au flake ?
which rust-analyzer && rust-analyzer --version
```

Documentation officielle des outils-stars :

- LSP général : <https://microsoft.github.io/language-server-protocol/>
- DAP général : <https://microsoft.github.io/debug-adapter-protocol/>
- Tree-sitter : <https://tree-sitter.github.io/>
- rust-analyzer : <https://rust-analyzer.github.io/>
- vtsls : <https://github.com/yioneko/vtsls>
- biome : <https://biomejs.dev/>
- mold : <https://github.com/rui314/mold>
- sccache : <https://github.com/mozilla/sccache>

Et le `README.md` de `ide-env` si vous voulez voir comment tous ces outils sont câblés ensemble dans le concret.
