# CSS NEXT — Security Test Plan 0.1

**Project:** CSS NEXT  
**Environment:** Supabase development project  
**GitHub branch:** css-next  
**Data classification:** Fictional demonstration data only  
**Status:** Proposed — not yet implemented or verified

## 1. Purpose

This document defines the initial security tests for the CSS NEXT backend.

The first milestone verifies that authenticated staff and clients can access only the information and actions permitted by their assigned roles and relationships.

Security must be enforced by the database using PostgreSQL Row Level Security (RLS), not only by hiding information or buttons in the application interface.

## 2. Test Environment

All tests must use:

- The dedicated Supabase development project.
- Fictional client and staff accounts.
- Separate authenticated sessions for each test identity.
- Test records created specifically for the security test.
- RLS enabled on every exposed application table.

No actual client, probation, court, drug-testing, or agency-confidential information may be used.

## 3. Test Identities

The initial test environment should include:

| Test identity | Description |
|---|---|
| Officer A | Assigned to Client A |
| Officer B | Not assigned to Client A |
| Client A | Linked to Client A's fictional record |
| Client B | Linked to Client B's fictional record |
| Unauthenticated visitor | No valid login session |

Additional supervisor and resource coordinator tests will be added in a later milestone.

## 4. Required Access Tests

### Test 1 — Assigned officer access

**Action:** Officer A signs in and requests the record and appointments for Client A.

**Expected result:** Access is allowed because Officer A is assigned to Client A.

### Test 2 — Unassigned officer restriction

**Action:** Officer B attempts to access Client A's record and appointments.

**Expected result:** Access is denied or no protected records are returned.

### Test 3 — Client record isolation

**Action:** Client A signs in and requests client information.

**Expected result:** Client A can access only the client record linked to their authenticated account.

### Test 4 — Client appointment isolation

**Action:** Client A requests appointments belonging to Client B.

**Expected result:** Access is denied or no appointments are returned.

### Test 5 — Appointment acknowledgment

**Action:** Client A acknowledges an appointment belonging to Client A.

**Expected result:** The acknowledgment is accepted and its timestamp is recorded.

### Test 6 — Unauthorized acknowledgment

**Action:** Client A attempts to acknowledge an appointment belonging to Client B.

**Expected result:** The action is denied.

### Test 7 — Client appointment modification

**Action:** Client A attempts to directly change appointment details, assigned staff, date, time, or status.

**Expected result:** The database rejects the unauthorized modification.

Clients may submit a schedule-change request through a separately authorized workflow. This does not permit direct editing of the original appointment.

### Test 8 — Unauthenticated access

**Action:** A visitor without a valid authenticated session attempts to read protected application records.

**Expected result:** Access is denied.

## 5. Audit History Tests

The system must record the required appointment activity.

Initial events include:

- Appointment created.
- Appointment acknowledged.
- Schedule change requested.
- Appointment cancelled.
- Appointment completed.

Each applicable event should record:

- Related appointment.
- Event type.
- Acting authenticated user.
- Event timestamp.
- Relevant change details where appropriate.

Application users must not be able to edit or delete audit history through ordinary application permissions.

## 6. Database Security Requirements

Before the milestone can pass:

1. Enable RLS on every exposed application table.
2. Create separate policies for SELECT, INSERT, UPDATE, and DELETE as appropriate.
3. Use authenticated identity and trusted database relationships to determine access.
4. Do not trust client-submitted role names, user IDs, or assignment claims.
5. Protect staff roles and client assignments from unauthorized changes.
6. Apply least-privilege database grants.
7. Keep privileged service-role credentials out of browser code.
8. Ensure audit records cannot be modified by ordinary application users.

## 7. Test Evidence

For each test, record:

- Test number and description.
- Account or role used.
- Action attempted.
- Expected result.
- Actual result.
- Pass or fail.
- Date tested.

A test is not considered passed until the database behavior has been verified.

A hidden button or a message displayed by the application is not sufficient proof of database security.

## 8. Development Boundaries

This plan applies only to the fictional-data development environment.

It does not establish CJIS, HIPAA, or other regulatory compliance.

Production use requires agency approval, security review, approved hosting, appropriate agreements, and documented data retention and access controls.

## 9. Milestone Completion Criteria

The initial security milestone is complete only when:

- All required tables have appropriate RLS policies.
- Assigned and unassigned staff access tests pass.
- Client-to-client data isolation tests pass.
- Appointment acknowledgment restrictions pass.
- Unauthorized appointment modifications are rejected.
- Unauthenticated access is denied.
- Required audit events are recorded.
- Test evidence is documented.

**Final status:** Proposed — implementation and verification pending.
