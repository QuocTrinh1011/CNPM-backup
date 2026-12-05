# Auth Feature Packages Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Group customer, admin, and manager authentication by portal, while sharing refresh/access-token issuance and digest generation without changing external behavior.

**Architecture:** Move the existing portal controllers and services under `auth/{customer,admin,manager}`. Add `AuthSessionIssuer` as a small shared auth module for token issuance, and `TokenDigests` in `security` for the SHA-256 digest also used by rate limiting. Keep portal-specific login, refresh, account-state, error, and cookie rules in each portal service; keep JWT parsing and role authorization in `security`.

**Tech Stack:** Java 21, Spring Boot, Spring Data JPA, Maven.

**Spec:** `docs/superpowers/specs/2026-12-06-auth-feature-packages-design.md`

## Global Constraints

- Preserve all three auth route prefixes, request validation, cookie attributes, and response JSON fields.
- Preserve portal-specific role/audience checks, account-state behavior, refresh-token rotation, reuse handling, and error codes/messages.
- Keep entities, repositories, migrations, and the JWT algorithm unchanged.
- Do not add or execute tests under the current developer instruction. Existing test source may receive package/import/constructor changes only; compile it with `-DskipTests test-compile`.
- Keep `security` independent of `auth` packages to avoid a package dependency cycle.

## Review Focus

- Unknown customer email still uses the existing dummy password hash and returns `INVALID_CREDENTIALS`; inspect `AuthServiceAccountStateTest` as the existing behavior reference.
- Customer refresh-token reuse still revokes that token family and reports `REFRESH_TOKEN_REUSE_DETECTED`; inspect `AuthSessionBoundaryIntegrationTest` as the existing behavior reference.
- Customer, manager, and admin refresh tokens remain separated by audience and cookie name/path; inspect `AuthSessionBoundaryIntegrationTest` and the three controllers.
- Manager login and refresh continue to enforce portal roles and active employee status; inspect `ManagerRoleSecurityIntegrationTest` and `ManagerAuthService`.
- Password-reset hashes and rate-limit keys retain the same SHA-256 hex output; compare the old helper algorithm and all call sites before replacing it.

---

### Task 1: Share auth session issuance and digest generation

**Files:**
- Create: `backend/src/main/java/com/cnpm/clothingstore/security/TokenDigests.java`
- Create: `backend/src/main/java/com/cnpm/clothingstore/auth/session/AuthSessionIssuer.java`
- Modify: `backend/src/main/java/com/cnpm/clothingstore/service/AuthService.java`
- Modify: `backend/src/main/java/com/cnpm/clothingstore/service/AdminAuthService.java`
- Modify: `backend/src/main/java/com/cnpm/clothingstore/service/ManagerAuthService.java`
- Modify: `backend/src/main/java/com/cnpm/clothingstore/security/RateLimitFilter.java`
- Modify: `backend/src/test/java/com/cnpm/clothingstore/service/AuthServiceAccountStateTest.java` only as required by the constructor change.
- Modify: existing hash call sites in ManagerEmployeeIntegrationTest.java, ManagerRoleSecurityIntegrationTest.java, and ResendRecoveryTest.java; keep test assertions unchanged.
- Modify: backend/src/test/java/com/cnpm/clothingstore/service/PasswordRecoveryPolicyTest.java for the AuthService constructor change only.

**Interfaces:**
- `TokenDigests.sha256(String value)` returns the same lowercase UTF-8 SHA-256 hex string as the current `AuthService.hash`.
- `AuthSessionIssuer.issue(User user, String audience, String familyId)` returns `IssuedTokens(String accessToken, String refreshToken, long expiresInSeconds)`.
- The issuer persists the refresh-token digest and expiry using the existing `RefreshTokenRepository`, then issues the access JWT through `JwtTokenService`.
- Portal services retain their existing `Session` records and adapt the issuer result to those records. Only issuance and digest generation are shared; validation and rotation stay portal-specific.

