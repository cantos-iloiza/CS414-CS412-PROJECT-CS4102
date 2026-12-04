begin;

alter table public.profiles
  add column needs_setup boolean not null default false;

create or replace function private.handle_new_user() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  v_name text := coalesce(nullif(trim(new.raw_user_meta_data ->> 'full_name'), ''),
                          nullif(trim(new.raw_user_meta_data ->> 'name'), ''),
                          split_part(new.email, '@', 1));
  r jsonb := new.raw_user_meta_data -> 'rescuer_application';
  v_google boolean := coalesce(new.raw_app_meta_data ->> 'provider', 'email') <> 'email';
begin
  insert into public.profiles (id, full_name, needs_setup)
  values (new.id, left(v_name, 80), v_google);

  if r is not null then
    insert into public.rescuer_applications
      (user_id, applicant_name, applicant_email, organization, role_in_org,
       contact_person, contact_number, official_page)
    values
      (new.id, left(v_name, 80), new.email, trim(r ->> 'organization'),
       trim(r ->> 'role_in_org'), trim(r ->> 'contact_person'),
       trim(r ->> 'contact_number'), trim(r ->> 'official_page'));
  end if;
  return new;
end $$;

-- Finishes a Google sign-up. Pass the organization details only when the
-- user chose Professional Rescuer (all null = Community Member).
create function public.complete_account_setup(
  p_organization text default null,
  p_role_in_org text default null,
  p_contact_person text default null,
  p_contact_number text default null,
  p_official_page text default null
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_uid uuid := private.require_user();
begin
  if coalesce(trim(p_organization), '') <> '' then
    perform public.submit_rescuer_application(
      p_organization, p_role_in_org, p_contact_person,
      p_contact_number, p_official_page);
  end if;

  update public.profiles set needs_setup = false where id = v_uid;
end $$;

revoke execute on function public.complete_account_setup(text, text, text, text, text)
  from public, anon;
grant execute on function public.complete_account_setup(text, text, text, text, text)
  to authenticated;

commit;