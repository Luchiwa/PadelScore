-- Les fonctions de déclencheur n'ont pas à être appelables par l'API.
revoke execute on function public.handle_new_user(), public.handle_friendship_deleted()
  from authenticated, anon, public;
