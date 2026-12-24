# Conventions web (héritées de FOODY)

Dossier : `<slug>web/`. Next.js 15 (App Router, sortie standalone), React 19, Tailwind 4, React Query, Zustand, axios, yarn 1.
Exemples complets : `D:/agentsys/references/foody-web/src/`.

## Où va quoi

| Quoi | Où |
|---|---|
| Types des réponses d'API | `src/types/<nom>.ts` |
| Appels d'API | `src/services/<nom>.ts` : `unwrap(api.get<...>('/chemin'))`, rien d'autre |
| Pages publiques et espace membre | `src/app/(site)/...` |
| Back-office | `src/app/admin/...` (mise en page et garde déjà en place, composants `components/admin/ui.tsx`) |
| Composants partagés | `src/components/ui/`, `src/components/<domaine>/` |
| État de session | `src/store/auth.ts` (ne pas dupliquer) |

## Règles

- Le navigateur n'appelle jamais l'API directement : tout passe par le relais même-origine `/api/v1/...` et `/admin/api/v1/...` (`src/lib/server/proxy.ts`). Ne pas y toucher.
- Données serveur : React Query (`useQuery` / `useMutation`, invalidation après écriture). Pas de `useEffect` + `fetch`.
- Erreurs : `apiErrorMessage(e)` puis `toast.error`. Succès d'une écriture : `toast.success`.
- Pages protégées : `useRequireAuth()` ; back-office : rôle administrateur vérifié par la mise en page admin.
- Styles : jetons de `src/styles/globals.css` (`bg-paper`, `text-ink`, `bg-brand`...). L'identité du projet se règle là, en changeant les jetons.
- Composants serveur par défaut ; `"use client"` seulement quand il y a état ou interaction.
- Images distantes : `mediaUrl(key)`. Montants : `formatFCFA`. Dates : `formatDate`.
- Trois états sur chaque liste : chargement, erreur, vide.
- Interface en français, utilisable au téléphone d'abord.
- Nouvelle dépendance : `agentsys lock <slug> --part web`.

## Interdits

- `any`, `// @ts-ignore`, désactivation d'ESLint pour faire passer le build.
- Secret dans une variable `NEXT_PUBLIC_*`.
