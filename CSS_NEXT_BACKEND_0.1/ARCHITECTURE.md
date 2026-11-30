# CSS NEXT Backend Foundation 0.1

**Status:** Architecture plan — fictional-data development only  
**Repository:** `nbuccierinb-oss/css-beta`  
**Target backend:** Supabase (development project, pending account/project setup)

## 1. Purpose

Connect the existing CSS NEXT staff demo and client experience through one shared backend. The first end-to-end capability is:

1. An authorized staff member creates an appointment for an assigned demo client.
2. The client account linked to that client record can view the appointment.
3. The client acknowledges the appointment.
4. The assigned staff member can see the acknowledgment and its timestamp.
5. The system retains an auditable history of the appointment lifecycle.

This is a prototype foundation, not an approved system for real probation, court-services, or other confidential client information.

## 2. Environment boundaries

- Use fictional names, contact details, case references, appointments, and goals only.
- Create a dedicated Supabase development project; do not connect to county production systems.
- Keep Supabase project URL and public anon/publishable key in local environment configuration.
- Never place the Supabase service-role key, database password, access tokens, or other secrets in browser code, Git, screenshots, or client-visible configuration.
- Do not use real client data, even if copied into a test account.
- Before any real-data pilot, require agency IT/security approval, appropriate contracts and compliance review, formal access-control testing, backup/retention decisions, and an approved hosting plan.

## 3. High-level architecture

```text
CSS NEXT Staff Web App                 CSS NEXT Client Web App
          |                                       |
          +-------------------+-------------------+
                              |
                    Supabase Auth + API
                              |
                 PostgreSQL with RLS policies
                              |
              Appointment and audit event records
```

The staff and client interfaces remain separate experiences. They share the same backend but do not share permissions. Database Row Level Security (RLS) is the enforcement boundary; hiding a screen or button in JavaScript is not authorization.

## 4. Initial data model

Use UUID primary keys and UTC timestamps. Keep identity and role assignment separate from client-editable profile fields.

| Table | Purpose | Important fields |
|---|---|---|
| `profiles` | Application profile for an authenticated user | `id` references `auth.users`, `display_name`, `account_type`, `is_active` |
| `staff_role_assignments` | Staff role granted by trusted administration | `user_id`, `role`, optional `division_id` |
| `clients` | Fictional client record | `id`, `display_name`, `demo_reference`, `is_active` |
| `client_user_links` | Links an authenticated client login to a client record | `client_id`, `user_id` |
| `staff_client_assignments` | Defines which staff member is assigned to which client | `client_id`, `staff_user_id`, `assignment_type`, active dates |
| `appointments` | Appointment record shared by the two apps | `id`, `client_id`, `created_by`, `appointment_type`, `starts_at`, `ends_at`, `location_label`, `instructions`, `status`, timestamps |
| `appointment_acknowledgments` | Client acknowledgment event | `appointment_id`, `client_user_id`, `acknowledged_at` |
| `appointment_events` | Append-only lifecycle history | `appointment_id`, `actor_user_id`, `event_type`, `event_payload`, `created_at` |

Initial appointment statuses: `scheduled`, `acknowledged`, `change_requested`, `cancelled`, and `completed`. A change request should be recorded as a separate event/request rather than silently overwriting the original appointment.

## 5. Authorization rules

Enforce these rules in PostgreSQL RLS policies and, where appropriate, trusted server-side functions:

- A client can read only the client record linked to their authenticated account.
- A client can read appointments only for that linked client record.
- A client can acknowledge only an appointment belonging to that linked client record.
- A client cannot create, reschedule, cancel, or edit an appointment.
- Staff can read and manage appointments only for clients to whom they have an active assignment, subject to their authorized role.
- Staff role grants and client/staff assignments are controlled by trusted administration, never by client-side form fields or user-editable auth metadata.
- Supervisory and resource-coordinator access rules are a later authorization milestone; do not assume broad access in this first vertical slice.
- Audit events are append-only for application users. Corrections should be represented by new events, not deletion or rewriting of history.

RLS must be enabled on every exposed table. Policies must be tested using separate authenticated staff and client sessions. The service-role key must never be used in either browser app.

## 6. API and application integration

- Browser apps use the Supabase client with the public anon/publishable key and the signed-in user's session.
- RLS determines which rows are visible or writable.
- Use database constraints and trusted database functions for invariants that must not depend on browser behavior.
- Use Supabase Edge Functions only where a trusted server-side operation is needed; keep secrets in server-side environment variables.
- Never rely on a disabled button, hidden menu, or client-side role check as a security control.

## 7. First implementation sequence

### Phase A — Foundation
1. Create a dedicated Supabase development project.
2. Record the project URL and public key in an ignored local environment file.
3. Add a safe example environment file with placeholders only.
4. Add versioned SQL migrations to the repository.
5. Create fictional staff and client test accounts.

### Phase B — Schema and security
1. Create the initial tables and indexes.
2. Add updated-at and audit-event database logic.
3. Enable RLS on all exposed tables.
4. Add narrowly scoped policies for client self-access and assigned-staff access.
5. Test positive and negative access cases before connecting the UI.

### Phase C — Appointment vertical slice
1. Connect staff sign-in.
2. Connect the staff appointment form to the database.
3. Connect client sign-in and client calendar reads.
4. Add client acknowledgment write.
5. Show acknowledgment status and timestamp to assigned staff.
6. Verify the appointment and event history from both roles.

### Phase D — Verification
- Assigned officer can create and view an appointment for their assigned demo client.
- Unassigned officer cannot read or change that appointment.
- Client can see only their own appointments.
- Client can acknowledge their own appointment.
- Client cannot acknowledge another client's appointment or edit appointment details.
- Staff sees the acknowledgment and timestamp.
- Unauthenticated users cannot read protected records.
- Audit history records creation and acknowledgment.

## 8. Repository layout proposal

```text
CSS_NEXT_BACKEND_0.1/
  ARCHITECTURE.md
  DATA_MODEL.md
  SECURITY_TEST_PLAN.md
supabase/
  migrations/
    0001_initial_schema.sql
    0002_appointment_rls.sql
.env.example
```

Do not commit a populated `.env` file or any credentials.

## 9. Explicitly out of scope for 0.1

- Real client or agency records.
- Production authentication or county single sign-on.
- Email, SMS, push, or Outlook notifications.
- Live court calendar, drug-testing, or case-management integrations.
- GPS, geofencing, or SAFEZONE monitoring.
- Production-grade retention, legal hold, and records-management workflows.
- Broad supervisor, agency administrator, and resource coordinator permissions.
- Any claim of CJIS, HIPAA, or other compliance without a formal review and verified configuration.

## 10. Exit criteria

Backend Foundation 0.1 is complete only when the appointment workflow passes the role-isolation tests above using separate fictional staff and client accounts, with no secrets in the repository and no reliance on client-side-only security.
