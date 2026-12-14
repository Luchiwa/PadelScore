-- Comptes, sauvegarde des données, amis et rattachement ami <-> joueur.

create table public.profiles (
  id uuid primary key references auth.users on delete cascade,
  display_name text not null default '',
  me_player_id text,
  created_at timestamptz not null default now()
);

create table public.friendships (
  user_a uuid not null references public.profiles on delete cascade,
  user_b uuid not null references public.profiles on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_a, user_b),
  check (user_a < user_b)
);
create index friendships_user_b on public.friendships (user_b);

create table public.invites (
  code text primary key,
  inviter uuid not null references public.profiles on delete cascade,
  expires_at timestamptz not null default now() + interval '7 days'
);
create index invites_inviter on public.invites (inviter);

-- Joueurs saisis par un utilisateur. linked_user_id : compte ami rattaché,
-- link_status : 'pending' tant que l'ami n'a pas accepté.
create table public.players (
  owner_id uuid not null references public.profiles on delete cascade,
  id text not null,
  name text not null,
  linked_user_id uuid references public.profiles on delete set null,
  link_status text check (link_status in ('pending', 'accepted')),
  primary key (owner_id, id)
);
create unique index players_one_link_per_friend
  on public.players (owner_id, linked_user_id) where linked_user_id is not null;
create index players_linked_user on public.players (linked_user_id);

create table public.sessions (
  owner_id uuid not null references public.profiles on delete cascade,
  id text not null,
  date timestamptz not null,
  player_ids text[] not null,
  data jsonb not null,
  updated_at timestamptz not null default now(),
  primary key (owner_id, id)
);

create table public.leagues (
  owner_id uuid not null references public.profiles on delete cascade,
  id text not null,
  name text not null,
  player_ids text[] not null,
  primary key (owner_id, id)
);

-- Sessions qu'un ami rattaché a écartées de ses stats.
create table public.link_exclusions (
  user_id uuid not null references public.profiles on delete cascade,
  owner_id uuid not null references public.profiles on delete cascade,
  session_id text not null,
  primary key (user_id, owner_id, session_id)
);

-- Un profil par compte.
create function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id) values (new.id);
  return new;
end $$;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

-- Fonctions d'aide pour les règles d'accès (security definer : elles lisent
-- les tables sans repasser par les règles, ce qui évite les récursions).
create function public.is_friend(other uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.friendships
    where user_a = least(auth.uid(), other) and user_b = greatest(auth.uid(), other)
  )
$$;

create function public.my_linked_player_ids(owner uuid) returns text[]
language sql stable security definer set search_path = '' as $$
  select coalesce(array_agg(id), '{}') from public.players
  where owner_id = owner and linked_user_id = auth.uid()
$$;

alter table public.profiles enable row level security;
alter table public.friendships enable row level security;
alter table public.invites enable row level security;
alter table public.players enable row level security;
alter table public.sessions enable row level security;
alter table public.leagues enable row level security;
alter table public.link_exclusions enable row level security;

revoke all on all tables in schema public from anon;
revoke all on all tables in schema public from authenticated;

grant select, update (display_name, me_player_id) on public.profiles to authenticated;
create policy profiles_select on public.profiles for select to authenticated
  using (id = (select auth.uid()) or public.is_friend(id));
create policy profiles_update on public.profiles for update to authenticated
  using (id = (select auth.uid())) with check (id = (select auth.uid()));

grant select, delete on public.friendships to authenticated;
create policy friendships_select on public.friendships for select to authenticated
  using ((select auth.uid()) in (user_a, user_b));
create policy friendships_delete on public.friendships for delete to authenticated
  using ((select auth.uid()) in (user_a, user_b));

grant select on public.invites to authenticated;
create policy invites_select on public.invites for select to authenticated
  using (inviter = (select auth.uid()));

-- Le propriétaire ne peut écrire que le nom : le rattachement passe par
-- les fonctions request_link / respond_link / unlink.
grant select, delete, insert (owner_id, id, name), update (owner_id, id, name)
  on public.players to authenticated;
create policy players_select on public.players for select to authenticated
  using (owner_id = (select auth.uid())
         or cardinality(public.my_linked_player_ids(owner_id)) > 0);
create policy players_insert on public.players for insert to authenticated
  with check (owner_id = (select auth.uid()));
create policy players_update on public.players for update to authenticated
  using (owner_id = (select auth.uid())) with check (owner_id = (select auth.uid()));
create policy players_delete on public.players for delete to authenticated
  using (owner_id = (select auth.uid()));

grant select, insert, update, delete on public.sessions to authenticated;
create policy sessions_select on public.sessions for select to authenticated
  using (owner_id = (select auth.uid())
         or player_ids && public.my_linked_player_ids(owner_id));
