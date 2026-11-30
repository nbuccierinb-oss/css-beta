-- ============================================================
-- CSS NEXT — Backend Foundation 0.1
-- Migration: 0002_appointment_access_policies.sql
-- Environment: Fictional demonstration data only
--
-- Scope:
--   * Assigned active officers can manage appointments for
--     their assigned clients.
--   * A client can read only their own linked client record
--     and appointments.
--   * A client can acknowledge only their own scheduled
--     appointment. Acknowledgment is append-only.
--   * Application users cannot edit or delete audit events.
--
-- Supervisor, resource coordinator, and agency administrator
-- access is intentionally NOT enabled in this migration.
-- ============================================================

begin;

-- ------------------------------------------------------------
-- 1. Private authorization helpers
-- SECURITY DEFINER allows these helpers to inspect authorization
-- tables without causing recursive RLS policy evaluation.
-- The search_path is fixed and all objects are schema-qualified.
-- ------------------------------------------------------------

create or replace function public.css_is_active_officer()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.profiles p
    join public.staff_role_assignments sra
      on sra.user_id = p.id
    where p.id = auth.uid()
      and p.account_type = 'staff'
      and p.is_active = true
      and sra.role = 'officer'
      and sra.is_active = true
  );
$$;

create or replace function public.css_is_assigned_officer_for_client(
  p_client_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.profiles p
    join public.staff_role_assignments sra
      on sra.user_id = p.id
    join public.staff_client_assignments sca
      on sca.staff_user_id = p.id
    where p.id = auth.uid()
      and p.account_type = 'staff'
      and p.is_active = true
      and sra.role = 'officer'
      and sra.is_active = true
      and sca.client_id = p_client_id
      and sca.is_active = true
      and sca.ended_at is null
  );
$$;

create or replace function public.css_is_linked_client(
  p_client_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.profiles p
    join public.client_user_links cul
      on cul.user_id = p.id
    join public.clients c
      on c.id = cul.client_id
    where p.id = auth.uid()
      and p.account_type = 'client'
      and p.is_active = true
      and cul.client_id = p_client_id
      and cul.is_active = true
      and c.is_active = true
  );
$$;

create or replace function public.css_can_access_appointment(
  p_appointment_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.appointments a
    where a.id = p_appointment_id
      and (
        public.css_is_assigned_officer_for_client(a.client_id)
        or public.css_is_linked_client(a.client_id)
      )
  );
$$;

revoke all on function public.css_is_active_officer() from public;
revoke all on function public.css_is_assigned_officer_for_client(uuid) from public;
revoke all on function public.css_is_linked_client(uuid) from public;
revoke all on function public.css_can_access_appointment(uuid) from public;

grant execute on function public.css_is_active_officer() to authenticated;
grant execute on function public.css_is_assigned_officer_for_client(uuid) to authenticated;
grant execute on function public.css_is_linked_client(uuid) to authenticated;
grant execute on function public.css_can_access_appointment(uuid) to authenticated;

-- ------------------------------------------------------------
-- 2. Least-privilege table grants
-- RLS policies below further restrict which rows are accessible.
-- No DELETE grants are provided to application users.
-- ------------------------------------------------------------

grant usage on schema public to authenticated;

revoke all on table
  public.profiles,
  public.staff_role_assignments,
  public.clients,
  public.client_user_links,
  public.staff_client_assignments,
  public.appointments,
  public.appointment_acknowledgments,
  public.appointment_events
from anon, authenticated;

grant select on table
  public.profiles,
  public.staff_role_assignments,
  public.clients,
  public.client_user_links,
  public.staff_client_assignments,
  public.appointments,
  public.appointment_acknowledgments,
  public.appointment_events
to authenticated;

grant insert on table public.appointments to authenticated;
-- Keep appointment identity, client ownership, and creator immutable.
grant update (
  appointment_type,
  starts_at,
  ends_at,
  location_label,
  instructions,
  status
) on table public.appointments to authenticated;

-- Clients may submit an acknowledgment, but cannot choose its
-- generated ID or timestamp.
grant insert (appointment_id, client_user_id)
on table public.appointment_acknowledgments
to authenticated;

-- ------------------------------------------------------------
-- 3. Profiles: users can read only their own profile.
-- Profile creation and role/account changes are trusted-admin
-- operations and are not granted to application users here.
-- ------------------------------------------------------------

create policy profiles_select_self
on public.profiles
for select
to authenticated
using (id = (select auth.uid()));

-- ------------------------------------------------------------
-- 4. Staff role assignments: users can read only their own
-- role rows. No client-side role assignment or modification.
-- ------------------------------------------------------------

