-- Suppression de son propre compte, exigée par l'App Store et Google Play.
-- Supprimer l'utilisateur efface en cascade son profil, ses joueurs,
-- sessions, ligues, amitiés, invitations et exclusions. Chez ses amis, les
-- joueurs qui lui étaient rattachés redeviennent de simples joueurs saisis.
create function public.delete_account() returns void
language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then raise exception 'not_authenticated'; end if;
  update public.players set linked_user_id = null, link_status = null
    where linked_user_id = auth.uid();
  delete from auth.users where id = auth.uid();
end $$;

revoke execute on function public.delete_account() from public, anon;
grant execute on function public.delete_account() to authenticated;
