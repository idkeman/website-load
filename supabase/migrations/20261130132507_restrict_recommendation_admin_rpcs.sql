-- Recommendation management is account-only. The functions also perform
-- internal admin checks, but anon should not be able to invoke admin RPCs.

revoke all on function public.admin_accept_website_recommendation(bigint,text) from public, anon;
grant execute on function public.admin_accept_website_recommendation(bigint,text) to authenticated;

revoke all on function public.admin_list_website_recommendations() from public, anon;
grant execute on function public.admin_list_website_recommendations() to authenticated;