create policy staff_roles_select_self
on public.staff_role_assignments
for select
to authenticated
using (user_id = (select auth.uid()));

-- ------------------------------------------------------------
-- 5. Clients: a linked client can read their own record;
-- an assigned active officer can read the assigned record.
-- ------------------------------------------------------------

create policy clients_select_authorized
on public.clients
for select
to authenticated
using (
  public.css_is_linked_client(id)
  or public.css_is_assigned_officer_for_client(id)
);

-- ------------------------------------------------------------
-- 6. Client account links: users can read only their own link.
-- Link creation and changes remain trusted-admin operations.
-- ------------------------------------------------------------

create policy client_user_links_select_self
on public.client_user_links
for select
to authenticated
using (user_id = (select auth.uid()));

-- ------------------------------------------------------------
-- 7. Staff assignments: officers can read their own assignment
-- rows. Assignment changes remain trusted-admin operations.
-- ------------------------------------------------------------

create policy staff_client_assignments_select_self
on public.staff_client_assignments
for select
to authenticated
using (staff_user_id = (select auth.uid()));

-- ------------------------------------------------------------
-- 8. Appointments
-- Officers: read and manage appointments for currently assigned
-- clients. Clients: read appointments for their own linked record.
-- Clients receive no UPDATE or DELETE permission.
-- ------------------------------------------------------------

create policy appointments_select_authorized
on public.appointments
for select
to authenticated
using (
  public.css_is_assigned_officer_for_client(client_id)
  or public.css_is_linked_client(client_id)
);

create policy appointments_insert_assigned_officer
on public.appointments
for insert
to authenticated
with check (
  created_by = (select auth.uid())
  and public.css_is_assigned_officer_for_client(client_id)
);

create policy appointments_update_assigned_officer
on public.appointments
for update
to authenticated
using (
  public.css_is_assigned_officer_for_client(client_id)
)
with check (
  public.css_is_assigned_officer_for_client(client_id)
);

-- ------------------------------------------------------------
-- 9. Appointment acknowledgments
-- Clients can read their own acknowledgment rows. Assigned
-- officers can read acknowledgments for their assigned clients.
-- Clients can insert only their own acknowledgment for an
-- appointment belonging to their linked client record.
-- ------------------------------------------------------------

create policy acknowledgments_select_authorized
on public.appointment_acknowledgments
for select
to authenticated
using (
  client_user_id = (select auth.uid())
  or public.css_can_access_appointment(appointment_id)
);

create policy acknowledgments_insert_own_scheduled
on public.appointment_acknowledgments
for insert
to authenticated
with check (
  client_user_id = (select auth.uid())
  and exists (
    select 1
    from public.appointments a
    where a.id = appointment_id
      and a.status = 'scheduled'
      and public.css_is_linked_client(a.client_id)
  )
);

-- ------------------------------------------------------------
-- 10. Acknowledgment processing
-- After a valid acknowledgment is inserted, update the
-- appointment status and append an audit event. The trigger
-- function runs with its owner's database privileges; clients
-- do not receive direct UPDATE or INSERT rights on those tables.
-- ------------------------------------------------------------

create or replace function public.css_process_appointment_acknowledgment()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_client_id uuid;
begin
  update public.appointments
  set status = 'acknowledged'
  where id = new.appointment_id
    and status = 'scheduled'
  returning client_id into v_client_id;

  if v_client_id is null then
    raise exception 'Appointment is not available for acknowledgment';
  end if;

  insert into public.appointment_events (
    appointment_id,
    actor_user_id,
    event_type,
    event_payload
  )
  values (
    new.appointment_id,
    new.client_user_id,
    'appointment_acknowledged',
    jsonb_build_object(
      'acknowledged_at', new.acknowledged_at
    )
  );

  return new;
end;
$$;

revoke all on function public.css_process_appointment_acknowledgment() from public;

create trigger appointment_acknowledgments_process
after insert on public.appointment_acknowledgments
for each row
execute function public.css_process_appointment_acknowledgment();

-- ------------------------------------------------------------
-- 11. Appointment audit events
-- Only an assigned active officer can read events for an
-- appointment they are authorized to manage. No application
-- user receives INSERT, UPDATE, or DELETE policies/grants.
-- Existing trusted triggers can append events.
-- ------------------------------------------------------------

create policy appointment_events_select_assigned_officer
on public.appointment_events
for select
to authenticated
using (
  public.css_is_active_officer()
  and public.css_is_assigned_officer_for_client(
    (
      select a.client_id
      from public.appointments a
      where a.id = appointment_id
    )
  )
);

commit;

-- ============================================================
-- END MIGRATION 0002
-- ============================================================
