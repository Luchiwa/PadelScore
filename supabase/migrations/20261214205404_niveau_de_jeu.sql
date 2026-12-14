-- Niveau de jeu déclaré par le joueur, grille 1 à 10 des clubs (vide : non indiqué).
-- Lisible par moi et mes amis (règle profiles_select existante).
alter table public.profiles
  add column level smallint check (level between 1 and 10);

grant update (level) on public.profiles to authenticated;