create policy sessions_insert on public.sessions for insert to authenticated
  with check (owner_id = (select auth.uid()));
create policy sessions_update on public.sessions for update to authenticated
  using (owner_id = (select auth.uid())) with check (owner_id = (select auth.uid()));
create policy sessions_delete on public.sessions for delete to authenticated
  using (owner_id = (select auth.uid()));

grant select, insert, update, delete on public.leagues to authenticated;
create policy leagues_all on public.leagues for all to authenticated
  using (owner_id = (select auth.uid())) with check (owner_id = (select auth.uid()));

grant select, insert, delete on public.link_exclusions to authenticated;
create policy link_exclusions_all on public.link_exclusions for all to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

-- Invitation : un code court, valable 7 jours.
create function public.create_invite() returns text
language plpgsql security definer set search_path = '' as $$
declare
  alphabet constant text := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  new_code text;
begin
  if auth.uid() is null then raise exception 'not_authenticated'; end if;
  delete from public.invites where inviter = auth.uid() or expires_at < now();
  loop
    select string_agg(substr(alphabet, 1 + floor(random() * length(alphabet))::int, 1), '')
      into new_code from generate_series(1, 6);
    begin
      insert into public.invites (code, inviter) values (new_code, auth.uid());
      return new_code;
    exception when unique_violation then null;
    end;
  end loop;
end $$;

create function public.redeem_invite(p_code text) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  v_inviter uuid;
begin
  if auth.uid() is null then raise exception 'not_authenticated'; end if;
  select inviter into v_inviter from public.invites
    where code = upper(trim(p_code)) and expires_at > now();
  if v_inviter is null then raise exception 'invalid_code'; end if;
  if v_inviter = auth.uid() then raise exception 'own_code'; end if;
  insert into public.friendships (user_a, user_b)
    values (least(v_inviter, auth.uid()), greatest(v_inviter, auth.uid()))
    on conflict do nothing;
  delete from public.invites where code = upper(trim(p_code));
  return v_inviter;
end $$;

-- Rattachement d'un ami à l'un de mes joueurs : en attente de son accord.
create function public.request_link(p_player_id text, p_friend uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not public.is_friend(p_friend) then raise exception 'not_friend'; end if;
  update public.players set linked_user_id = p_friend, link_status = 'pending'
    where owner_id = auth.uid() and id = p_player_id and linked_user_id is null;
  if not found then raise exception 'player_unavailable'; end if;
end $$;

-- Réponse de l'ami : accepte (en écartant éventuellement des sessions) ou refuse.
create function public.respond_link(
  p_owner uuid, p_player_id text, p_accept boolean, p_excluded text[] default '{}'
) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if p_accept then
    update public.players set link_status = 'accepted'
      where owner_id = p_owner and id = p_player_id
        and linked_user_id = auth.uid() and link_status = 'pending';
    if not found then raise exception 'no_pending_link'; end if;
    insert into public.link_exclusions (user_id, owner_id, session_id)
      select auth.uid(), p_owner, unnest(p_excluded) on conflict do nothing;
  else
    update public.players set linked_user_id = null, link_status = null
      where owner_id = p_owner and id = p_player_id
        and linked_user_id = auth.uid() and link_status = 'pending';
    if not found then raise exception 'no_pending_link'; end if;
  end if;
end $$;

-- Détacher : par le propriétaire du joueur ou par l'ami rattaché.
create function public.unlink(p_owner uuid, p_player_id text) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_user uuid;
begin
  select linked_user_id into v_user from public.players
    where owner_id = p_owner and id = p_player_id;
  if v_user is null or auth.uid() not in (p_owner, v_user) then
    raise exception 'not_allowed';
  end if;
  update public.players set linked_user_id = null, link_status = null
    where owner_id = p_owner and id = p_player_id;
  delete from public.link_exclusions where user_id = v_user and owner_id = p_owner;
end $$;

-- Fin d'une amitié : les rattachements entre les deux comptes tombent.
create function public.handle_friendship_deleted() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  update public.players set linked_user_id = null, link_status = null
    where (owner_id = old.user_a and linked_user_id = old.user_b)
       or (owner_id = old.user_b and linked_user_id = old.user_a);
  delete from public.link_exclusions
    where (user_id = old.user_a and owner_id = old.user_b)
       or (user_id = old.user_b and owner_id = old.user_a);
  return old;
end $$;
create trigger on_friendship_deleted after delete on public.friendships
  for each row execute function public.handle_friendship_deleted();

revoke execute on all functions in schema public from public, anon;
grant execute on function
  public.is_friend(uuid), public.my_linked_player_ids(uuid), public.create_invite(),
  public.redeem_invite(text), public.request_link(text, uuid),
  public.respond_link(uuid, text, boolean, text[]), public.unlink(uuid, text)
  to authenticated;