- [x] **Step 1: Add `TokenDigests` and replace every `AuthService.hash` call.** Preserve the existing SHA-256 and lowercase hexadecimal behavior, including rate-limit IP/email bucketing.
- [x] **Step 2: Add `AuthSessionIssuer` and route each portal service's private `issue` method through it.** Preserve audience, family ID, refresh-token format/expiry, JWT role, and customer `expiresIn` value.
- [x] **Step 3: Update the existing `AuthServiceAccountStateTest` setup only to satisfy the new dependency.** Keep its assertions and behavior unchanged.
- [x] **Step 4: Run compile-only verification.**

Run: PowerShell compile-only wrapper for this worktree, which invokes Maven `-DskipTests test-compile`.

Expected: `BUILD SUCCESS`; production and test sources compile, no tests execute.

- [x] **Step 5: Commit the shared token/session work.**

```bash
git add backend/src/main/java/com/cnpm/clothingstore/security/TokenDigests.java backend/src/main/java/com/cnpm/clothingstore/auth/session backend/src/main/java/com/cnpm/clothingstore/service/AuthService.java backend/src/main/java/com/cnpm/clothingstore/service/AdminAuthService.java backend/src/main/java/com/cnpm/clothingstore/service/ManagerAuthService.java backend/src/main/java/com/cnpm/clothingstore/security/RateLimitFilter.java backend/src/test/java/com/cnpm/clothingstore/service/AuthServiceAccountStateTest.java
git commit -m "refactor: share auth session issuance"
```

### Task 2: Group authentication by portal

**Files:**
- Move `controller/AuthController.java` and `service/AuthService.java` to `auth/customer/controller` and `auth/customer/service`.
- Move `controller/AdminAuthController.java` and `service/AdminAuthService.java` to `auth/admin/controller` and `auth/admin/service`.
- Move `controller/ManagerAuthController.java` and `service/ManagerAuthService.java` to `auth/manager/controller` and `auth/manager/service`.
- Update references across `backend/src/main/java` and `backend/src/test/java`, including customers and features that call `AuthService.requireCustomer`, plus integration tests that inject manager/admin auth services.
- Update `AuthSessionBoundaryIntegrationTest` imports as needed; keep its test package and assertions unchanged.

**Interfaces:**
- Consumes Task 1's `AuthSessionIssuer` and `TokenDigests`.
- Preserves the existing public method names and portal `Session` records; changes only Java package names and imports.
- Controller request records remain nested and unchanged so their validation and JSON mapping stay stable.

- [x] **Step 1: Move the three auth controllers and three auth services to their portal packages.** Keep endpoint annotations, method bodies, and nested request records unchanged.
- [x] **Step 2: Update production and test imports for moved classes.** Do not move customer business services or authorization policy into auth packages.
- [x] **Step 3: Run compile-only verification and inspect the package-move diff.**

Expected: `BUILD SUCCESS`; no stale references to the old controller/service packages remain.

- [x] **Step 4: Commit the portal package move.**

```bash
git add -A -- backend/src/main/java/com/cnpm/clothingstore/auth backend/src/main/java/com/cnpm/clothingstore/controller backend/src/main/java/com/cnpm/clothingstore/service backend/src/test/java
git commit -m "refactor: group auth flows by portal"
```

### Task 3: Document and verify the auth package structure

**Files:**
- Modify: `backend/README.md` package tree.
- Review: all auth-related changes from the base commit.

**Interfaces:**
- The README shows the three portal packages, shared session issuer, and shared `security` token/policy code.
- No endpoint or operational documentation changes.

- [ ] **Step 1: Update the backend package tree in `backend/README.md`.**
- [ ] **Step 2: Review route annotations, cookie names/paths/attributes, request record validation, response keys, role checks, and refresh error handling against the baseline.** Confirm no entity/repository path or migration changed.
- [ ] **Step 3: Run `git diff --check` and final compile-only verification.**
- [ ] **Step 4: Commit the package documentation.**

```bash
git add backend/README.md
git commit -m "docs: document auth package structure"
```
